import 'package:flutter/material.dart';

import '../main.dart';
import '../models/birthday.dart';

class CalendarTab extends StatefulWidget {
  const CalendarTab({
    super.key,
    required this.birthdays,
    required this.onEditBirthday,
    required this.onDeleteBirthday,
    required this.onAddForDate,
    required this.onSelectedDateChanged,
  });

  final List<Birthday> birthdays;
  final ValueChanged<Birthday> onEditBirthday;
  final ValueChanged<Birthday> onDeleteBirthday;
  final ValueChanged<String> onAddForDate;
  final ValueChanged<String> onSelectedDateChanged;

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  static const List<String> _monthNames = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const List<String> _weekdays = <String>[
    'S',
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
  ];

  late DateTime _displayedMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _displayedMonth = DateTime(now.year, now.month, 1);
  }

  String _formatMonthDay(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$m-$d';
  }

  bool _occursOnDay(Birthday birthday, int year, int month, int day) {
    final parsed = Birthday.parseDateParts(birthday.date);
    if (parsed == null) return false;
    final lastDay = DateTime(year, month + 1, 0).day;
    final effectiveDay = parsed.day > lastDay ? lastDay : parsed.day;
    return parsed.month == month && effectiveDay == day;
  }

  List<Birthday> _birthdaysOnDate(DateTime date) {
    return widget.birthdays
        .where((b) => _occursOnDay(b, date.year, date.month, date.day))
        .toList();
  }

  List<Birthday> _birthdaysInMonth(DateTime monthStart) {
    return widget.birthdays.where((b) {
      final parsed = Birthday.parseDateParts(b.date);
      return parsed != null && parsed.month == monthStart.month;
    }).toList()
      ..sort((a, b) {
        final pa = Birthday.parseDateParts(a.date)?.day ?? 99;
        final pb = Birthday.parseDateParts(b.date)?.day ?? 99;
        return pa.compareTo(pb);
      });
  }

  void _changeMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
  }

  void _selectDate(DateTime date) {
    setState(() => _selectedDate = date);
    widget.onSelectedDateChanged(_formatMonthDay(date));
  }

  void _jumpToToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _displayedMonth = DateTime(now.year, now.month, 1);
      _selectedDate = today;
    });
    widget.onSelectedDateChanged(_formatMonthDay(today));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final leadingBlanks = _displayedMonth.weekday % 7; // Sunday = 0
    final totalCells = leadingBlanks + daysInMonth;

    final selectedItems = _birthdaysOnDate(_selectedDate);
    final monthItems = _birthdaysInMonth(_displayedMonth);
    final selectedLabel =
        '${_monthNames[_selectedDate.month - 1]} ${_selectedDate.day}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x107C3AED),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      '${_monthNames[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E1B4B),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _jumpToToday,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text('Today', style: TextStyle(fontSize: 12)),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: _weekdays
                    .map(
                      (day) => Expanded(
                        child: Text(
                          day,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1.05,
                ),
                itemBuilder: (context, index) {
                  if (index < leadingBlanks) {
                    return const SizedBox.shrink();
                  }
                  final day = index - leadingBlanks + 1;
                  final cellDate = DateTime(
                    _displayedMonth.year,
                    _displayedMonth.month,
                    day,
                  );
                  final isSelected = cellDate == _selectedDate;
                  final isToday = cellDate == today;
                  final hasBirthday = widget.birthdays.any(
                    (b) => _occursOnDay(
                      b,
                      cellDate.year,
                      cellDate.month,
                      cellDate.day,
                    ),
                  );

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _selectDate(cellDate),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? BirthdayReminderApp.primaryPurple
                            : isToday
                                ? const Color(0xFFF3E8FF)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: isToday && !isSelected
                            ? Border.all(color: const Color(0xFFA78BFA))
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: (isSelected || isToday || hasBirthday)
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF1E293B),
                            ),
                          ),
                          if (hasBirthday)
                            Container(
                              margin: const EdgeInsets.only(top: 2),
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? Colors.white
                                    : BirthdayReminderApp.accentPink,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Birthdays on $selectedLabel',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  widget.onAddForDate(_formatMonthDay(_selectedDate)),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add on date', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (selectedItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Text(
              'No birthdays on this date.',
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          )
        else
          ...selectedItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _MiniBirthdayCard(
                item: item,
                onEdit: () => widget.onEditBirthday(item),
                onDelete: () => widget.onDeleteBirthday(item),
              ),
            ),
          ),
        if (monthItems.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'All in ${_monthNames[_displayedMonth.month - 1]} (${monthItems.length})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 8),
          ...monthItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _MiniBirthdayCard(
                item: item,
                onEdit: () => widget.onEditBirthday(item),
                onDelete: () => widget.onDeleteBirthday(item),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MiniBirthdayCard extends StatelessWidget {
  const _MiniBirthdayCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final Birthday item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        onTap: onEdit,
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFF3E8FF),
          child: Icon(
            Icons.cake_outlined,
            size: 18,
            color: BirthdayReminderApp.primaryPurple,
          ),
        ),
        title: Text(
          item.name,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E1B4B),
          ),
        ),
        subtitle: Text(
          '${item.formatDisplayDate()} · ${item.synced ? 'Synced' : 'Local only'}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined, size: 19),
              onPressed: onEdit,
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, size: 19),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
