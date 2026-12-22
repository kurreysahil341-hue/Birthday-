import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../main.dart';
import '../models/birthday.dart';
import '../services/local_database.dart';
import '../services/sync_service.dart';
import '../widgets/sync_verification_banner.dart';
import 'add_birthday_sheet.dart';
import 'backup_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String appBarTitle = 'ऐप निर्माता साहिल कुर्रे';
  static const int _upcomingWindowDays = 7;
  final SyncService _syncService = SyncService(
    config: AppConfig.fromEnvironment(),
  );

  List<Birthday> _birthdays = const <Birthday>[];
  SyncResult? _lastSyncResult;
  SyncStatus _syncStatus = SyncStatus.offlineSavedLocally;
  bool _showChecklist = AppConfig.enableSyncChecklist;
  bool _isLoading = true;
  bool _isSyncing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBirthdays();
  }

  Future<void> _loadBirthdays() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await LocalDatabase.instance.getAllBirthdays();
      if (!mounted) return;
      setState(() {
        _birthdays = items;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load saved birthdays.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openBirthdayForm({Birthday? existing}) async {
    final result = await showModalBottomSheet<Birthday>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AddBirthdaySheet(
        initialBirthday: existing,
        noteEncryptionEnabled: LocalDatabase.instance.isNoteEncryptionEnabled,
      ),
    );

    if (result == null) return;

    try {
      if (existing == null) {
        await LocalDatabase.instance.insertBirthday(result);
      } else {
        await LocalDatabase.instance.updateBirthday(result);
      }
      await _loadBirthdays();
      if (mounted) {
        setState(() => _syncStatus = SyncStatus.offlineSavedLocally);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Failed to save birthday locally.'
                : 'Failed to update birthday locally.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(Birthday birthday) async {
    final id = birthday.id;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Birthday'),
        content: Text('Remove ${birthday.name} from local storage?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await LocalDatabase.instance.deleteBirthday(id);
      await _loadBirthdays();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete birthday.')),
      );
    }
  }

  Future<void> _openBackupSheet() async {
    final outcome = await showModalBottomSheet<BackupRestoreOutcome>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BackupSheet(birthdays: _birthdays),
    );

    if (outcome == null) return;
    await _loadBirthdays();
    if (!mounted) return;
    if (outcome.importedCount > 0) {
      setState(() => _syncStatus = SyncStatus.offlineSavedLocally);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(outcome.summary)),
    );
  }

  Future<void> _handleSync() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);

    final result = await _syncService.syncWithBackend(
      onStatusChanged: (status) {
        if (!mounted) return;
        setState(() => _syncStatus = status);
      },
    );
    await _loadBirthdays();

    if (!mounted) return;
    setState(() {
      _lastSyncResult = result;
      _syncStatus = result.status;
      _isSyncing = false;
    });

    final message = result.hasError
        ? result.errorMessage!
        : 'Synced ${result.uploadedCount} sent, ${result.mergedCount} merged (${result.remoteCount} on server).';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: result.hasError && _syncService.isConfigured
            ? SnackBarAction(
                label: 'Retry',
                onPressed: _handleSync,
              )
            : null,
      ),
    );
  }

  String _formatUpcoming(int? days) {
    if (days == null) return 'Invalid date';
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return 'In $days days';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(appBarTitle),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                BirthdayReminderApp.primaryPurple,
                BirthdayReminderApp.accentPink,
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Backup & Restore JSON',
            onPressed: _openBackupSheet,
            icon: const Icon(Icons.import_export),
          ),
          IconButton(
            tooltip: 'Sync with backend',
            onPressed: _isSyncing ? null : _handleSync,
            icon: _isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_syncStatus != SyncStatus.idle)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: _syncStatus == SyncStatus.synced
                  ? const Color(0xFFDCFCE7)
                  : _syncStatus == SyncStatus.serverWakingUp
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFF3E8FF),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _syncStatus.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _syncStatus == SyncStatus.synced
                            ? const Color(0xFF166534)
                            : _syncStatus == SyncStatus.serverWakingUp
                                ? const Color(0xFF92400E)
                                : const Color(0xFF5B21B6),
                      ),
                    ),
                  ),
                  Text(
                    _syncService.config.readinessLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          if (_showChecklist)
            SyncVerificationBanner(
              lastSyncResult: _lastSyncResult,
              isBackendConfigured: _syncService.isConfigured,
              config: _syncService.config,
              onDismiss: () => setState(() => _showChecklist = false),
            ),
          Expanded(child: _buildBody(context)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openBirthdayForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Birthday'),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _loadBirthdays,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_birthdays.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No birthdays saved yet.',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Tap "Add Birthday" to store your first reminder offline.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: _birthdays.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _birthdays[index];
        final days = item.daysUntilNextBirthday();
        final isToday = days == 0;
        final isUpcoming = days != null && days >= 0 && days <= _upcomingWindowDays;

        final backgroundColor = isToday
            ? const Color(0xFFFCE7F3)
            : isUpcoming
                ? const Color(0xFFF3E8FF)
                : Colors.white;
        final borderColor = isToday
            ? BirthdayReminderApp.accentPink
            : isUpcoming
                ? const Color(0xFFA78BFA)
                : const Color(0xFFE2E8F0);

        final subtitleParts = <String>[
          item.date,
          _formatUpcoming(days),
          item.synced ? 'Synced' : 'Local only',
        ];

        return Material(
          color: backgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderColor),
          ),
          child: ListTile(
            onTap: () => _openBirthdayForm(existing: item),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            title: Text(
              isToday ? '${item.name} — Birthday Today' : item.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 3),
                Text(
                  subtitleParts.join(' · '),
                  style: TextStyle(
                    fontWeight: isUpcoming ? FontWeight.w600 : FontWeight.w400,
                    color: isToday
                        ? const Color(0xFF9D174D)
                        : isUpcoming
                            ? const Color(0xFF5B21B6)
                            : const Color(0xFF475569),
                  ),
                ),
                if (item.note != null && item.note!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.note!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => _openBirthdayForm(existing: item),
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => _confirmDelete(item),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
