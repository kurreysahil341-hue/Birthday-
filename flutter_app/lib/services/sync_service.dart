import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/birthday.dart';
import 'local_database.dart';

enum SyncStatus {
  idle,
  offlineSavedLocally,
  serverWakingUp,
  synced,
}

extension SyncStatusLabel on SyncStatus {
  String get label {
    switch (this) {
      case SyncStatus.idle:
        return '';
      case SyncStatus.offlineSavedLocally:
        return 'Offline/Saved Locally';
      case SyncStatus.serverWakingUp:
        return 'Server Waking Up (Retrying)';
      case SyncStatus.synced:
        return 'Synced';
    }
  }
}

class SyncResult {
  final int uploadedCount;
  final int mergedCount;
  final int remoteCount;
  final int retryCount;
  final SyncStatus status;
  final bool isTimeout;
  final String? errorMessage;

  const SyncResult({
    required this.uploadedCount,
    required this.mergedCount,
    required this.remoteCount,
    this.retryCount = 0,
    required this.status,
    this.isTimeout = false,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null;
}

class _TransientHttpException implements Exception {
  final int statusCode;
  final Uri uri;

  const _TransientHttpException(this.statusCode, this.uri);
}

class SyncService {
  SyncService({
    AppConfig? config,
    String? baseUrl,
    String? syncKey,
    http.Client? client,
    Duration timeout = defaultTimeout,
    int maxRetries = defaultMaxRetries,
    Duration retryBaseDelay = defaultRetryBaseDelay,
    Future<void> Function(Duration)? delayFn,
  })  : _config = config ?? AppConfig(baseUrl: baseUrl, syncKey: syncKey),
        _client = client ?? http.Client(),
        _timeout = timeout,
        _maxRetries = maxRetries < 0 ? 0 : maxRetries,
        _retryBaseDelay = retryBaseDelay,
        _delayFn = delayFn ?? Future<void>.delayed;

  final AppConfig _config;
  final http.Client _client;
  final Duration _timeout;
  final int _maxRetries;
  final Duration _retryBaseDelay;
  final Future<void> Function(Duration) _delayFn;

  static const Duration defaultTimeout = Duration(seconds: 15);
  static const int defaultMaxRetries = 2;
  static const Duration defaultRetryBaseDelay = Duration(seconds: 2);
  static const int maxTransferBytes = 10000;
  static const int maxNameLength = 120;
  static const int maxDateLength = 64;
  static const int maxNoteLength = 500;

  AppConfig get config => _config;

  bool get isConfigured => _config.isBackendConfigured;

  static bool isValidHttpsBaseUrl(String raw) {
    return AppConfig.isValidHttpsBaseUrl(raw);
  }

  static bool isTransientStatusCode(int statusCode) {
    return statusCode == 502 || statusCode == 503;
  }

  static bool isValidTransferPayload(String data) {
    final cleaned = data.trim();
    if (cleaned.isEmpty) return false;
    return utf8.encode(data).length <= maxTransferBytes;
  }

  static bool isValidBirthdayPayload(Birthday birthday) {
    final name = birthday.name.trim();
    final date = birthday.date.trim();
    final note = birthday.note?.trim() ?? '';

    if (name.isEmpty || name.length > maxNameLength) return false;
    if (date.isEmpty || date.length > maxDateLength) return false;
    if (note.length > maxNoteLength) return false;
    return true;
  }

  Map<String, String> _headers({bool includeJsonContentType = false}) {
    return _config.authHeaders(includeJsonContentType: includeJsonContentType);
  }

  Future<http.Response> _executeWithRetry(
    Future<http.Response> Function() send, {
    void Function(SyncStatus)? onStatusChanged,
    void Function()? onRetry,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        final response = await send().timeout(_timeout);
        if (isTransientStatusCode(response.statusCode)) {
          if (attempt >= _maxRetries) {
            throw _TransientHttpException(
              response.statusCode,
              response.request?.url ?? Uri(),
            );
          }
          onStatusChanged?.call(SyncStatus.serverWakingUp);
          onRetry?.call();
          final backoff = _retryBaseDelay * (1 << attempt);
          await _delayFn(backoff);
          attempt += 1;
          continue;
        }
        return response;
      } on TimeoutException {
        if (attempt >= _maxRetries) {
          rethrow;
        }
        onStatusChanged?.call(SyncStatus.serverWakingUp);
        onRetry?.call();
        final backoff = _retryBaseDelay * (1 << attempt);
        await _delayFn(backoff);
        attempt += 1;
      }
    }
  }

  /// Calls GET /api/birthdays over HTTPS on the configured Render backend.
  Future<List<Birthday>> fetchBirthdays({
    void Function(SyncStatus)? onStatusChanged,
    void Function()? onRetry,
  }) async {
    final uri = _config.endpointUri('/api/birthdays');
    if (uri == null) {
      throw StateError('HTTPS API_BASE_URL is not configured.');
    }

    final response = await _executeWithRetry(
      () => _client.get(uri, headers: _headers()),
      onStatusChanged: onStatusChanged,
      onRetry: onRetry,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw http.ClientException(
        'GET /api/birthdays failed (${response.statusCode}).',
        uri,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('Expected a JSON list from /api/birthdays.');
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(
          (row) => Birthday(
            id: row['id'] as int?,
            name: (row['name'] as String?) ?? '',
            date: (row['date'] as String?) ?? '',
            note: row['note'] as String?,
            synced: true,
          ),
        )
        .toList();
  }

  /// Calls POST /api/birthdays over HTTPS with payload-size and retry guards.
  Future<bool> pushBirthday(
    Birthday birthday, {
    void Function(SyncStatus)? onStatusChanged,
    void Function()? onRetry,
  }) async {
    final uri = _config.endpointUri('/api/birthdays');
    if (uri == null) {
      throw StateError('HTTPS API_BASE_URL is not configured.');
    }
    if (!isValidBirthdayPayload(birthday)) {
      throw ArgumentError('Birthday payload failed length or blank validation.');
    }

    final response = await _executeWithRetry(
      () => _client.post(
        uri,
        headers: _headers(includeJsonContentType: true),
        body: jsonEncode(<String, Object?>{
          'name': birthday.name.trim(),
          'date': birthday.date.trim(),
          'note': birthday.note?.trim().isEmpty ?? true
              ? null
              : birthday.note?.trim(),
        }),
      ),
      onStatusChanged: onStatusChanged,
      onRetry: onRetry,
    );

    return response.statusCode >= 200 && response.statusCode < 300;
  }

  /// Calls POST /api/transfer over HTTPS with payload-size, timeout, and retry guards.
  Future<Map<String, Object?>> sendTransfer(
    String data, {
    void Function(SyncStatus)? onStatusChanged,
    void Function()? onRetry,
  }) async {
    final uri = _config.endpointUri('/api/transfer');
    if (uri == null) {
      throw StateError('HTTPS API_BASE_URL is not configured.');
    }
    if (!isValidTransferPayload(data)) {
      throw ArgumentError(
        'Transfer payload must be non-empty and at most $maxTransferBytes bytes.',
      );
    }

    final response = await _executeWithRetry(
      () => _client.post(
        uri,
        headers: _headers(includeJsonContentType: true),
        body: jsonEncode(<String, String>{'data': data}),
      ),
      onStatusChanged: onStatusChanged,
      onRetry: onRetry,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw http.ClientException(
        'POST /api/transfer failed (${response.statusCode}).',
        uri,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const FormatException('Expected a JSON object from /api/transfer.');
  }

  /// Validates that a POST /api/transfer response contains a parseable timestamp.
  static bool hasValidTransferTimestamp(Map<String, Object?> response) {
    final raw = response['timestamp'];
    if (raw is! String || raw.trim().isEmpty) return false;
    return DateTime.tryParse(raw.trim()) != null;
  }

  /// Uploads unsynced local birthdays via POST /api/birthdays and merges GET /api/birthdays without duplicates.
  Future<SyncResult> syncWithBackend({
    void Function(SyncStatus)? onStatusChanged,
  }) async {
    if (!isConfigured) {
      onStatusChanged?.call(SyncStatus.offlineSavedLocally);
      return SyncResult(
        uploadedCount: 0,
        mergedCount: 0,
        remoteCount: 0,
        status: SyncStatus.offlineSavedLocally,
        errorMessage: _config.hasInvalidBaseUrl
            ? 'Offline/Saved Locally — API_BASE_URL must start with https://.'
            : 'Offline/Saved Locally — configure an HTTPS API_BASE_URL via --dart-define to sync.',
      );
    }

    var retries = 0;
    try {
      final unsynced = await LocalDatabase.instance.getUnsyncedBirthdays();
      var uploaded = 0;

      for (final item in unsynced) {
        if (!isValidBirthdayPayload(item)) continue;
        final ok = await pushBirthday(
          item,
          onStatusChanged: onStatusChanged,
          onRetry: () => retries += 1,
        );
        final localId = item.id;
        if (ok && localId != null) {
          await LocalDatabase.instance.markSynced(localId);
          uploaded += 1;
        }
      }

      final remote = await fetchBirthdays(
        onStatusChanged: onStatusChanged,
        onRetry: () => retries += 1,
      );
      final merged = await LocalDatabase.instance.mergeRemoteBirthdays(remote);
      onStatusChanged?.call(SyncStatus.synced);
      return SyncResult(
        uploadedCount: uploaded,
        mergedCount: merged,
        remoteCount: remote.length,
        retryCount: retries,
        status: SyncStatus.synced,
      );
    } on TimeoutException {
      onStatusChanged?.call(SyncStatus.offlineSavedLocally);
      return SyncResult(
        uploadedCount: 0,
        mergedCount: 0,
        remoteCount: 0,
        retryCount: retries,
        status: SyncStatus.offlineSavedLocally,
        isTimeout: true,
        errorMessage:
            'Server Waking Up timed out after retries. Offline/Saved Locally — tap Sync to retry.',
      );
    } on _TransientHttpException {
      onStatusChanged?.call(SyncStatus.offlineSavedLocally);
      return SyncResult(
        uploadedCount: 0,
        mergedCount: 0,
        remoteCount: 0,
        retryCount: retries,
        status: SyncStatus.offlineSavedLocally,
        errorMessage:
            'Render server returned a temporary 502/503. Offline/Saved Locally — tap Sync to retry.',
      );
    } catch (_) {
      onStatusChanged?.call(SyncStatus.offlineSavedLocally);
      return SyncResult(
        uploadedCount: 0,
        mergedCount: 0,
        remoteCount: 0,
        retryCount: retries,
        status: SyncStatus.offlineSavedLocally,
        errorMessage: 'Offline/Saved Locally — unable to reach Render backend over HTTPS.',
      );
    }
  }
}
