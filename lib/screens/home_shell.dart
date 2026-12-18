import 'package:flutter/material.dart';

import '../models/history_entry.dart';
import '../services/history_store.dart';
import '../services/lab_blacklist.dart';
import '../theme/phantom_theme.dart';
import 'history_screen.dart';
import 'scan_screen.dart';
import 'blacklist_screen.dart';
import 'tools_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final LabBlacklist _blacklistService = LabBlacklist();
  final HistoryStore _historyStore = HistoryStore();

  List<String> _blacklistedBssids = [];
  List<HistoryEntry> _history = [];
  bool _loading = true;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _loadStoredData();
  }

  Future<void> _loadStoredData() async {
    List<String> blacklist = [];
    List<HistoryEntry> history = [];

    try {
      blacklist = await _blacklistService.load();
    } catch (_) {
      // Secure storage may be unavailable on a non-Android host.
    }

    try {
      history = await _historyStore.load();
    } catch (_) {
      // Secure storage may be unavailable on a non-Android host.
    }

    if (!mounted) return;
    setState(() {
      _blacklistedBssids = blacklist;
      _history = history;
      _loading = false;
    });
  }

  Future<String?> _addBlacklistedBssid(String bssid) async {
    final normalized = bssid.toUpperCase();
    if (_blacklistedBssids.contains(normalized)) {
      return 'That BSSID is already blacklisted.';
    }

    final previous = _blacklistedBssids;
    final updated = [..._blacklistedBssids, normalized];
    setState(() => _blacklistedBssids = updated);

    try {
      await _blacklistService.save(updated);
    } catch (_) {
      if (mounted) setState(() => _blacklistedBssids = previous);
      return 'Could not save blacklisted BSSID to secure storage.';
    }
    return null;
  }

  Future<void> _removeBlacklistedBssid(String bssid) async {
    final updated = _blacklistedBssids
        .where((item) => item != bssid.toUpperCase())
        .toList();
    setState(() => _blacklistedBssids = updated);
    await _blacklistService.save(updated);
  }

  Future<void> _recordHistory(HistoryEntry entry) async {
    final updated = <HistoryEntry>[
      entry,
      ..._history.where(
        (item) => item.bssid.toUpperCase() != entry.bssid.toUpperCase(),
      ),
    ];
    final trimmed = updated.take(50).toList();

    setState(() => _history = trimmed);
    await _historyStore.save(trimmed);
  }

  Future<void> _deleteHistory(HistoryEntry entry) async {
    final updated = _history
        .where((item) => item.connectedAt != entry.connectedAt)
        .toList();
    setState(() => _history = updated);
    await _historyStore.save(updated);
  }

  Future<void> _clearHistory() async {
    setState(() => _history = []);
    await _historyStore.save(const []);
  }

  void _openBlacklist() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlacklistScreen(
          entries: _blacklistedBssids,
          onAdd: _addBlacklistedBssid,
          onRemove: _removeBlacklistedBssid,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset(
              'assets/phantom.png',
              width: 38,
              height: 38,
              filterQuality: FilterQuality.medium,
            ),
            const SizedBox(width: 11),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PHANTOM',
                  style: TextStyle(
                    color: PhantomColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3.8,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'LAB · HG6145F1',
                  style: kMonoStyle.copyWith(
                    color: PhantomColors.muted,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          const Center(child: _LocalTag()),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Blacklist',
            onPressed: _openBlacklist,
            icon: Badge(
              isLabelVisible: _blacklistedBssids.isNotEmpty,
              backgroundColor: PhantomColors.neon,
              textColor: const Color(0xFF03110F),
              label: Text(
                '${_blacklistedBssids.length}',
                style: kMonoStyle.copyWith(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Icon(Icons.tune),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          color: PhantomColors.bg,
          gradient: RadialGradient(
            center: const Alignment(-0.76, -1.0),
            radius: 1.15,
            colors: [
              PhantomColors.neon.withValues(alpha: 0.07),
              Colors.transparent,
            ],
            stops: const [0.0, 0.62],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: PhantomColors.neon,
                      ),
                    )
                  : IndexedStack(
                      index: _tab,
                      children: [
                        ScanScreen(
                          onConnected: _recordHistory,
                          onManageBlacklist: _openBlacklist,
                        ),
                        const ToolsScreen(),
                        HistoryScreen(
                          entries: _history,
                          onDelete: _deleteHistory,
                          onClear: _clearHistory,
                        ),
                      ],
                    ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        PhantomColors.neon.withValues(alpha: 0.55),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        height: 66,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.radar),
            selectedIcon: Icon(Icons.radar, color: PhantomColors.neon),
            label: 'SCAN',
          ),
          NavigationDestination(
            icon: Icon(Icons.terminal),
            selectedIcon: Icon(Icons.terminal, color: PhantomColors.neon),
            label: 'TOOLS',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            selectedIcon: Icon(Icons.history, color: PhantomColors.neon),
            label: 'HISTORY',
          ),
        ],
      ),
    );
  }
}

class _LocalTag extends StatelessWidget {
  const _LocalTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        border: Border.all(color: PhantomColors.lineStrong),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: PhantomColors.neon,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: PhantomColors.neon.withValues(alpha: 0.9),
                  blurRadius: 7,
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            'LOCAL',
            style: kMonoStyle.copyWith(
              color: PhantomColors.inkDim,
              fontSize: 9,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
