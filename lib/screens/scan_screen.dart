import 'package:flutter/material.dart';

import '../models/history_entry.dart';
import '../models/wifi_network.dart';
import '../services/fiberhome_wifi.dart';
import '../services/wifi_service.dart';
import '../services/lab_blacklist.dart';
import '../theme/phantom_theme.dart';
import '../widgets/connect_sheet.dart';

enum _NetworkFilter { all, fiberhome, blacklisted }

class ScanScreen extends StatefulWidget {
  const ScanScreen({
    super.key,
    required this.onConnected,
    required this.onManageBlacklist,
  });

  final Future<void> Function(HistoryEntry entry) onConnected;
  final VoidCallback onManageBlacklist;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  final WifiService _wifi = WifiService();
  final LabBlacklist _blacklistService = LabBlacklist();

  List<WifiNetwork> _networks = [];
  bool _scanning = false;
  String? _error;
  String? _errorCode;
  bool? _locationEnabled;
  bool _awaitingSettings = false;
  DateTime? _lastScan;
  String? _connectedSsid;
  _NetworkFilter _filter = _NetworkFilter.all;
  Set<String> _blacklistedBssids = {};

  Future<void> _loadBlacklist() async {
    final list = await _blacklistService.load();
    if (mounted) setState(() => _blacklistedBssids = list.toSet());
  }

  bool _isBlacklisted(WifiNetwork network) =>
      _blacklistedBssids.contains(network.bssid.toUpperCase());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBlacklist();
    _refreshLocationStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _handleResume();
  }

  Future<void> _refreshLocationStatus() async {
    final enabled = await _wifi.isLocationEnabled();
    if (!mounted) return;
    setState(() {
      _locationEnabled = enabled;
      if (enabled && _errorCode == 'location_disabled') {
        _error = null;
        _errorCode = null;
      }
    });
  }

  Future<void> _handleResume() async {
    final enabled = await _wifi.isLocationEnabled();
    if (!mounted) return;

    final shouldRescan = enabled && _awaitingSettings;
    setState(() {
      _locationEnabled = enabled;
      if (enabled && _errorCode == 'location_disabled') {
        _error = null;
        _errorCode = null;
      }
    });

    if (shouldRescan) {
      _awaitingSettings = false;
      _scan();
    }
  }

  Future<void> _openLocationSettings() async {
    _awaitingSettings = true;
    await _wifi.openLocationSettings();
  }

  Future<void> _openAppSettings() async {
    _awaitingSettings = true;
    await _wifi.openAppSettings();
  }

  Future<void> _scan() async {
    if (_scanning) return;

    setState(() {
      _scanning = true;
      _error = null;
      _errorCode = null;
    });

    try {
      final networks = await _wifi.scan();
      if (!mounted) return;
      setState(() {
        _networks = _ordered(networks);
        _lastScan = DateTime.now();
        _scanning = false;
        _locationEnabled = true;
      });
    } on WifiException catch (error) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _error = error.message;
        _errorCode = error.code;
        if (error.code == 'location_disabled') {
          _locationEnabled = false;
        }
      });
    }
  }

  Future<void> _disconnect() async {
    await _wifi.disconnect();
    if (!mounted) return;
    setState(() => _connectedSsid = null);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Network disconnected.')));
  }

  Future<void> _handleNetworkTap(WifiNetwork network) async {
    // Blacklisted networks are unauthorized and never tested.
    if (_isBlacklisted(network)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${network.ssid} is on the blacklist.')),
      );
      return;
    }

    // Only fh_ default SSIDs are tested with derived default passwords.
    if (!network.isFiberHomeDefaultSsid) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${network.ssid} is read-only.')));
      return;
    }

    final password = FiberHomeWifi.derivePassword(network.ssid);
    if (password == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This SSID does not match the fh_ format.')),
      );
      return;
    }

    final connected = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PhantomColors.panel,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        side: BorderSide(color: PhantomColors.line),
      ),
      builder: (_) => ConnectSheet(
        network: network,
        password: password,
        wifi: _wifi,
        onConnected: widget.onConnected,
      ),
    );

    if (!mounted || connected != true) return;

    setState(() => _connectedSsid = network.ssid);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Connected to ${network.ssid}.')),
    );
  }

  List<WifiNetwork> _ordered(List<WifiNetwork> input) {
    final sorted = [...input];
    sorted.sort((a, b) {
      final aBlack = _isBlacklisted(a);
      final bBlack = _isBlacklisted(b);
      if (aBlack != bBlack) return bBlack ? -1 : 1;

      final aFiber = a.isFiberHomeDefaultSsid;
      final bFiber = b.isFiberHomeDefaultSsid;
      if (aFiber != bFiber) return aFiber ? -1 : 1;

      final signal = b.level.compareTo(a.level);
      if (signal != 0) return signal;
      return a.ssid.compareTo(b.ssid);
    });
    return sorted;
  }

  List<WifiNetwork> get _visibleNetworks {
    switch (_filter) {
      case _NetworkFilter.all:
        return _networks;
      case _NetworkFilter.fiberhome:
        return _networks
            .where((network) => network.isFiberHomeDefaultSsid)
            .toList();
      case _NetworkFilter.blacklisted:
        return _networks.where((network) => _isBlacklisted(network)).toList();
    }
  }

  String _formatTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleNetworks;
    final fhCount = _networks.where((n) => n.isFiberHomeDefaultSsid).length;
    final blacklistedCount =
        _networks.where((n) => _isBlacklisted(n)).length;
    final showLocationBanner =
        _locationEnabled == false && _errorCode != 'location_disabled';
    final errorActionLabel = _errorCode == 'location_disabled'
        ? 'OPEN LOCATION SETTINGS'
        : _errorCode == 'permission_denied'
            ? 'OPEN APP SETTINGS'
            : null;
    final errorAction = _errorCode == 'location_disabled'
        ? _openLocationSettings
        : _errorCode == 'permission_denied'
            ? _openAppSettings
            : null;

    return RefreshIndicator(
      onRefresh: _scan,
      color: PhantomColors.neon,
      backgroundColor: PhantomColors.panel,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (showLocationBanner) ...[
            _ErrorBox(
              message:
                  'Location services are turned off. Turn on location to scan Wi-Fi networks.',
              actionLabel: 'OPEN LOCATION SETTINGS',
              onAction: _openLocationSettings,
            ),
            const SizedBox(height: 12),
          ],
          FilledButton.icon(
            onPressed: _scanning ? null : _scan,
            icon: _scanning
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF03110F),
                    ),
                  )
                : const Icon(Icons.radar, size: 19),
            label: Text(_scanning ? 'SCANNING…' : 'SCAN NEARBY NETWORKS'),
          ),
          if (_connectedSsid != null) ...[
            const SizedBox(height: 12),
            _ConnectedBanner(
              ssid: _connectedSsid!,
              onDisconnect: _disconnect,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            _ErrorBox(
              message: _error!,
              actionLabel: errorActionLabel,
              onAction: errorAction,
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'NETWORKS',
                  style: kMonoStyle.copyWith(
                    color: PhantomColors.inkDim,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.7,
                  ),
                ),
              ),
              if (_lastScan != null)
                Text(
                  'SCANNED ${_formatTime(_lastScan!)}',
                  style: kMonoStyle.copyWith(
                    color: PhantomColors.muted,
                    fontSize: 9,
                    letterSpacing: 1.0,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_networks.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterButton(
                  label: 'ALL ${_networks.length}',
                  selected: _filter == _NetworkFilter.all,
                  onTap: () => setState(() => _filter = _NetworkFilter.all),
                ),
                _FilterButton(
                  label: 'fh_ $fhCount',
                  selected: _filter == _NetworkFilter.fiberhome,
                  onTap: () =>
                      setState(() => _filter = _NetworkFilter.fiberhome),
                ),
                _FilterButton(
                  label: 'BLACKLISTED $blacklistedCount',
                  selected: _filter == _NetworkFilter.blacklisted,
                  onTap: () =>
                      setState(() => _filter = _NetworkFilter.blacklisted),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (_scanning && _networks.isEmpty)
            const _ScanningState()
          else if (_networks.isEmpty)
            _EmptyState(onManageBlacklist: widget.onManageBlacklist)
          else if (visible.isEmpty)
            _NoMatches(filter: _filter)
          else
            ...visible.map(
              (network) => _NetworkCard(
                network: network,
                isBlacklisted: _isBlacklisted(network),
                onTap: () => _handleNetworkTap(network),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConnectedBanner extends StatelessWidget {
  const _ConnectedBanner({required this.ssid, required this.onDisconnect});

  final String ssid;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: PhantomColors.neon.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: PhantomColors.neon.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi, color: PhantomColors.neon, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Connected to $ssid',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: kMonoStyle.copyWith(
                color: PhantomColors.ink,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onDisconnect,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 34),
            ),
            child: const Text('DISCONNECT'),
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      decoration: BoxDecoration(
        color: PhantomColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: PhantomColors.danger.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: PhantomColors.danger,
                size: 18,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  message,
                  style: kMonoStyle.copyWith(
                    color: PhantomColors.danger,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
          if (actionLabel != null && onAction != null)
            Padding(
              padding: const EdgeInsets.only(left: 27, top: 2),
              child: TextButton.icon(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.settings, size: 15),
                label: Text(actionLabel!),
              ),
            )
          else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? PhantomColors.neon.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: selected
                ? PhantomColors.neon.withValues(alpha: 0.55)
                : PhantomColors.lineStrong,
          ),
        ),
        child: Text(
          label,
          style: kMonoStyle.copyWith(
            color: selected ? PhantomColors.neon : PhantomColors.muted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
          ),
        ),
      ),
    );
  }
}

class _NetworkCard extends StatelessWidget {
  const _NetworkCard({
    required this.network,
    required this.isBlacklisted,
    required this.onTap,
  });

  final WifiNetwork network;
  final bool isBlacklisted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFh = network.isFiberHomeDefaultSsid;

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: PhantomColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isFh
              ? PhantomColors.neon.withValues(alpha: 0.5)
              : PhantomColors.line,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isBlacklisted
                      ? PhantomColors.danger.withValues(alpha: 0.1)
                      : isFh
                          ? PhantomColors.neon.withValues(alpha: 0.1)
                          : PhantomColors.sunken,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: isBlacklisted
                        ? PhantomColors.danger.withValues(alpha: 0.35)
                        : isFh
                            ? PhantomColors.neon.withValues(alpha: 0.35)
                            : PhantomColors.line,
                  ),
                ),
                child: Icon(
                  Icons.wifi,
                  size: 19,
                  color: isBlacklisted
                      ? PhantomColors.danger
                      : isFh
                          ? PhantomColors.neon
                          : PhantomColors.muted,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            network.ssid,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: PhantomColors.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isBlacklisted) ...[
                          const SizedBox(width: 8),
                          const _Tag(
                            label: 'BLACKLISTED',
                            color: PhantomColors.danger,
                          ),
                        ] else if (isFh) ...[
                          const SizedBox(width: 8),
                          const _Tag(
                            label: 'TESTABLE',
                            color: PhantomColors.neon,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      network.bssid,
                      style: kMonoStyle.copyWith(
                        color: PhantomColors.muted,
                        fontSize: 10,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          network.isOpen
                              ? Icons.lock_open
                              : Icons.lock_outline,
                        color: network.isOpen
                            ? PhantomColors.warning
                            : PhantomColors.muted,
                        size: 12,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '${network.level} dBm · ${network.securityLabel} · ${network.band}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: kMonoStyle.copyWith(
                            color: PhantomColors.muted,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
              if (isBlacklisted)
                const Icon(Icons.block, color: PhantomColors.danger, size: 20)
              else if (isFh)
                Icon(Icons.arrow_forward, color: PhantomColors.neon, size: 20)
              else
                Text(
                  'READ-ONLY',
                  textAlign: TextAlign.right,
                  style: kMonoStyle.copyWith(
                    color: PhantomColors.muted,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: kMonoStyle.copyWith(
          color: color,
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _ScanningState extends StatelessWidget {
  const _ScanningState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: Column(
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: PhantomColors.neon,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Scanning nearby Wi-Fi networks…',
            style: kMonoStyle.copyWith(
              color: PhantomColors.muted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onManageBlacklist});

  final VoidCallback onManageBlacklist;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 26),
      decoration: BoxDecoration(
        color: PhantomColors.sunken,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PhantomColors.line),
      ),
      child: Column(
        children: [
          const Icon(Icons.radar, color: PhantomColors.muted, size: 38),
          const SizedBox(height: 14),
          const Text(
            'No networks scanned yet',
            style: TextStyle(
              color: PhantomColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap the scan button to list nearby networks. fh_ default SSIDs are tested with derived default passwords unless blacklisted.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: PhantomColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          TextButton.icon(
            onPressed: onManageBlacklist,
            icon: const Icon(Icons.tune, size: 16),
            label: const Text('MANAGE BLACKLIST'),
          ),
        ],
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches({required this.filter});

  final _NetworkFilter filter;

  @override
  Widget build(BuildContext context) {
    final label = switch (filter) {
      _NetworkFilter.all => 'networks',
      _NetworkFilter.fiberhome => 'fh_ SSIDs',
      _NetworkFilter.blacklisted => 'blacklisted networks',
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: PhantomColors.sunken,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PhantomColors.line),
      ),
      child: Text(
        'No $label found in the last scan.',
        style: kMonoStyle.copyWith(
          color: PhantomColors.muted,
          fontSize: 11,
          height: 1.5,
        ),
      ),
    );
  }
}
