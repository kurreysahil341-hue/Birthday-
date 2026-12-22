import 'dart:convert';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;

/// Optional AES-256-GCM cipher for local birthday notes stored in SQLite.
///
/// The 32-byte base64 key is read from `--dart-define=LOCAL_ENCRYPTION_KEY=...`
/// (never hardcoded). When no key is supplied, notes pass through unchanged so
/// offline CRUD continues working cleanly.
class SecureNoteCipher {
  SecureNoteCipher({String? base64Key})
      : _key = _parseKey(
          base64Key ?? const String.fromEnvironment('LOCAL_ENCRYPTION_KEY'),
        );

  static const String _prefix = 'enc:v1:';
  final enc.Key? _key;

  bool get isEnabled => _key != null;

  static bool isEncryptedValue(String? value) {
    return value != null && value.startsWith(_prefix);
  }

  static enc.Key? _parseKey(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    try {
      final bytes = base64Decode(trimmed);
      if (bytes.length != 32) return null;
      return enc.Key(Uint8List.fromList(bytes));
    } catch (_) {
      return null;
    }
  }

  String? encryptNote(String? plaintext) {
    if (plaintext == null) return null;
    final clean = plaintext.trim();
    if (clean.isEmpty) return null;

    final key = _key;
    if (key == null) return clean;

    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.gcm));
    final encrypted = encrypter.encrypt(clean, iv: iv);
    return '$_prefix${iv.base64}:${encrypted.base64}';
  }

  String? decryptNote(String? stored) {
    if (stored == null || stored.isEmpty) return null;
    if (!stored.startsWith(_prefix)) return stored;

    final key = _key;
    if (key == null) return null;

    final payload = stored.substring(_prefix.length);
    final separator = payload.indexOf(':');
    if (separator <= 0 || separator >= payload.length - 1) return null;

    try {
      final iv = enc.IV.fromBase64(payload.substring(0, separator));
      final cipherText = payload.substring(separator + 1);
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.gcm));
      return encrypter.decrypt64(cipherText, iv: iv);
    } catch (_) {
      return null;
    }
  }
}
