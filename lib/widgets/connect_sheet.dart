import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/history_entry.dart';
import '../models/wifi_network.dart';
import '../services/wifi_service.dart';
import '../theme/phantom_theme.dart';

class ConnectSheet extends StatefulWidget {
  const ConnectSheet({
    super.key,
    required this.network,
    required this.password,
    required this.wifi,
    required this.onConnected,
  });

  final WifiNetwork network;
  final String password;
  final WifiService wifi;
  final Future<void> Function(HistoryEntry entry) onConnected;

  @override
  State<ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends State<ConnectSheet> {
  bool _confirmed = false;
  bool _busy = false;
  String? _error;

  Future<void> _copyPassword() async {
    await Clipboard.setData(ClipboardData(text: widget.password));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Derived lab password copied.')),
    );
  }

  Future<void> _connect() async {
    if (!_confirmed || _busy) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final result = await widget.wifi.connect(
        ssid: widget.network.ssid,
        bssid: widget.network.bssid,
        password: widget.password,
      );

      if (!mounted) return;

      if (!result.connected) {
        setState(() {
          _busy = false;
          _error = result.message ?? 'The lab router did not accept the connection.';
        });
        return;
      }

      await widget.onConnected(
        HistoryEntry(
          ssid: widget.network.ssid,
          bssid: widget.network.bssid,
          password: widget.password,
          connectedAt: DateTime.now(),
        ),
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on WifiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not complete the lab connection.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final network = widget.network;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PhantomColors.lineStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    color: PhantomColors.neon,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'DEFAULT PASSWORD',
                      style: kMonoStyle.copyWith(
                        color: PhantomColors.neon,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                network.ssid,
                style: const TextStyle(
                  color: PhantomColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${network.bssid} · ${network.securityLabel} · ${network.band}',
                style: kMonoStyle.copyWith(
                  color: PhantomColors.muted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(
                  color: PhantomColors.sunken,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: PhantomColors.line),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DERIVED PASSWORD',
                            style: kMonoStyle.copyWith(
                              color: PhantomColors.muted,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            widget.password,
                            style: kMonoStyle.copyWith(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy password',
                      onPressed: _busy ? null : _copyPassword,
                      icon: const Icon(Icons.copy, color: PhantomColors.neon),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'This password is derived from the SSID. Android will show a system prompt before joining the network.',
                style: TextStyle(
                  color: PhantomColors.muted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                value: _confirmed,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _confirmed = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: PhantomColors.neon,
                checkColor: const Color(0xFF03110F),
                title: Text(
                  'I confirm I am authorized to test this network.',
                  style: TextStyle(
                    color: PhantomColors.inkDim,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: PhantomColors.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: PhantomColors.danger.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: kMonoStyle.copyWith(
                      color: PhantomColors.danger,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _confirmed && !_busy ? _connect : null,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF03110F),
                        ),
                      )
                    : const Icon(Icons.wifi, size: 18),
                label: Text(_busy ? 'CONNECTING…' : 'CONNECT TO LAB ROUTER'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
