class Birthday {
  final int? id;
  final String name;
  final String date;
  final String? note;
  final bool synced;

  const Birthday({
    this.id,
    required this.name,
    required this.date,
    this.note,
    this.synced = false,
  });

  Birthday copyWith({
    int? id,
    String? name,
    String? date,
    String? note,
    bool clearNote = false,
    bool? synced,
  }) {
    return Birthday(
      id: id ?? this.id,
      name: name ?? this.name,
      date: date ?? this.date,
      note: clearNote ? null : (note ?? this.note),
      synced: synced ?? this.synced,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'name': name,
      'date': date,
      'note': note,
      'synced': synced ? 1 : 0,
    };
  }

  factory Birthday.fromMap(Map<String, Object?> map) {
    final rawSynced = map['synced'];
    return Birthday(
      id: map['id'] as int?,
      name: map['name'] as String,
      date: map['date'] as String,
      note: map['note'] as String?,
      synced: rawSynced == 1 || rawSynced == true,
    );
  }

  /// Returns days remaining until the next occurrence of this birthday.
  /// Returns null when [date] cannot be parsed as YYYY-MM-DD.
  int? daysUntilNextBirthday({DateTime? fromDate}) {
    final parsed = DateTime.tryParse(date.trim());
    if (parsed == null) return null;

    final reference = fromDate ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);

    DateTime next = _safeBirthdayForYear(today.year, parsed.month, parsed.day);
    if (next.isBefore(today)) {
      next = _safeBirthdayForYear(today.year + 1, parsed.month, parsed.day);
    }

    return next.difference(today).inDays;
  }

  static DateTime _safeBirthdayForYear(int year, int month, int day) {
    final lastDayOfMonth = DateTime(year, month + 1, 0).day;
    final safeDay = day > lastDayOfMonth ? lastDayOfMonth : day;
    return DateTime(year, month, safeDay);
  }
}
