import 'package:flutter/material.dart';

import '../main.dart';
import '../models/birthday.dart';

class UpcomingStrip extends StatelessWidget {
  const UpcomingStrip({
    super.key,
    required this.birthdays,
    required this.upcomingWindowDays,
    required this.onTapBirthday,
  });

  final List<Birthday> birthdays;
  final int upcomingWindowDays;
  final ValueChanged<Birthday> onTapBirthday;

  static const List<List<Color>> _avatarPalettes = <List<Color>>[
    <Color>[Color(0xFFEDE9FE), Color(0xFF6D28D9)],
    <Color>[Color(0xFFFCE7F3), Color(0xFFBE185D)],
    <Color>[Color(0xFFCCFBF1), Color(0xFF0F766E)],
    <Color>[Color(0xFFDBEAFE), Color(0xFF1D4ED8)],
    <Color>[Color(0xFFFEF3C7), Color(0xFFB45309)],
  ];

  String _shortName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    return parts.first;
  }

  String _initials(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.characters.first.toUpperCase();
    }
    return (parts.first.characters.first + parts[1].characters.first)
        .toUpperCase();
  }

  String _countdownLabel(int days) {
    if (days == 0) return 'Today 🎉';
    if (days == 1) return 'Tomorrow';
    return 'In $days days';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming = birthdays
        .map((b) => (item: b, days: b.daysUntilNextBirthday(fromDate: now)))
        .where((e) => e.days != null)
        .toList()
      ..sort((a, b) => a.days!.compareTo(b.days!));

    if (upcoming.isEmpty) {
      return const SizedBox.shrink();
    }

    final displayItems = upcoming.take(10).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            'Upcoming Birthdays',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
        SizedBox(
          height: 80,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: displayItems.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final entry = displayItems[index];
              final item = entry.item;
              final days = entry.days!;
              final isToday = days == 0;
              final isSoon = days <= upcomingWindowDays;
              final palette = _avatarPalettes[
                  item.name.trim().toLowerCase().hashCode.abs() %
                      _avatarPalettes.length];

              return Material(
                color: isToday ? const Color(0xFFFFF1F7) : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isToday
                        ? BirthdayReminderApp.accentPink
                        : isSoon
                            ? const Color(0xFFC4B5FD)
                            : const Color(0xFFE2E8F0),
                  ),
                ),
                elevation: 1,
                shadowColor: const Color(0x147C3AED),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onTapBirthday(item),
                  child: Container(
                    width: 158,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 21,
                          backgroundColor: palette[0],
                          child: Text(
                            _initials(item.name),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: palette[1],
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _shortName(item.name),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E1B4B),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _countdownLabel(days),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isToday
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isToday
                                      ? const Color(0xFFDB2777)
                                      : isSoon
                                          ? const Color(0xFF6D28D9)
                                          : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
