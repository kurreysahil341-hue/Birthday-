class AppConfig {
  AppConfig({
    String? baseUrl,
    String? syncKey,
  })  : rawBaseUrl =
            (baseUrl ?? const String.fromEnvironment(apiBaseUrlEnvKey)).trim(),
        syncKey =
            (syncKey ?? const String.fromEnvironment(syncApiKeyEnvKey)).trim(),
        baseUrl = normalizeHttpsBaseUrl(
          baseUrl ?? const String.fromEnvironment(apiBaseUrlEnvKey),
        );

  factory AppConfig.fromEnvironment() => AppConfig();

  static const String apiBaseUrlEnvKey = 'API_BASE_URL';
  static const String syncApiKeyEnvKey = 'SYNC_API_KEY';
  static const String syncKeyHeaderName = 'X-Sync-Key';
  static const String enableSyncChecklistEnvKey = 'ENABLE_SYNC_CHECKLIST';

  static const bool enableSyncChecklist = bool.fromEnvironment(
    enableSyncChecklistEnvKey,
    defaultValue: false,
  );

  final String rawBaseUrl;
  final String syncKey;
  final String? baseUrl;

  bool get isBackendConfigured => baseUrl != null;

  bool get hasInvalidBaseUrl => rawBaseUrl.isNotEmpty && baseUrl == null;

  bool get hasSyncKey => syncKey.isNotEmpty;

  bool get isOnlineSyncReady => isBackendConfigured;

  bool get isOfflineOnly => !isBackendConfigured;

  /// Never exposes the actual [syncKey] value.
  String get readinessLabel {
    if (hasInvalidBaseUrl) {
      return 'Invalid URL (HTTPS required)';
    }
    if (!isBackendConfigured) {
      return 'Offline mode';
    }
    return hasSyncKey ? 'HTTPS ready · Key set' : 'HTTPS ready';
  }

  /// Enforces HTTPS-only transport and rejects clear-text HTTP URLs.
  static String? normalizeHttpsBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || parsed.scheme != 'https' || parsed.host.isEmpty) {
      return null;
    }

    return trimmed.replaceFirst(RegExp(r'/+$'), '');
  }

  static bool isValidHttpsBaseUrl(String raw) {
    return normalizeHttpsBaseUrl(raw) != null;
  }

  Uri? endpointUri(String path) {
    final base = baseUrl;
    if (base == null) return null;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$normalizedPath');
  }

  Map<String, String> authHeaders({bool includeJsonContentType = false}) {
    return <String, String>{
      if (includeJsonContentType) 'Content-Type': 'application/json',
      if (hasSyncKey) syncKeyHeaderName: syncKey,
    };
  }
}
