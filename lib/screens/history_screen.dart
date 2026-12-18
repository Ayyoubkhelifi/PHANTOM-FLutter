import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/history_entry.dart';
import '../theme/phantom_theme.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.entries,
    required this.onDelete,
    required this.onClear,
  });

  final List<HistoryEntry> entries;
  final Future<void> Function(HistoryEntry entry) onDelete;
  final Future<void> Function() onClear;

  Future<void> _copyPassword(BuildContext context, HistoryEntry entry) async {
    await Clipboard.setData(ClipboardData(text: entry.password));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Password for ${entry.ssid} copied.')),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
          'This removes every saved lab connection and password from secure storage on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('CLEAR ALL'),
          ),
        ],
      ),
    );

    if (confirmed == true) await onClear();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CONNECTION HISTORY',
                    style: kMonoStyle.copyWith(
                      color: PhantomColors.inkDim,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Successful connections, stored in Android secure storage.',
                    style: TextStyle(
                      color: PhantomColors.muted,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (entries.isNotEmpty)
              TextButton(
                onPressed: () => _confirmClear(context),
                child: const Text('CLEAR ALL'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (entries.isEmpty)
          const _HistoryEmpty()
        else
          ...entries.map(
            (entry) => _HistoryCard(
              entry: entry,
              onCopy: () => _copyPassword(context, entry),
              onDelete: () => onDelete(entry),
            ),
          ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entry,
    required this.onCopy,
    required this.onDelete,
  });

  final HistoryEntry entry;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(13, 11, 8, 12),
      decoration: BoxDecoration(
        color: PhantomColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PhantomColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.wifi, color: PhantomColors.neon, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.ssid,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PhantomColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.bssid,
                      style: kMonoStyle.copyWith(
                        color: PhantomColors.muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Delete entry',
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline,
                  color: PhantomColors.muted,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(11, 9, 4, 9),
            decoration: BoxDecoration(
              color: PhantomColors.sunken,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: PhantomColors.line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PASSWORD',
                        style: kMonoStyle.copyWith(
                          color: PhantomColors.muted,
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SelectableText(
                        entry.password,
                        style: kMonoStyle.copyWith(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Copy password',
                  onPressed: onCopy,
                  icon: const Icon(
                    Icons.copy,
                    color: PhantomColors.neon,
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'CONNECTED ${entry.connectedAt.year}-${entry.connectedAt.month.toString().padLeft(2, '0')}-${entry.connectedAt.day.toString().padLeft(2, '0')} ${entry.connectedAt.hour.toString().padLeft(2, '0')}:${entry.connectedAt.minute.toString().padLeft(2, '0')}',
            style: kMonoStyle.copyWith(
              color: PhantomColors.muted,
              fontSize: 8.5,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryEmpty extends StatelessWidget {
  const _HistoryEmpty();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 30),
      decoration: BoxDecoration(
        color: PhantomColors.sunken,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PhantomColors.line),
      ),
      child: Column(
        children: [
          const Icon(Icons.history, color: PhantomColors.muted, size: 38),
          const SizedBox(height: 14),
          const Text(
            'No lab connections yet',
            style: TextStyle(
              color: PhantomColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Successfully connected routers will appear here with their SSID and derived password.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: PhantomColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
