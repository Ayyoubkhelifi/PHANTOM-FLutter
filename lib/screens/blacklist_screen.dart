import 'package:flutter/material.dart';

import '../theme/phantom_theme.dart';

class BlacklistScreen extends StatelessWidget {
  const BlacklistScreen({
    super.key,
    required this.entries,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> entries;
  final Future<String?> Function(String bssid) onAdd;
  final Future<void> Function(String bssid) onRemove;

  static final RegExp _bssidPattern = RegExp(
    r'^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$',
  );

  Future<void> _showAddDialog(BuildContext context) async {
    final bssidController = TextEditingController();
    String? error;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> submit() async {
            final bssid = bssidController.text.trim().toUpperCase();

            if (!_bssidPattern.hasMatch(bssid)) {
              setDialogState(
                () => error =
                    'Use a colon-separated BSSID like AA:BB:CC:DD:EE:FF.',
              );
              return;
            }

            setDialogState(() {
              saving = true;
              error = null;
            });

            final result = await onAdd(bssid);

            if (!dialogContext.mounted) return;
            if (result != null) {
              setDialogState(() {
                saving = false;
                error = result;
              });
              return;
            }
            Navigator.of(dialogContext).pop();
          }

          return AlertDialog(
            title: const Text(
              'Add blacklisted network',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Enter the BSSID of a network you are not authorized to test. Blacklisted networks are skipped during scanning and are never tested.',
                    style: TextStyle(
                      color: PhantomColors.muted,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: bssidController,
                    enabled: !saving,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'BSSID (MAC)',
                      hintText: 'AA:BB:CC:DD:EE:FF',
                    ),
                    style: kMonoStyle.copyWith(fontSize: 13),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: kMonoStyle.copyWith(
                        color: PhantomColors.danger,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving
                    ? null
                    : () => Navigator.of(dialogContext).pop(),
                child: const Text('CANCEL'),
              ),
              FilledButton(
                onPressed: saving ? null : submit,
                child: saving
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF03110F),
                        ),
                      )
                    : const Text('ADD TO BLACKLIST'),
              ),
            ],
          );
        },
      ),
    );

    bssidController.dispose();
  }

  Future<void> _confirmRemove(BuildContext context, String bssid) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove from blacklist?'),
        content: Text(
          '$bssid\n\nIt will become testable again during scans.',
          style: kMonoStyle.copyWith(fontSize: 12, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('REMOVE'),
          ),
        ],
      ),
    );

    if (confirmed == true) await onRemove(bssid);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'BLACKLIST',
          style: kMonoStyle.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddDialog(context),
        backgroundColor: PhantomColors.danger,
        foregroundColor: const Color(0xFF03110F),
        icon: const Icon(Icons.add),
        label: Text(
          'ADD BSSID',
          style: kMonoStyle.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PhantomColors.warning.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: PhantomColors.warning.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.block_outlined,
                  color: PhantomColors.warning,
                  size: 20,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'UNAUTHORIZED NETWORKS',
                        style: kMonoStyle.copyWith(
                          color: PhantomColors.warning,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'PHANTOM LAB tests any fh_ default SSID found during scans. Blacklisted BSSIDs are skipped and never tested.',
                        style: const TextStyle(
                          color: PhantomColors.inkDim,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'BLACKLISTED BSSIDS · ${entries.length}',
            style: kMonoStyle.copyWith(
              color: PhantomColors.inkDim,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 28, 18, 24),
              decoration: BoxDecoration(
                color: PhantomColors.sunken,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: PhantomColors.line),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.block_outlined,
                    color: PhantomColors.muted,
                    size: 34,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No blacklisted networks configured',
                    style: TextStyle(
                      color: PhantomColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Add the BSSID of any network you are not authorized to test. Everything else remains testable.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: PhantomColors.muted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            )
          else
            ...entries.map(
              (bssid) => Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.fromLTRB(13, 10, 6, 10),
                decoration: BoxDecoration(
                  color: PhantomColors.panel,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: PhantomColors.line),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.block_outlined,
                      color: PhantomColors.danger,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        bssid,
                        style: kMonoStyle.copyWith(
                          color: PhantomColors.ink,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove from blacklist',
                      onPressed: () => _confirmRemove(context, bssid),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: PhantomColors.muted,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
