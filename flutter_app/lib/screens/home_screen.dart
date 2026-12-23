import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../main.dart';
import '../models/birthday.dart';
import '../services/local_database.dart';
import '../services/sync_service.dart';
import '../widgets/calendar_tab.dart';
import '../widgets/reminders_tab.dart';
import '../widgets/settings_tab.dart';
import '../widgets/sync_verification_banner.dart';
import '../widgets/upcoming_strip.dart';
import 'add_birthday_sheet.dart';
import 'backup_sheet.dart';

enum _BirthdayFilter {
  all,
  today,
  next7Days,
  next30Days,
  localOnly,
  synced,
}

extension _BirthdayFilterLabel on _BirthdayFilter {
  String get label {
    switch (this) {
      case _BirthdayFilter.all:
        return 'All birthdays';
      case _BirthdayFilter.today:
        return 'Today';
      case _BirthdayFilter.next7Days:
        return 'Next 7 days';
      case _BirthdayFilter.next30Days:
        return 'Next 30 days';
      case _BirthdayFilter.localOnly:
        return 'Local only (unsynced)';
      case _BirthdayFilter.synced:
        return 'Synced';
    }
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String appBarTitle = 'ऐप निर्माता साहिल कुर्रे';
  static const String _prefUpcomingWindow = 'upcoming_window_days';
  static const String _prefReminderTime = 'reminder_time';

  final SyncService _syncService = SyncService(
    config: AppConfig.fromEnvironment(),
  );
  final TextEditingController _searchController = TextEditingController();

  List<Birthday> _birthdays = const <Birthday>[];
  SyncResult? _lastSyncResult;
  SyncStatus _syncStatus = SyncStatus.offlineSavedLocally;
  int _selectedTab = 0;
  int _upcomingWindowDays = 7;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 9, minute: 0);
  _BirthdayFilter _activeFilter = _BirthdayFilter.all;
  String _searchQuery = '';
  String? _calendarSelectedDate;
  bool _showChecklist = AppConfig.enableSyncChecklist;
  bool _isLoading = true;
  bool _isSyncing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadBirthdays();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    try {
      final rawWindow =
          await LocalDatabase.instance.getSetting(_prefUpcomingWindow);
      final rawTime = await LocalDatabase.instance.getSetting(_prefReminderTime);

      int window = _upcomingWindowDays;
      if (rawWindow != null) {
        final parsed = int.tryParse(rawWindow);
        if (parsed != null && (parsed == 7 || parsed == 14 || parsed == 30)) {
          window = parsed;
        }
      }

      TimeOfDay time = _reminderTime;
      if (rawTime != null) {
        final parts = rawTime.split(':');
        if (parts.length == 2) {
          final h = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
            time = TimeOfDay(hour: h, minute: m);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _upcomingWindowDays = window;
        _reminderTime = time;
      });
    } catch (_) {
      // Keep safe defaults if local storage is unavailable (e.g. widget tests).
    }
  }

  Future<void> _setUpcomingWindow(int days) async {
    setState(() => _upcomingWindowDays = days);
    try {
      await LocalDatabase.instance
          .setSetting(_prefUpcomingWindow, days.toString());
    } catch (_) {
      // Non-fatal preference persistence error.
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked == null || !mounted) return;

    setState(() => _reminderTime = picked);
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    try {
      await LocalDatabase.instance.setSetting(_prefReminderTime, '$hh:$mm');
    } catch (_) {
      // Non-fatal preference persistence error.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Reminder time set to ${picked.format(context)}.')),
    );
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

  Future<void> _openBirthdayForm({
    Birthday? existing,
    String? initialDate,
  }) async {
    final result = await showModalBottomSheet<Birthday>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AddBirthdaySheet(
        initialBirthday: existing,
        initialDate: initialDate,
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

  Future<void> _openFilterSheet() async {
    final picked = await showModalBottomSheet<_BirthdayFilter>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 8, bottom: 8),
                child: Text(
                  'Filter Birthdays',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E1B4B),
                  ),
                ),
              ),
              ..._BirthdayFilter.values.map(
                (filter) => ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  title: Text(filter.label),
                  trailing: filter == _activeFilter
                      ? const Icon(
                          Icons.check_circle,
                          color: BirthdayReminderApp.primaryPurple,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(filter),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (picked == null || !mounted) return;
    setState(() => _activeFilter = picked);
  }

  List<Birthday> _filteredBirthdays() {
    final query = _searchQuery.trim().toLowerCase();
    final now = DateTime.now();

    return _birthdays.where((item) {
      if (query.isNotEmpty) {
        final nameMatch = item.name.toLowerCase().contains(query);
        final dateMatch = item.date.toLowerCase().contains(query);
        final noteMatch = (item.note ?? '').toLowerCase().contains(query);
        if (!nameMatch && !dateMatch && !noteMatch) return false;
      }

      switch (_activeFilter) {
        case _BirthdayFilter.all:
          return true;
        case _BirthdayFilter.today:
          return item.daysUntilNextBirthday(fromDate: now) == 0;
        case _BirthdayFilter.next7Days:
          final days = item.daysUntilNextBirthday(fromDate: now);
          return days != null && days >= 0 && days <= 7;
        case _BirthdayFilter.next30Days:
          final days = item.daysUntilNextBirthday(fromDate: now);
          return days != null && days >= 0 && days <= 30;
        case _BirthdayFilter.localOnly:
          return !item.synced;
        case _BirthdayFilter.synced:
          return item.synced;
      }
    }).toList();
  }

  String _formatUpcoming(int? days) {
    if (days == null) return 'Invalid date';
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return 'In $days days';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcomingCount = _birthdays.where((b) {
      final days = b.daysUntilNextBirthday(fromDate: now);
      return days != null && days >= 0 && days <= _upcomingWindowDays;
    }).length;
    final unsyncedCount = _birthdays.where((b) => !b.synced).length;

    final statusBgColor = _syncStatus == SyncStatus.synced
        ? const Color(0xFFDCFCE7)
        : _syncStatus == SyncStatus.serverWakingUp
            ? const Color(0xFFFEF3C7)
            : const Color(0xFFF3E8FF);

    return Scaffold(
      appBar: AppBar(
        backgroundColor:
            _syncStatus != SyncStatus.idle ? statusBgColor : Colors.transparent,
        title: const Text(
          appBarTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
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
          if (_syncStatus != SyncStatus.idle) _buildStatusStrip(),
          if (_showChecklist && _selectedTab == 0)
            SyncVerificationBanner(
              lastSyncResult: _lastSyncResult,
              isBackendConfigured: _syncService.isConfigured,
              config: _syncService.config,
              onDismiss: () => setState(() => _showChecklist = false),
            ),
          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: <Widget>[
                _buildHomeTab(context),
                CalendarTab(
                  birthdays: _birthdays,
                  onEditBirthday: (item) => _openBirthdayForm(existing: item),
                  onDeleteBirthday: _confirmDelete,
                  onAddForDate: (isoDate) =>
                      _openBirthdayForm(initialDate: isoDate),
                  onSelectedDateChanged: (isoDate) =>
                      _calendarSelectedDate = isoDate,
                ),
                RemindersTab(
                  birthdays: _birthdays,
                  upcomingWindowDays: _upcomingWindowDays,
                  reminderTime: _reminderTime,
                  onPickReminderTime: _pickReminderTime,
                  onEditBirthday: (item) => _openBirthdayForm(existing: item),
                ),
                SettingsTab(
                  config: _syncService.config,
                  totalCount: _birthdays.length,
                  unsyncedCount: unsyncedCount,
                  upcomingCount: upcomingCount,
                  upcomingWindowDays: _upcomingWindowDays,
                  reminderTime: _reminderTime,
                  noteEncryptionEnabled:
                      LocalDatabase.instance.isNoteEncryptionEnabled,
                  showChecklist: _showChecklist,
                  isSyncing: _isSyncing,
                  onSyncNow: _handleSync,
                  onOpenBackup: _openBackupSheet,
                  onPickReminderTime: _pickReminderTime,
                  onUpcomingWindowChanged: _setUpcomingWindow,
                  onToggleChecklist: (value) =>
                      setState(() => _showChecklist = value),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: (_selectedTab == 0 || _selectedTab == 1)
          ? FloatingActionButton.extended(
              onPressed: () => _openBirthdayForm(
                initialDate: _selectedTab == 1 ? _calendarSelectedDate : null,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              icon: const Icon(Icons.add),
              label: const Text(
                'Add Birthday',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            )
          : null,
      bottomNavigationBar: _BottomNavBar(
        selectedIndex: _selectedTab,
        hasUpcomingBadge: upcomingCount > 0,
        onTap: (index) => setState(() => _selectedTab = index),
      ),
    );
  }

  Widget _buildStatusStrip() {
    final statusColor = _syncStatus == SyncStatus.synced
        ? const Color(0xFF166534)
        : _syncStatus == SyncStatus.serverWakingUp
            ? const Color(0xFF92400E)
            : const Color(0xFF5B21B6);
    final bgColor = _syncStatus == SyncStatus.synced
        ? const Color(0xFFDCFCE7)
        : _syncStatus == SyncStatus.serverWakingUp
            ? const Color(0xFFFEF3C7)
            : const Color(0xFFF3E8FF);
    final dotColor = _syncService.config.hasInvalidBaseUrl
        ? const Color(0xFFDC2626)
        : _syncService.config.isBackendConfigured
            ? const Color(0xFF16A34A)
            : const Color(0xFF22C55E);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      color: bgColor,
      child: Row(
        children: [
          Expanded(
            child: Text(
              _syncStatus.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ),
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
            ),
          ),
          Text(
            _syncService.config.readinessLabel,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    final hasFilter = _activeFilter != _BirthdayFilter.all;
    final hasQuery = _searchQuery.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFCBD5E1)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0D7C3AED),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                const Padding(
                  padding: EdgeInsets.only(left: 14, right: 8),
                  child: Icon(
                    Icons.search,
                    size: 20,
                    color: Color(0xFF64748B),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: const InputDecoration(
                      hintText: 'Search birthdays...',
                      hintStyle: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF64748B),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                if (hasQuery)
                  IconButton(
                    tooltip: 'Clear search',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
                IconButton(
                  tooltip: 'Filter birthdays',
                  icon: Icon(
                    Icons.tune,
                    size: 20,
                    color: hasFilter
                        ? BirthdayReminderApp.primaryPurple
                        : const Color(0xFF64748B),
                  ),
                  onPressed: _openFilterSheet,
                ),
              ],
            ),
          ),
          if (hasFilter)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InputChip(
                label: Text(
                  _activeFilter.label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF5B21B6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                backgroundColor: const Color(0xFFF3E8FF),
                side: const BorderSide(color: Color(0xFFC4B5FD)),
                onDeleted: () =>
                    setState(() => _activeFilter = _BirthdayFilter.all),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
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
      return ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          _buildSearchBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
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
        ],
      );
    }

    final filtered = _filteredBirthdays();
    final showUpcomingStrip =
        _searchQuery.trim().isEmpty && _activeFilter == _BirthdayFilter.all;

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        _buildSearchBar(),
        if (showUpcomingStrip)
          UpcomingStrip(
            birthdays: _birthdays,
            upcomingWindowDays: _upcomingWindowDays,
            onTapBirthday: (item) => _openBirthdayForm(existing: item),
          ),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Column(
              children: [
                const Text(
                  'No matching birthdays found.',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                      _activeFilter = _BirthdayFilter.all;
                    });
                  },
                  child: const Text('Clear search & filter'),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              children: filtered
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildBirthdayCard(context, item),
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildBirthdayCard(BuildContext context, Birthday item) {
    final days = item.daysUntilNextBirthday();
    final isToday = days == 0;
    final isUpcoming =
        days != null && days >= 0 && days <= _upcomingWindowDays;

    final backgroundColor = isToday
        ? const Color(0xFFFCE7F3)
        : isUpcoming
            ? const Color(0xFFF9F5FF)
            : Colors.white;
    final borderColor = isToday
        ? BirthdayReminderApp.accentPink
        : isUpcoming
            ? const Color(0xFFC4B5FD)
            : const Color(0xFFE2E8F0);
    final accentColor = isToday
        ? const Color(0xFF9D174D)
        : isUpcoming
            ? const Color(0xFF5B21B6)
            : const Color(0xFF475569);

    return Material(
      color: backgroundColor,
      elevation: 1.5,
      shadowColor: const Color(0x147C3AED),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openBirthdayForm(existing: item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isToday ? '${item.name} — Birthday Today' : item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E1B4B),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: accentColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            () {
                              final nextYear = item.nextOccurrenceYear();
                              final age = item.turningAge();
                              final yearPart = nextYear != null ? ' ($nextYear)' : '';
                              final agePart = age != null ? ' · Turns $age' : '';
                              return '${item.formatDisplayDate()} · ${_formatUpcoming(days)}$yearPart$agePart';
                            }(),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isUpcoming
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          item.synced
                              ? Icons.cloud_done_outlined
                              : Icons.location_on_outlined,
                          size: 13,
                          color: item.synced
                              ? const Color(0xFF15803D)
                              : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          item.synced ? 'Synced' : 'Local only',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: item.synced
                                ? const Color(0xFF15803D)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    if (item.note != null && item.note!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isToday
                              ? const Color(0xFFFDF2F8)
                              : const Color(0xFFF3EFFF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cake_outlined,
                              size: 14,
                              color: BirthdayReminderApp.primaryPurple,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                item.note!,
                                style: const TextStyle(
                                  fontSize: 13,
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
                tooltip: 'Edit',
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: Color(0xFF64748B),
                ),
                onPressed: () => _openBirthdayForm(existing: item),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: Color(0xFF64748B),
                ),
                onPressed: () => _confirmDelete(item),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    required this.selectedIndex,
    required this.hasUpcomingBadge,
    required this.onTap,
  });

  final int selectedIndex;
  final bool hasUpcomingBadge;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x100F172A),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: <Widget>[
                _NavItem(
                  label: 'Home',
                  icon: Icons.calendar_today_outlined,
                  activeIcon: Icons.calendar_today,
                  selected: selectedIndex == 0,
                  onTap: () => onTap(0),
                ),
                _NavItem(
                  label: 'Calendar',
                  icon: Icons.calendar_month_outlined,
                  activeIcon: Icons.calendar_month,
                  selected: selectedIndex == 1,
                  onTap: () => onTap(1),
                ),
                _NavItem(
                  label: 'Reminders',
                  icon: Icons.notifications_outlined,
                  activeIcon: Icons.notifications,
                  selected: selectedIndex == 2,
                  showBadge: hasUpcomingBadge,
                  onTap: () => onTap(2),
                ),
                _NavItem(
                  label: 'Settings',
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings,
                  selected: selectedIndex == 3,
                  onTap: () => onTap(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
    this.showBadge = false,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? BirthdayReminderApp.primaryPurple
        : const Color(0xFF64748B);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              height: 3,
              width: 48,
              decoration: BoxDecoration(
                color: selected
                    ? BirthdayReminderApp.primaryPurple
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Spacer(),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  size: 22,
                  color: color,
                ),
                if (showBadge)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: BirthdayReminderApp.primaryPurple,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
