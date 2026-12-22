import 'package:flutter/material.dart';

import '../models/birthday.dart';

class AddBirthdaySheet extends StatefulWidget {
  const AddBirthdaySheet({
    super.key,
    this.initialBirthday,
    this.noteEncryptionEnabled = false,
  });

  final Birthday? initialBirthday;
  final bool noteEncryptionEnabled;

  @override
  State<AddBirthdaySheet> createState() => _AddBirthdaySheetState();
}

class _AddBirthdaySheetState extends State<AddBirthdaySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _dateController;
  late final TextEditingController _noteController;

  bool get _isEditing => widget.initialBirthday != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.initialBirthday;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _dateController = TextEditingController(text: existing?.date ?? '');
    _noteController = TextEditingController(text: existing?.note ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(1900, 1, 1);
    final lastDate = DateTime(now.year + 1, 12, 31);
    final parsed = DateTime.tryParse(_dateController.text.trim()) ??
        DateTime(now.year - 20, now.month, now.day);
    final initial = parsed.isBefore(firstDate)
        ? firstDate
        : (parsed.isAfter(lastDate) ? lastDate : parsed);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked == null) return;
    final month = picked.month.toString().padLeft(2, '0');
    final day = picked.day.toString().padLeft(2, '0');
    _dateController.text = '${picked.year}-$month-$day';
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final noteText = _noteController.text.trim();
    final existing = widget.initialBirthday;
    final birthday = Birthday(
      id: existing?.id,
      name: _nameController.text.trim(),
      date: _dateController.text.trim(),
      note: noteText.isEmpty ? null : noteText,
      synced: false,
    );

    Navigator.of(context).pop(birthday);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;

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
              TextFormField(
                controller: _dateController,
                readOnly: true,
                onTap: _pickDate,
                decoration: const InputDecoration(
                  labelText: 'Date',
                  hintText: 'YYYY-MM-DD',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Date is required.';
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
