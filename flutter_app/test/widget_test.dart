import 'dart:async';
import 'dart:convert';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:birthday_reminder_app/config/app_config.dart';
import 'package:birthday_reminder_app/main.dart';
import 'package:birthday_reminder_app/models/birthday.dart';
import 'package:birthday_reminder_app/services/backup_service.dart';
import 'package:birthday_reminder_app/services/local_database.dart';
import 'package:birthday_reminder_app/services/secure_note_cipher.dart';
import 'package:birthday_reminder_app/services/sync_service.dart';

void main() {
  group('Birthday model & offline defaults', () {
    test('defaults synced to false and maps to/from SQLite cleanly', () {
      const item = Birthday(
        name: 'Aarav Patel',
        date: '1998-05-14',
        note: 'College friend',
      );

      expect(item.synced, isFalse);

      final map = item.toMap();
      expect(map.containsKey('id'), isFalse);
      expect(map['name'], 'Aarav Patel');
      expect(map['date'], '1998-05-14');
      expect(map['note'], 'College friend');
      expect(map['synced'], 0);

      final restored = Birthday.fromMap(<String, Object?>{
        'id': 1,
        ...map,
      });
      expect(restored.id, 1);
      expect(restored.name, 'Aarav Patel');
      expect(restored.date, '1998-05-14');
      expect(restored.note, 'College friend');
      expect(restored.synced, isFalse);
    });

    test('computes upcoming birthday days including leap-year dates', () {
      const leap = Birthday(name: 'Leap Friend', date: '2000-02-29');
      final days = leap.daysUntilNextBirthday(fromDate: DateTime(2026, 2, 27));
      expect(days, 1);
    });

    test('supports optional-year MM-DD dates and tracks current/next year', () {
      const noYear = Birthday(name: 'Sahil', date: '06-13');
      expect(noYear.formatDisplayDate(), '13 Jun');
      expect(noYear.turningAge(fromDate: DateTime(2026, 12, 22)), isNull);
      expect(noYear.nextOccurrenceYear(fromDate: DateTime(2026, 12, 22)), 2027);
      expect(noYear.nextOccurrenceYear(fromDate: DateTime(2026, 5, 1)), 2026);
      expect(
        noYear.daysUntilNextBirthday(fromDate: DateTime(2026, 6, 13)),
        0,
      );

      const leapNoYear = Birthday(name: 'Leap No Year', date: '02-29');
      expect(
        leapNoYear.daysUntilNextBirthday(fromDate: DateTime(2026, 2, 27)),
        1,
      );

      const withYear = Birthday(name: 'Sahil', date: '2003-06-13');
      expect(withYear.formatDisplayDate(), '13 Jun 2003');
      expect(withYear.nextOccurrenceYear(fromDate: DateTime(2026, 12, 22)), 2027);
      expect(withYear.turningAge(fromDate: DateTime(2026, 12, 22)), 24);
    });
  });

  group('Security, backup & sync guardrails', () {
    test('normalizes name and date for duplicate prevention during merge', () {
      final first = LocalDatabase.birthdayDedupKey('  Aarav Patel ', '1998-05-14');
      final second = LocalDatabase.birthdayDedupKey('aarav patel', ' 1998-05-14 ');
      expect(first, second);
    });

    test('enforces HTTPS-only Render URLs and rejects clear-text HTTP', () {
      expect(
        SyncService.isValidHttpsBaseUrl('https://birthday-app.onrender.com'),
        isTrue,
      );
      expect(
        SyncService.isValidHttpsBaseUrl('http://birthday-app.onrender.com'),
        isFalse,
      );
      expect(SyncService.isValidHttpsBaseUrl(''), isFalse);
    });

    test('enforces payload size limits on transfer and birthday payloads', () {
      expect(SyncService.isValidTransferPayload('hello'), isTrue);
      expect(SyncService.isValidTransferPayload('   '), isFalse);
      expect(
        SyncService.isValidTransferPayload('a' * (SyncService.maxTransferBytes + 1)),
        isFalse,
      );

      expect(
        SyncService.isValidBirthdayPayload(
          const Birthday(name: 'Aarav', date: '1998-05-14', note: 'Friend'),
        ),
        isTrue,
      );
      expect(
        SyncService.isValidBirthdayPayload(
          Birthday(name: 'a' * (SyncService.maxNameLength + 1), date: '1998-05-14'),
        ),
        isFalse,
      );
    });

    test('validates ISO-8601 timestamp from POST /api/transfer payload', () {
      expect(
        SyncService.hasValidTransferTimestamp(
          const <String, Object?>{
            'status': 'processed',
            'data': 'hello',
            'timestamp': '2026-12-21T08:00:00Z',
          },
        ),
        isTrue,
      );
      expect(
        SyncService.hasValidTransferTimestamp(
          const <String, Object?>{'data': 'hello', 'timestamp': 'not-a-date'},
        ),
        isFalse,
      );
      expect(
        SyncService.hasValidTransferTimestamp(
          const <String, Object?>{'data': 'hello'},
        ),
        isFalse,
      );
    });

    test('supports pass-through and AES-256-GCM note encryption', () {
      final passthrough = SecureNoteCipher(base64Key: '');
      expect(passthrough.isEnabled, isFalse);
      expect(passthrough.encryptNote('Secret gift'), 'Secret gift');
      expect(passthrough.decryptNote('Secret gift'), 'Secret gift');

      final ephemeralKey = enc.Key.fromSecureRandom(32).base64;
      final cipher = SecureNoteCipher(base64Key: ephemeralKey);
      expect(cipher.isEnabled, isTrue);

      final encrypted = cipher.encryptNote('Surprise party');
      expect(encrypted, isNotNull);
      expect(encrypted, startsWith('enc:v1:'));
      expect(encrypted, isNot(contains('Surprise party')));
      expect(cipher.decryptNote(encrypted), 'Surprise party');
    });

    test('exports and validates offline JSON backups with dedup and synced=false', () {
      const source = <Birthday>[
        Birthday(
          id: 1,
          name: 'Aarav Patel',
          date: '1998-05-14',
          note: 'College friend',
          synced: true,
        ),
      ];

      final exported = BackupService.exportToJson(source);
      final parsedExport = BackupService.parseAndValidateJson(exported);
      expect(parsedExport.hasError, isFalse);
      expect(parsedExport.validItems.length, 1);
      expect(parsedExport.validItems.first.synced, isFalse);

      final mixed = BackupService.parseAndValidateJson(
        '[{"name":"Aarav Patel","date":"1998-05-14","note":"ok"},'
        '{"name":"aarav patel","date":"1998-05-14"},'
        '{"name":"","date":"1998-05-14"},'
        '{"name":"Priya","note":"missing date"}]',
      );
      expect(mixed.hasError, isFalse);
      expect(mixed.validItems.length, 1);
      expect(mixed.duplicateCount, 1);
      expect(mixed.invalidCount, 2);
      expect(mixed.validItems.first.synced, isFalse);
    });

    test('retries transient 502/503 responses and emits serverWakingUp status', () async {
      var calls = 0;
      final transitions = <SyncStatus>[];
      final mockClient = MockClient((_) async {
        calls += 1;
        if (calls == 1) return http.Response('Bad Gateway', 502);
        if (calls == 2) return http.Response('Service Unavailable', 503);
        return http.Response(
          jsonEncode(<Map<String, Object?>>[
            <String, Object?>{
              'id': 1,
              'name': 'Aarav Patel',
              'date': '1998-05-14',
              'note': 'Friend',
            },
          ]),
          200,
        );
      });

      final service = SyncService(
        baseUrl: 'https://birthday-app.onrender.com',
        client: mockClient,
        maxRetries: 2,
        retryBaseDelay: Duration.zero,
        delayFn: (_) async {},
      );

      final items = await service.fetchBirthdays(
        onStatusChanged: transitions.add,
      );

      expect(calls, 3);
      expect(items.length, 1);
      expect(items.first.synced, isTrue);
      expect(transitions, <SyncStatus>[
        SyncStatus.serverWakingUp,
        SyncStatus.serverWakingUp,
      ]);
    });

    test('retries timeout errors cleanly and emits serverWakingUp status', () async {
      var calls = 0;
      final transitions = <SyncStatus>[];
      final mockClient = MockClient((_) async {
        calls += 1;
        if (calls == 1) {
          throw TimeoutException('cold start');
        }
        return http.Response(
          jsonEncode(<String, Object?>{
            'status': 'processed',
            'data': 'ping',
            'processed': 'ping',
            'length': 4,
            'timestamp': '2026-12-21T08:00:00Z',
          }),
          200,
        );
      });

      final service = SyncService(
        baseUrl: 'https://birthday-app.onrender.com',
        client: mockClient,
        maxRetries: 1,
        retryBaseDelay: Duration.zero,
        delayFn: (_) async {},
      );

      final res = await service.sendTransfer(
        'ping',
        onStatusChanged: transitions.add,
      );

      expect(calls, 2);
      expect(SyncService.hasValidTransferTimestamp(res), isTrue);
      expect(transitions, <SyncStatus>[SyncStatus.serverWakingUp]);
    });

    test('classifies transient Render cold-start statuses and UI status labels', () {
      expect(SyncService.isTransientStatusCode(502), isTrue);
      expect(SyncService.isTransientStatusCode(503), isTrue);
      expect(SyncService.isTransientStatusCode(500), isFalse);
      expect(SyncService.isTransientStatusCode(404), isFalse);
      expect(SyncStatus.offlineSavedLocally.label, 'Offline/Saved Locally');
      expect(SyncStatus.serverWakingUp.label, 'Server Waking Up (Retrying)');
      expect(SyncStatus.synced.label, 'Synced');
    });

    test('validates AppConfig offline/online readiness without exposing keys', () {
      final offline = AppConfig(baseUrl: '', syncKey: '');
      expect(offline.isOfflineOnly, isTrue);
      expect(offline.isOnlineSyncReady, isFalse);
      expect(offline.hasInvalidBaseUrl, isFalse);
      expect(offline.hasSyncKey, isFalse);
      expect(offline.authHeaders(), isEmpty);
      expect(offline.readinessLabel, 'Offline mode');

      final invalid = AppConfig(baseUrl: 'http://insecure.onrender.com', syncKey: '');
      expect(invalid.isBackendConfigured, isFalse);
      expect(invalid.hasInvalidBaseUrl, isTrue);
      expect(invalid.readinessLabel, 'Invalid URL (HTTPS required)');

      const testKey = 'ephemeral-test-sync-key';
      final online = AppConfig(
        baseUrl: 'https://birthday-app.onrender.com/',
        syncKey: ' $testKey ',
      );
      expect(online.isOnlineSyncReady, isTrue);
      expect(online.isOfflineOnly, isFalse);
      expect(online.baseUrl, 'https://birthday-app.onrender.com');
      expect(online.hasSyncKey, isTrue);
      expect(
        online.endpointUri('/api/birthdays').toString(),
        'https://birthday-app.onrender.com/api/birthdays',
      );
      expect(
        online.authHeaders(includeJsonContentType: true),
        <String, String>{
          'Content-Type': 'application/json',
          'X-Sync-Key': testKey,
        },
      );
      expect(online.readinessLabel, 'HTTPS ready · Key set');
      expect(online.readinessLabel, isNot(contains(testKey)));
    });

    test('forwards X-Sync-Key header from AppConfig on GET and POST requests', () async {
      final seenHeaders = <Map<String, String>>[];
      final seenPaths = <String>[];
      const testKey = 'header-check-key';

      final mockClient = MockClient((request) async {
        seenHeaders.add(Map<String, String>.from(request.headers));
        seenPaths.add('${request.method} ${request.url.path}');
        if (request.method == 'GET') {
          return http.Response('[]', 200);
        }
        if (request.url.path == '/api/birthdays') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'id': 1,
              'name': 'Aarav',
              'date': '1998-05-14',
              'note': null,
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode(<String, Object?>{
            'status': 'processed',
            'data': 'hello',
            'processed': 'hello',
            'length': 5,
            'timestamp': '2026-12-22T00:00:00Z',
          }),
          200,
        );
      });

      final service = SyncService(
        config: AppConfig(
          baseUrl: 'https://birthday-app.onrender.com',
          syncKey: testKey,
        ),
        client: mockClient,
      );

      await service.fetchBirthdays();
      await service.pushBirthday(const Birthday(name: 'Aarav', date: '1998-05-14'));
      await service.sendTransfer('hello');

      expect(seenPaths, <String>[
        'GET /api/birthdays',
        'POST /api/birthdays',
        'POST /api/transfer',
      ]);
      for (final headers in seenHeaders) {
        expect(headers['X-Sync-Key'], testKey);
      }
    });

    test('clears birthday note explicitly with copyWith(clearNote: true)', () {
      const original = Birthday(
        id: 7,
        name: 'Priya',
        date: '1997-03-11',
        note: 'Old note',
        synced: true,
      );
      final cleared = original.copyWith(clearNote: true, synced: false);
      expect(cleared.note, isNull);
      expect(cleared.synced, isFalse);
      expect(cleared.id, 7);
    });

    test('round-trips encrypted JSON backups and rejects unreadable ciphertext', () {
      final key = enc.Key.fromSecureRandom(32).base64;
      final cipher = SecureNoteCipher(base64Key: key);
      final wrongCipher = SecureNoteCipher(
        base64Key: enc.Key.fromSecureRandom(32).base64,
      );
      const source = <Birthday>[
        Birthday(
          id: 1,
          name: 'Aarav Patel',
          date: '1998-05-14',
          note: 'Secret gift note',
          synced: true,
        ),
      ];

      final exported = BackupService.exportToJson(
        source,
        cipher: cipher,
        encryptNotes: true,
      );
      expect(exported, isNot(contains('Secret gift note')));
      expect(exported, contains('enc:v1:'));

      final restored = BackupService.parseAndValidateJson(
        exported,
        cipher: cipher,
      );
      expect(restored.hasError, isFalse);
      expect(restored.validItems.length, 1);
      expect(restored.validItems.first.note, 'Secret gift note');
      expect(restored.validItems.first.synced, isFalse);

      final rejected = BackupService.parseAndValidateJson(
        exported,
        cipher: wrongCipher,
      );
      expect(rejected.validItems, isEmpty);
      expect(rejected.invalidCount, 1);
      expect(SecureNoteCipher.isEncryptedValue('enc:v1:abc:def'), isTrue);
      expect(SecureNoteCipher.isEncryptedValue('plain'), isFalse);
    });
  });

  group('UI header branding', () {
    testWidgets('renders exact AppBar title ऐप निर्माता साहिल कुर्रे and status bar',
        (tester) async {
      await tester.pumpWidget(const BirthdayReminderApp());
      expect(find.text('ऐप निर्माता साहिल कुर्रे'), findsOneWidget);
      expect(find.text('Offline/Saved Locally'), findsOneWidget);
      expect(find.text('Offline mode'), findsOneWidget);
    });

    testWidgets('switches cleanly between Home, Calendar, Reminders, and Settings',
        (tester) async {
      await tester.pumpWidget(const BirthdayReminderApp());
      await tester.pump();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Reminders'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);

      await tester.tap(find.text('Calendar'));
      await tester.pump();
      expect(find.text('Today'), findsWidgets);

      await tester.tap(find.text('Reminders'));
      await tester.pump();
      expect(find.textContaining('Reminder time:'), findsOneWidget);

      await tester.tap(find.text('Settings'));
      await tester.pump();
      expect(find.text('Reminder Preferences'), findsOneWidget);
      expect(find.text('Backend Status'), findsOneWidget);
      expect(find.text('Local Note Encryption'), findsOneWidget);
    });
  });
}
