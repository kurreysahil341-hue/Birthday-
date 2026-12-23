import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../main.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({
    super.key,
    required this.config,
    required this.totalCount,
    required this.unsyncedCount,
    required this.upcomingCount,
    required this.upcomingWindowDays,
    required this.reminderTime,
    required this.noteEncryptionEnabled,
    required this.showChecklist,
    required this.isSyncing,
    required this.onSyncNow,
    required this.onOpenBackup,
    required this.onPickReminderTime,
    required this.onUpcomingWindowChanged,
    required this.onToggleChecklist,
  });

  final AppConfig config;
  final int totalCount;
  final int unsyncedCount;
  final int upcomingCount;
  final int upcomingWindowDays;
  final TimeOfDay reminderTime;
  final bool noteEncryptionEnabled;
  final bool showChecklist;
  final bool isSyncing;
  final VoidCallback onSyncNow;
  final VoidCallback onOpenBackup;
  final VoidCallback onPickReminderTime;
  final ValueChanged<int> onUpcomingWindowChanged;
  final ValueChanged<bool> onToggleChecklist;

  static const List<int> _windowOptions = <int>[7, 14, 30];

  @override
  Widget build(BuildContext context) {
    final formattedTime = reminderTime.format(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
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
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: <Color>[
                      BirthdayReminderApp.primaryPurple,
                      BirthdayReminderApp.accentPink,
                    ],
                  ),
                ),
                child: const Icon(Icons.cake_outlined, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ऐप निर्माता साहिल कुर्रे',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E1B4B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$totalCount saved · $upcomingCount upcoming · $unsyncedCount local only',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SettingsSectionCard(
          title: 'Sync & Backup',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                config.isBackendConfigured
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                color: BirthdayReminderApp.primaryPurple,
              ),
              title: const Text(
                'Backend Status',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                config.readinessLabel,
                style: const TextStyle(fontSize: 12),
              ),
              trailing: OutlinedButton(
                onPressed: isSyncing ? null : onSyncNow,
                child: Text(isSyncing ? 'Syncing...' : 'Sync Now'),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.import_export,
                color: BirthdayReminderApp.primaryPurple,
              ),
              title: const Text(
                'Offline Backup & Restore',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Export or restore JSON backup offline',
                style: TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: onOpenBackup,
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsSectionCard(
          title: 'Reminder Preferences',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.access_time_outlined,
                color: BirthdayReminderApp.primaryPurple,
              ),
              title: const Text(
                'Reminder Time',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '$formattedTime · saved locally',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: onPickReminderTime,
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Upcoming Highlight Window',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: _windowOptions.map((days) {
                      final selected = days == upcomingWindowDays;
                      return ChoiceChip(
                        label: Text('$days days'),
                        selected: selected,
                        selectedColor: const Color(0xFFEDE9FE),
                        onSelected: (_) => onUpcomingWindowChanged(days),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsSectionCard(
          title: 'Security & Diagnostics',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.lock_outline,
                color: BirthdayReminderApp.primaryPurple,
              ),
              title: const Text(
                'Local Note Encryption',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                noteEncryptionEnabled
                    ? 'AES-256-GCM enabled via LOCAL_ENCRYPTION_KEY'
                    : 'Off (optional LOCAL_ENCRYPTION_KEY not set)',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Show Sync Verification Checklist',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Displays offline/dedup/retry check banner on Home',
                style: TextStyle(fontSize: 12),
              ),
              value: showChecklist,
              onChanged: onToggleChecklist,
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF5B21B6),
            ),
          ),
          const SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }
}
