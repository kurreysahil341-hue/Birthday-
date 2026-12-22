import 'dart:convert';

import '../models/birthday.dart';
import 'local_database.dart';
import 'secure_note_cipher.dart';
import 'sync_service.dart';

class BackupParseResult {
  final List<Birthday> validItems;
  final int invalidCount;
  final int duplicateCount;
  final String? errorMessage;

  const BackupParseResult({
    required this.validItems,
    required this.invalidCount,
    required this.duplicateCount,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null;
}

class BackupService {
  BackupService._();

  static const int backupVersion = 1;
  static const int maxBackupBytes = 500000;
  static const int maxRecords = 1000;
  static final RegExp _controlChars = RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]');

  static String _sanitizeText(String raw) {
    return raw.replaceAll(_controlChars, '').trim();
  }

  /// Exports local birthdays as a formatted offline JSON backup string.
  /// When [encryptNotes] is true and [cipher] is enabled, notes are encrypted
  /// with AES-256-GCM before serializing. Unreadable encrypted blobs are omitted
  /// rather than exported as raw ciphertext.
  static String exportToJson(
    List<Birthday> items, {
    SecureNoteCipher? cipher,
    bool encryptNotes = false,
  }) {
    final shouldEncrypt = encryptNotes && (cipher?.isEnabled ?? false);
    final payload = <String, Object?>{
      'version': backupVersion,
      'encrypted_notes': shouldEncrypt,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'birthdays': items
          .map(
            (item) {
              String? noteOut = item.note;
              if (SecureNoteCipher.isEncryptedValue(noteOut)) {
                noteOut = cipher?.decryptNote(noteOut);
              }
              if (shouldEncrypt && noteOut != null && noteOut.trim().isNotEmpty) {
                noteOut = cipher!.encryptNote(noteOut);
              }
              return <String, Object?>{
                'name': item.name,
                'date': item.date,
                'note': noteOut,
              };
            },
          )
          .toList(),
    };

    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(payload);
  }

  /// Parses and validates an imported JSON backup string.
  /// Accepts either a top-level JSON array or an object with a `birthdays` array.
  /// When [cipher] is provided, `enc:v1:` notes are decrypted before validation.
  /// Restored items are always marked `synced = false`.
  static BackupParseResult parseAndValidateJson(
    String rawJson, {
    SecureNoteCipher? cipher,
  }) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return const BackupParseResult(
        validItems: <Birthday>[],
        invalidCount: 0,
        duplicateCount: 0,
        errorMessage: 'Paste a JSON backup before restoring.',
      );
    }

    if (utf8.encode(trimmed).length > maxBackupBytes) {
      return const BackupParseResult(
        validItems: <Birthday>[],
        invalidCount: 0,
        duplicateCount: 0,
        errorMessage: 'Backup JSON exceeds the maximum allowed size.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      return const BackupParseResult(
        validItems: <Birthday>[],
        invalidCount: 0,
        duplicateCount: 0,
        errorMessage: 'Invalid JSON format. Check your backup text and try again.',
      );
    }

    final List<dynamic> rawList;
    if (decoded is List<dynamic>) {
      rawList = decoded;
    } else if (decoded is Map<String, dynamic> &&
        decoded['birthdays'] is List<dynamic>) {
      rawList = decoded['birthdays'] as List<dynamic>;
    } else {
      return const BackupParseResult(
        validItems: <Birthday>[],
        invalidCount: 0,
        duplicateCount: 0,
        errorMessage: 'Expected a JSON array or an object with a "birthdays" list.',
      );
    }

    if (rawList.length > maxRecords) {
      return const BackupParseResult(
        validItems: <Birthday>[],
        invalidCount: 0,
        duplicateCount: 0,
        errorMessage: 'Backup exceeds the maximum of $maxRecords records.',
      );
    }

    final validItems = <Birthday>[];
    final seenKeys = <String>{};
    var invalidCount = 0;
    var duplicateCount = 0;

    for (final entry in rawList) {
      if (entry is! Map<String, dynamic>) {
        invalidCount += 1;
        continue;
      }

      final rawName = entry['name'];
      final rawDate = entry['date'];
      final rawNote = entry['note'];

      if (rawName is! String || rawDate is! String) {
        invalidCount += 1;
        continue;
      }
      if (rawNote != null && rawNote is! String) {
        invalidCount += 1;
        continue;
      }

      final name = _sanitizeText(rawName);
      final date = _sanitizeText(rawDate);
      var cleanedNote = rawNote == null ? '' : rawNote.trim();

      if (SecureNoteCipher.isEncryptedValue(cleanedNote)) {
        final decrypted = cipher?.decryptNote(cleanedNote);
        if (decrypted == null) {
          invalidCount += 1;
          continue;
        }
        cleanedNote = _sanitizeText(decrypted);
      } else {
        cleanedNote = _sanitizeText(cleanedNote);
      }

      if (name.isEmpty ||
          name.length > SyncService.maxNameLength ||
          date.isEmpty ||
          date.length > SyncService.maxDateLength ||
          cleanedNote.length > SyncService.maxNoteLength) {
        invalidCount += 1;
        continue;
      }

      final key = LocalDatabase.birthdayDedupKey(name, date);
      if (seenKeys.contains(key)) {
        duplicateCount += 1;
        continue;
      }

      seenKeys.add(key);
      validItems.add(
        Birthday(
          name: name,
          date: date,
          note: cleanedNote.isEmpty ? null : cleanedNote,
          synced: false,
        ),
      );
    }

    return BackupParseResult(
      validItems: validItems,
      invalidCount: invalidCount,
      duplicateCount: duplicateCount,
    );
  }
}
