import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/birthday.dart';
import '../services/backup_service.dart';
import '../services/local_database.dart';

class BackupRestoreOutcome {
  const BackupRestoreOutcome({
    required this.importedCount,
    required this.summary,
  });

  final int importedCount;
  final String summary;
}

class BackupSheet extends StatefulWidget {
  const BackupSheet({super.key, required this.birthdays});

  final List<Birthday> birthdays;

  @override
  State<BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<BackupSheet> {
  final TextEditingController _importController = TextEditingController();
  late String _exportedJson;
  bool _encryptExport = false;
  bool _isRestoring = false;
  String? _statusMessage;
  bool _statusIsError = false;

  bool get _isCipherEnabled => LocalDatabase.instance.isNoteEncryptionEnabled;

  @override
  void initState() {
    super.initState();
    _refreshExportJson();
  }

  void _refreshExportJson() {
    _exportedJson = BackupService.exportToJson(
      widget.birthdays,
      cipher: LocalDatabase.instance.cipher,
      encryptNotes: _encryptExport && _isCipherEnabled,
    );
  }

  @override
  void dispose() {
    _importController.dispose();
    super.dispose();
  }

  Future<void> _copyExport() async {
    await Clipboard.setData(ClipboardData(text: _exportedJson));
    if (!mounted) return;
    setState(() {
      _statusIsError = false;
      _statusMessage = 'Backup JSON copied to clipboard.';
    });
  }

  Future<void> _pasteImport() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (!mounted) return;
    setState(() {
      _importController.text = text;
      _statusMessage = null;
      _statusIsError = false;
    });
  }

  Future<void> _restoreBackup() async {
    if (_isRestoring) return;

    final parsed = BackupService.parseAndValidateJson(
      _importController.text,
      cipher: LocalDatabase.instance.cipher,
    );
    if (parsed.hasError) {
      setState(() {
        _statusIsError = true;
        _statusMessage = parsed.errorMessage;
      });
      return;
    }

    setState(() => _isRestoring = true);
    try {
      final result = await LocalDatabase.instance
          .restoreBirthdaysFromBackup(parsed.validItems);
      final skippedTotal = result.skippedDuplicates + parsed.duplicateCount;
      final summary = 'Restored ${result.importedCount} (synced = false), '
          'skipped $skippedTotal duplicate(s), '
          '${parsed.invalidCount} invalid.';

      if (!mounted) return;
      Navigator.of(context).pop(
        BackupRestoreOutcome(
          importedCount: result.importedCount,
          summary: summary,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isRestoring = false;
        _statusIsError = true;
        _statusMessage = 'Failed to restore backup into local storage.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Offline Backup & Restore',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              'Export (${widget.birthdays.length} local item(s))',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 130),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  _exportedJson,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_isCipherEnabled)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Encrypt notes in backup JSON (AES-256-GCM)',
                  style: TextStyle(fontSize: 12),
                ),
                value: _encryptExport,
                onChanged: (value) {
                  setState(() {
                    _encryptExport = value ?? false;
                    _refreshExportJson();
                  });
                },
              ),
            OutlinedButton.icon(
              onPressed: _copyExport,
              icon: const Icon(Icons.copy_outlined, size: 18),
              label: const Text('Copy Backup JSON'),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Import JSON Backup',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: _pasteImport,
                  icon: const Icon(Icons.paste_outlined, size: 16),
                  label: const Text('Paste'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _importController,
              maxLines: 5,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                hintText: '{"birthdays": [{"name": "Aarav", "date": "1998-05-14"}]}',
                border: OutlineInputBorder(),
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                style: TextStyle(
                  fontSize: 12,
                  color: _statusIsError
                      ? const Color(0xFFB91C1C)
                      : const Color(0xFF15803D),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _isRestoring ? null : _restoreBackup,
                    child: Text(_isRestoring ? 'Restoring...' : 'Restore Backup'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
