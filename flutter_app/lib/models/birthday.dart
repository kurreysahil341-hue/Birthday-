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

  static const List<String> _shortMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<int> _maxDaysPerMonth = <int>[
    31,
    29,
    31,
    30,
    31,
    30,
    31,
    31,
    30,
    31,
    30,
    31,
  ];

  /// Parses either `MM-DD` (year optional) or `YYYY-MM-DD` (full birth date).
  /// Returns null when invalid.
  static ({int? year, int month, int day})? parseDateParts(String rawDate) {
    final trimmed = rawDate.trim();
    final fullMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (fullMatch != null) {
      final year = int.tryParse(fullMatch.group(1)!);
      final month = int.tryParse(fullMatch.group(2)!);
      final day = int.tryParse(fullMatch.group(3)!);
      if (year == null || month == null || day == null) return null;
      if (month < 1 || month > 12 || day < 1) return null;
      final lastDay = DateTime(year, month + 1, 0).day;
      if (day > lastDay) return null;
      return (year: year, month: month, day: day);
    }

    final shortMatch = RegExp(r'^(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (shortMatch != null) {
      final month = int.tryParse(shortMatch.group(1)!);
      final day = int.tryParse(shortMatch.group(2)!);
      if (month == null || day == null) return null;
      if (month < 1 || month > 12 || day < 1 || day > _maxDaysPerMonth[month - 1]) {
        return null;
      }
      return (year: null, month: month, day: day);
    }

    return null;
  }

  /// Returns the next calendar occurrence using the current year (or next year if already passed).
  DateTime? nextBirthdayDate({DateTime? fromDate}) {
    final parsed = parseDateParts(date);
    if (parsed == null) return null;

    final reference = fromDate ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);

    DateTime next = _safeBirthdayForYear(today.year, parsed.month, parsed.day);
    if (next.isBefore(today)) {
      next = _safeBirthdayForYear(today.year + 1, parsed.month, parsed.day);
    }
    return next;
  }

  /// Returns days remaining until the next occurrence of this birthday.
  /// Accepts either `MM-DD` or `YYYY-MM-DD`.
  int? daysUntilNextBirthday({DateTime? fromDate}) {
    final next = nextBirthdayDate(fromDate: fromDate);
    if (next == null) return null;

    final reference = fromDate ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    return next.difference(today).inDays;
  }

  /// Returns the year when the next birthday occurs (current year or next year).
  int? nextOccurrenceYear({DateTime? fromDate}) {
    return nextBirthdayDate(fromDate: fromDate)?.year;
  }

  /// Returns age turning on the next birthday if a birth year was saved.
  int? turningAge({DateTime? fromDate}) {
    final parsed = parseDateParts(date);
    final next = nextBirthdayDate(fromDate: fromDate);
    if (parsed == null || parsed.year == null || next == null) return null;
    final age = next.year - parsed.year!;
    return age >= 0 ? age : null;
  }

  /// Formats `06-13` as `13 Jun` and `2003-06-13` as `13 Jun 2003`.
  String formatDisplayDate() {
    final parsed = parseDateParts(date);
    if (parsed == null) return date;
    final base = '${parsed.day} ${_shortMonths[parsed.month - 1]}';
    return parsed.year != null ? '$base ${parsed.year}' : base;
  }

  static DateTime _safeBirthdayForYear(int year, int month, int day) {
    final lastDayOfMonth = DateTime(year, month + 1, 0).day;
    final safeDay = day > lastDayOfMonth ? lastDayOfMonth : day;
    return DateTime(year, month, safeDay);
  }
}
