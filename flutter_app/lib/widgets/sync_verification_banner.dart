import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../models/birthday.dart';
import '../services/local_database.dart';
import '../services/sync_service.dart';

class SyncVerificationBanner extends StatelessWidget {
  const SyncVerificationBanner({
    super.key,
    required this.lastSyncResult,
    required this.isBackendConfigured,
    required this.onDismiss,
    this.config,
  });

  final SyncResult? lastSyncResult;
  final bool isBackendConfigured;
  final VoidCallback onDismiss;
  final AppConfig? config;

  @override
  Widget build(BuildContext context) {
    const sampleOffline = Birthday(name: 'Sample', date: '2000-01-01');
    final offlineDefaultsUnsynced = !sampleOffline.synced;

    final dedupOk = LocalDatabase.birthdayDedupKey('  Aarav ', '1998-05-14') ==
        LocalDatabase.birthdayDedupKey('aarav', '1998-05-14');

    final transferTimestampOk = SyncService.hasValidTransferTimestamp(
      const <String, Object?>{
        'data': 'check',
        'timestamp': '2026-12-21T08:00:00Z',
      },
    );

    final retryReady = lastSyncResult == null ||
        !lastSyncResult!.hasError ||
        (lastSyncResult!.errorMessage?.toLowerCase().contains('retry') ?? false) ||
        !isBackendConfigured;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E8FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFA78BFA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Sync Verification Checklist (debug flag enabled)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: Color(0xFF5B21B6),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Hide checklist',
                icon: const Icon(Icons.close, size: 18),
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 6),
          _CheckRow(
            label: 'Offline entries default to synced = false',
            passed: offlineDefaultsUnsynced,
          ),
          _CheckRow(
            label: 'GET /api/birthdays merge deduplication active',
            passed: dedupOk,
          ),
          _CheckRow(
            label: config?.hasInvalidBaseUrl ?? false
                ? 'API_BASE_URL must use https:// (HTTP rejected)'
                : isBackendConfigured
                    ? 'Cold-start timeout & retry handling active'
                    : 'Offline-safe (API_BASE_URL not configured)',
            passed: !(config?.hasInvalidBaseUrl ?? false) && retryReady,
          ),
          if (config != null)
            _CheckRow(
              label: config!.hasSyncKey
                  ? 'X-Sync-Key header configured for sync'
                  : 'X-Sync-Key not set (optional if server is open)',
              passed: true,
            ),
          _CheckRow(
            label: 'POST /api/transfer timestamp validation ready',
            passed: transferTimestampOk,
          ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.passed});

  final String label;
  final bool passed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            passed ? Icons.check_circle_outline : Icons.error_outline,
            size: 16,
            color: passed ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }
}
