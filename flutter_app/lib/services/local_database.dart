import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/birthday.dart';
import 'secure_note_cipher.dart';

class LocalDatabase {
  LocalDatabase._({SecureNoteCipher? cipher})
      : _cipher = cipher ?? SecureNoteCipher();

  static final LocalDatabase instance = LocalDatabase._();

  static const String _dbName = 'birthdays.db';
  static const int _dbVersion = 1;
  static const String tableBirthdays = 'birthdays';
  static const String tableSettings = 'app_settings';

  final SecureNoteCipher _cipher;
  Database? _database;

  SecureNoteCipher get cipher => _cipher;

  bool get isNoteEncryptionEnabled => _cipher.isEnabled;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;

    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    _database = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE $tableBirthdays (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            date TEXT NOT NULL,
            note TEXT,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS $tableSettings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );

    await _database!.execute('''
      CREATE TABLE IF NOT EXISTS $tableSettings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    return _database!;
  }

  Birthday _fromRow(Map<String, Object?> row) {
    final raw = Birthday.fromMap(row);
    final decrypted = _cipher.decryptNote(raw.note);
    return raw.copyWith(note: decrypted, clearNote: decrypted == null);
  }

  /// Inserts a birthday locally (defaulting [synced] to false for offline entries).
  Future<Birthday> insertBirthday(Birthday birthday) async {
    final db = await database;
    final cleanNote = birthday.note?.trim();
    final plainNote = (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote;
    final entry = birthday.copyWith(
      name: birthday.name.trim(),
      date: birthday.date.trim(),
      note: plainNote,
      clearNote: plainNote == null,
      synced: false,
    );

    final map = entry.toMap()..remove('id');
    map['note'] = _cipher.encryptNote(plainNote);

    final id = await db.insert(
      tableBirthdays,
      map,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    return entry.copyWith(id: id);
  }

  /// Updates an existing birthday locally and marks it unsynced until synced with the backend.
  Future<Birthday> updateBirthday(Birthday birthday) async {
    final existingId = birthday.id;
    if (existingId == null) {
      throw ArgumentError('Cannot update a birthday without a local id.');
    }

    final db = await database;
    final cleanNote = birthday.note?.trim();
    final plainNote = (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote;
    final updated = birthday.copyWith(
      name: birthday.name.trim(),
      date: birthday.date.trim(),
      note: plainNote,
      clearNote: plainNote == null,
      synced: false,
    );

    await db.update(
      tableBirthdays,
      <String, Object?>{
        'name': updated.name,
        'date': updated.date,
        'note': _cipher.encryptNote(plainNote),
        'synced': 0,
      },
      where: 'id = ?',
      whereArgs: <Object>[existingId],
    );

    return updated;
  }

  /// Deletes a birthday record by local [id].
  Future<int> deleteBirthday(int id) async {
    final db = await database;
    return db.delete(
      tableBirthdays,
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  /// Marks a local birthday entry as synced after backend confirmation.
  Future<void> markSynced(int id) async {
    final db = await database;
    await db.update(
      tableBirthdays,
      const <String, Object?>{'synced': 1},
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  /// Reads all stored birthdays and sorts them for upcoming display.
  Future<List<Birthday>> getAllBirthdays() async {
    final db = await database;
    final rows = await db.query(tableBirthdays);
    final items = rows.map(_fromRow).toList();
    final now = DateTime.now();

    items.sort((a, b) {
      final daysA = a.daysUntilNextBirthday(fromDate: now) ?? 99999;
      final daysB = b.daysUntilNextBirthday(fromDate: now) ?? 99999;
      final cmp = daysA.compareTo(daysB);
      if (cmp != 0) return cmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return items;
  }

  /// Normalizes name and date into a stable key for duplicate prevention during sync merge.
  static String birthdayDedupKey(String name, String date) {
    return '${name.trim().toLowerCase()}|${date.trim()}';
  }

  /// Merges remote birthdays into SQLite while skipping items whose normalized
  /// (name, date) already exist locally. Returns the number of newly inserted rows.
  Future<int> mergeRemoteBirthdays(List<Birthday> remoteItems) async {
    final db = await database;
    final existingRows = await db.query(
      tableBirthdays,
      columns: const <String>['name', 'date'],
    );
    final seenKeys = existingRows
        .map(
          (row) => birthdayDedupKey(
            (row['name'] as String?) ?? '',
            (row['date'] as String?) ?? '',
          ),
        )
        .toSet();

    var insertedCount = 0;
    for (final item in remoteItems) {
      final cleanName = item.name.trim();
      final cleanDate = item.date.trim();
      if (cleanName.isEmpty || cleanDate.isEmpty) continue;

      final key = birthdayDedupKey(cleanName, cleanDate);
      if (seenKeys.contains(key)) continue;

      final cleanNote = item.note?.trim();
      final plainNote = (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote;
      final entry = Birthday(
        name: cleanName,
        date: cleanDate,
        note: plainNote,
        synced: true,
      );

      final map = entry.toMap()..remove('id');
      map['note'] = _cipher.encryptNote(plainNote);

      await db.insert(
        tableBirthdays,
        map,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      seenKeys.add(key);
      insertedCount += 1;
    }

    return insertedCount;
  }

  /// Restores validated backup entries into SQLite while skipping duplicates
  /// against existing local records. Every restored row is saved with synced = false.
  Future<({int importedCount, int skippedDuplicates})> restoreBirthdaysFromBackup(
    List<Birthday> items,
  ) async {
    final db = await database;
    final existingRows = await db.query(
      tableBirthdays,
      columns: const <String>['name', 'date'],
    );
    final seenKeys = existingRows
        .map(
          (row) => birthdayDedupKey(
            (row['name'] as String?) ?? '',
            (row['date'] as String?) ?? '',
          ),
        )
        .toSet();

    var importedCount = 0;
    var skippedDuplicates = 0;

    for (final item in items) {
      final cleanName = item.name.trim();
      final cleanDate = item.date.trim();
      if (cleanName.isEmpty || cleanDate.isEmpty) continue;

      final key = birthdayDedupKey(cleanName, cleanDate);
      if (seenKeys.contains(key)) {
        skippedDuplicates += 1;
        continue;
      }

      final cleanNote = item.note?.trim();
      final plainNote = (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote;
      final entry = Birthday(
        name: cleanName,
        date: cleanDate,
        note: plainNote,
        synced: false,
      );

      final map = entry.toMap()..remove('id');
      map['note'] = _cipher.encryptNote(plainNote);

      await db.insert(
        tableBirthdays,
        map,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      seenKeys.add(key);
      importedCount += 1;
    }

    return (importedCount: importedCount, skippedDuplicates: skippedDuplicates);
  }

  /// Fetches birthdays that have not yet been synced to the remote backend.
  Future<List<Birthday>> getUnsyncedBirthdays() async {
    final db = await database;
    final rows = await db.query(
      tableBirthdays,
      where: 'synced = ?',
      whereArgs: const <Object>[0],
      orderBy: 'id ASC',
    );
    return rows.map(_fromRow).toList();
  }

  /// Reads a locally persisted preference value (null when unset).
  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      tableSettings,
      columns: const <String>['value'],
      where: 'key = ?',
      whereArgs: <Object>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  /// Persists a preference value locally using parameterized SQL.
  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      tableSettings,
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
