import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/birthday.dart';

class AddBirthdaySheet extends StatefulWidget {
  const AddBirthdaySheet({
    super.key,
    this.initialBirthday,
    this.initialDate,
    this.noteEncryptionEnabled = false,
  });

  final Birthday? initialBirthday;
  final String? initialDate;
  final bool noteEncryptionEnabled;

  @override
  State<AddBirthdaySheet> createState() => _AddBirthdaySheetState();
}

class _AddBirthdaySheetState extends State<AddBirthdaySheet> {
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

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _yearController;
  late final TextEditingController _noteController;
  late int _selectedMonth;
  late int _selectedDay;

  bool get _isEditing => widget.initialBirthday != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.initialBirthday;
    final now = DateTime.now();
    final seed = existing?.date ?? widget.initialDate ?? '';
    final parsed = Birthday.parseDateParts(seed);

    _nameController = TextEditingController(text: existing?.name ?? '');
    _selectedMonth = parsed?.month ?? now.month;
    _selectedDay = parsed?.day ?? now.day;
    _yearController = TextEditingController(
      text: parsed?.year?.toString() ?? '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _yearController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _daysInSelectedMonth => _maxDaysPerMonth[_selectedMonth - 1];

  String _composeDate() {
    final m = _selectedMonth.toString().padLeft(2, '0');
    final d = _selectedDay.toString().padLeft(2, '0');
    final rawYear = _yearController.text.trim();
    if (rawYear.isEmpty) {
      return '$m-$d';
    }
    final year = int.tryParse(rawYear);
    if (year == null) {
      return '$m-$d';
    }
    // Clamp Feb 29 only when a non-leap birth year is explicitly provided.
    final lastDay = DateTime(year, _selectedMonth + 1, 0).day;
    final safeDay = _selectedDay > lastDay ? lastDay : _selectedDay;
    return '$year-$m-${safeDay.toString().padLeft(2, '0')}';
  }

  String _buildPreviewHint() {
    final now = DateTime.now();
    final rawYear = _yearController.text.trim();
    if (rawYear.isNotEmpty) {
      final parsedYear = int.tryParse(rawYear);
      if (rawYear.length != 4 ||
          parsedYear == null ||
          parsedYear < 1900 ||
          parsedYear > now.year) {
        return 'Enter a birth year (1900–${now.year}) or leave empty.';
      }
      final lastDay = DateTime(parsedYear, _selectedMonth + 1, 0).day;
      if (_selectedDay > lastDay) {
        return 'Feb 29 only exists in leap years. Clear year or choose Feb 28.';
      }
    }
    final candidate = Birthday(name: 'Preview', date: _composeDate());
    final nextYear = candidate.nextOccurrenceYear(fromDate: now);
    final age = candidate.turningAge(fromDate: now);
    final monthShort = _monthNames[_selectedMonth - 1].substring(0, 3);
    if (nextYear == null) {
      return 'Select a valid day and month.';
    }
    if (age != null) {
      return 'Next: $_selectedDay $monthShort $nextYear · Turns $age';
    }
    return 'Next: $_selectedDay $monthShort $nextYear (auto-updates every year)';
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final noteText = _noteController.text.trim();
    final existing = widget.initialBirthday;
    final birthday = Birthday(
      id: existing?.id,
      name: _nameController.text.trim(),
      date: _composeDate(),
      note: noteText.isEmpty ? null : noteText,
      synced: false,
    );

    Navigator.of(context).pop(birthday);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    final currentYear = DateTime.now().year;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, viewInsets.bottom + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing ? 'Edit Birthday' : 'Add Birthday',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'Enter full name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name is required.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int>(
                      value: _selectedMonth,
                      decoration: const InputDecoration(
                        labelText: 'Month',
                        border: OutlineInputBorder(),
                      ),
                      items: List<DropdownMenuItem<int>>.generate(
                        12,
                        (index) => DropdownMenuItem<int>(
                          value: index + 1,
                          child: Text(_monthNames[index]),
                        ),
                      ),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _selectedMonth = value;
                          if (_selectedDay > _daysInSelectedMonth) {
                            _selectedDay = _daysInSelectedMonth;
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      value: _selectedDay,
                      decoration: const InputDecoration(
                        labelText: 'Day',
                        border: OutlineInputBorder(),
                      ),
                      items: List<DropdownMenuItem<int>>.generate(
                        _daysInSelectedMonth,
                        (index) => DropdownMenuItem<int>(
                          value: index + 1,
                          child: Text('${index + 1}'),
                        ),
                      ),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _selectedDay = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _yearController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: InputDecoration(
                  labelText: 'Birth Year (optional)',
                  hintText: 'Leave empty or e.g. 2003',
                  helperText: _buildPreviewHint(),
                  border: const OutlineInputBorder(),
                  suffixIcon: _yearController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear year',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            setState(() => _yearController.clear());
                          },
                        ),
                ),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  final raw = value?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  final year = int.tryParse(raw);
                  if (year == null || year < 1900 || year > currentYear) {
                    return 'Enter a birth year between 1900 and $currentYear, or leave empty.';
                  }
                  final lastDay = DateTime(year, _selectedMonth + 1, 0).day;
                  if (_selectedDay > lastDay) {
                    return 'Feb 29 only exists in leap years. Clear year or choose Feb 28.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                textInputAction: TextInputAction.done,
                maxLines: 2,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Gift idea or relation',
                  helperText: widget.noteEncryptionEnabled
                      ? 'Encrypted locally (AES-256-GCM)'
                      : null,
                  border: const OutlineInputBorder(),
                ),
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submit,
                      child: Text(_isEditing ? 'Update Locally' : 'Save Locally'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
