import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../models/birthday.dart';

class RemindersTab extends StatelessWidget {
  const RemindersTab({
    super.key,
    required this.birthdays,
    required this.upcomingWindowDays,
    required this.reminderTime,
    required this.onPickReminderTime,
    required this.onEditBirthday,
  });

  final List<Birthday> birthdays;
  final int upcomingWindowDays;
  final TimeOfDay reminderTime;
  final VoidCallback onPickReminderTime;
  final ValueChanged<Birthday> onEditBirthday;

  String _formatCountdown(int days) {
    if (days == 0) return 'Today 🎉';
    if (days == 1) return 'Tomorrow';
    return 'In $days days';
  }

  Future<void> _copyWish(BuildContext context, Birthday item) async {
    final note = item.note?.trim();
    final wish = (note != null && note.isNotEmpty)
        ? 'Happy Birthday ${item.name}! 🎉 $note'
        : 'Happy Birthday ${item.name}! Wishing you joy, health, and success 🎉';
    await Clipboard.setData(ClipboardData(text: wish));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Wish copied for ${item.name}.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final entries = birthdays
        .map((b) => (item: b, days: b.daysUntilNextBirthday(fromDate: now)))
        .where((e) => e.days != null)
        .toList()
      ..sort((a, b) => a.days!.compareTo(b.days!));

    final todayList = entries.where((e) => e.days == 0).toList();
    final soonList = entries
        .where((e) => e.days! > 0 && e.days! <= upcomingWindowDays)
        .toList();
    final laterList =
        entries.where((e) => e.days! > upcomingWindowDays).toList();

    final formattedTime = reminderTime.format(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFFF3E8FF), Color(0xFFFCE7F3)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD8B4FE)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.alarm_outlined,
                  color: BirthdayReminderApp.primaryPurple,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reminder time: $formattedTime',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF3B0764),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Window: Next $upcomingWindowDays days · saved locally',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF5B21B6),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onPickReminderTime,
                child: const Text('Change'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (entries.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Text(
              'No birthdays saved yet. Add a birthday to see upcoming reminders.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          ),
        if (todayList.isNotEmpty) ...[
          _SectionTitle(
            title: 'Today (${todayList.length})',
            color: const Color(0xFF9D174D),
          ),
          ...todayList.map(
            (e) => _ReminderCard(
              item: e.item,
              countdown: _formatCountdown(e.days!),
              highlight: _ReminderHighlight.today,
              onCopyWish: () => _copyWish(context, e.item),
              onEdit: () => onEditBirthday(e.item),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (soonList.isNotEmpty) ...[
          _SectionTitle(
            title: 'Next $upcomingWindowDays Days (${soonList.length})',
            color: const Color(0xFF5B21B6),
          ),
          ...soonList.map(
            (e) => _ReminderCard(
              item: e.item,
              countdown: _formatCountdown(e.days!),
              highlight: _ReminderHighlight.soon,
              onCopyWish: () => _copyWish(context, e.item),
              onEdit: () => onEditBirthday(e.item),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (laterList.isNotEmpty) ...[
          _SectionTitle(
            title: 'Coming Later (${laterList.length})',
            color: const Color(0xFF475569),
          ),
          ...laterList.map(
            (e) => _ReminderCard(
              item: e.item,
              countdown: _formatCountdown(e.days!),
              highlight: _ReminderHighlight.later,
              onCopyWish: () => _copyWish(context, e.item),
              onEdit: () => onEditBirthday(e.item),
            ),
          ),
        ],
      ],
    );
  }
}

enum _ReminderHighlight { today, soon, later }

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.item,
    required this.countdown,
    required this.highlight,
    required this.onCopyWish,
    required this.onEdit,
  });

  final Birthday item;
  final String countdown;
  final _ReminderHighlight highlight;
  final VoidCallback onCopyWish;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final bg = highlight == _ReminderHighlight.today
        ? const Color(0xFFFCE7F3)
        : highlight == _ReminderHighlight.soon
            ? const Color(0xFFF5F0FF)
            : Colors.white;
    final border = highlight == _ReminderHighlight.today
        ? BirthdayReminderApp.accentPink
        : highlight == _ReminderHighlight.soon
            ? const Color(0xFFC4B5FD)
            : const Color(0xFFE2E8F0);
    final accent = highlight == _ReminderHighlight.today
        ? const Color(0xFF9D174D)
        : highlight == _ReminderHighlight.soon
            ? const Color(0xFF5B21B6)
            : const Color(0xFF475569);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E1B4B),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      () {
                        final nextYear = item.nextOccurrenceYear();
                        final age = item.turningAge();
                        final yearPart = nextYear != null ? ' ($nextYear)' : '';
                        final agePart = age != null ? ' · Turns $age' : '';
                        return '${item.formatDisplayDate()} · $countdown$yearPart$agePart';
                      }(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                    if (item.note != null && item.note!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3EFFF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cake_outlined,
                              size: 13,
                              color: BirthdayReminderApp.primaryPurple,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                item.note!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy birthday wish',
                onPressed: onCopyWish,
                icon: const Icon(
                  Icons.copy_outlined,
                  size: 19,
                  color: BirthdayReminderApp.primaryPurple,
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
