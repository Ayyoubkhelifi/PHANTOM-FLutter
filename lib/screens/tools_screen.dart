import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/fiberhome_credentials.dart';
import '../theme/phantom_theme.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  static const List<_Firmware> _firmwares = [
    _Firmware(id: 'rp4421', label: 'RP4421'),
    _Firmware(id: 'rp4422', label: 'RP4422'),
    _Firmware(id: 'rp4423', label: 'RP4423'),
  ];

  String _firmware = 'rp4422';
  final TextEditingController _macController = TextEditingController();
  final TextEditingController _ssidController = TextEditingController();
  final FocusNode _ssidFocus = FocusNode();
  bool _ssidTouched = false;
  String? _copiedKey;
  Timer? _copyTimer;

  bool get _isMacFirmware => _firmware == 'rp4423';

  @override
  void initState() {
    super.initState();
    _ssidFocus.addListener(_onSsidFocusChange);
  }

  @override
  void dispose() {
    _copyTimer?.cancel();
    _ssidFocus.removeListener(_onSsidFocusChange);
    _ssidFocus.dispose();
    _macController.dispose();
    _ssidController.dispose();
    super.dispose();
  }

  void _onSsidFocusChange() {
    if (!_ssidFocus.hasFocus && _ssidController.text.trim().isNotEmpty) {
      setState(() => _ssidTouched = true);
    }
  }

  Future<void> _copy(String key, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;

    setState(() => _copiedKey = key);
    _copyTimer?.cancel();
    _copyTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copiedKey = null);
    });
  }

  void _onMacChanged(String value) {
    final formatted = FiberHomeCredentials.formatMacInput(value);
    if (formatted != value) {
      _macController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final macInput = _macController.text;
    final ssidInput = _ssidController.text;
    final macResult = FiberHomeCredentials.generateRp4423AdminPassword(macInput);
    final ssidResult = FiberHomeCredentials.generateWifiPasswordFromSsid(
      ssidInput,
    );
    final ssidHasInput = ssidInput.trim().isNotEmpty;
    final ssidInvalid = ssidHasInput && !ssidResult.ok;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _Panel(
          title: 'ADMIN PASSWORD',
          tag: _isMacFirmware ? 'MAC-DERIVED' : 'DEFAULT',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FirmwareSelector(
                firmwares: _firmwares,
                selected: _firmware,
                onSelect: (id) => setState(() => _firmware = id),
              ),
              const SizedBox(height: 15),
              if (_isMacFirmware) ...[
                const _FieldLabel('MAC ADDRESS'),
                const SizedBox(height: 6),
                _InputField(
                  controller: _macController,
                  hint: 'BC:46:32:4A:94:30',
                  textCapitalization: TextCapitalization.characters,
                  onChanged: _onMacChanged,
                ),
                const SizedBox(height: 9),
                if (macResult != null) ...[
                  _ResultBox(
                    rows: [
                      _ResultRow(
                        label: 'Admin username',
                        value: macResult.username,
                        copied: _copiedKey == 'admin-user',
                        onCopy: () => _copy('admin-user', macResult.username),
                      ),
                      _ResultRow(
                        label: 'Superadmin username',
                        value: FiberHomeCredentials.rp4423SuperadminUsername,
                        copied: _copiedKey == 'superadmin-user',
                        onCopy: () => _copy(
                          'superadmin-user',
                          FiberHomeCredentials.rp4423SuperadminUsername,
                        ),
                      ),
                      _ResultRow(
                        label: 'Password',
                        value: macResult.password,
                        isKey: true,
                        isLast: true,
                        copied: _copiedKey == 'admin-pass',
                        onCopy: () => _copy('admin-pass', macResult.password),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const _Note('Same password for both logins.'),
                ] else if (macInput.isEmpty)
                  const _EmptyBox(text: 'Enter a MAC address to generate.'),
              ] else ...[
                _ResultBox(
                  rows: [
                    _ResultRow(
                      label: 'Username',
                      value: FiberHomeCredentials.defaultAdminUsername,
                      copied: _copiedKey == 'admin-user',
                      onCopy: () => _copy(
                        'admin-user',
                        FiberHomeCredentials.defaultAdminUsername,
                      ),
                    ),
                    _ResultRow(
                      label: 'Password',
                      value: FiberHomeCredentials.defaultAdminPassword,
                      isKey: true,
                      isLast: true,
                      copied: _copiedKey == 'admin-pass',
                      onCopy: () => _copy(
                        'admin-pass',
                        FiberHomeCredentials.defaultAdminPassword,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const _Note('Factory default. May be changed by the ISP.'),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Panel(
          title: 'WI-FI PASSWORD',
          tag: 'SSID-DERIVED',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FieldLabel('DEFAULT SSID'),
              const SizedBox(height: 6),
              _InputField(
                controller: _ssidController,
                hint: 'fh_a1f9d1',
                focusNode: _ssidFocus,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              if (_ssidTouched && ssidInvalid)
                _ErrorText(ssidResult.error)
              else
                const _HintText('fh_XXXXXX or fh_XXXXXX_5G'),
              if (ssidResult.ok) ...[
                const SizedBox(height: 15),
                _ResultBox(
                  rows: [
                    _ResultRow(
                      label: 'WPA key',
                      value: ssidResult.password!,
                      isKey: true,
                      isLast: true,
                      copied: _copiedKey == 'wifi-key',
                      onCopy: () => _copy('wifi-key', ssidResult.password!),
                    ),
                  ],
                ),
              ] else if (!ssidHasInput) ...[
                const SizedBox(height: 15),
                const _EmptyBox(
                  text: 'Enter the default SSID to derive its key.',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Use only on devices you own or are authorized to manage.',
          style: kMonoStyle.copyWith(
            color: PhantomColors.muted,
            fontSize: 9.5,
            height: 1.6,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}

class _Firmware {
  const _Firmware({required this.id, required this.label});

  final String id;
  final String label;
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.tag, required this.child});

  final String title;
  final String tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: PhantomColors.panel,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: PhantomColors.line),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.only(bottom: 13),
                  margin: const EdgeInsets.only(bottom: 15),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: PhantomColors.line),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: kMonoStyle.copyWith(
                            color: PhantomColors.ink,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.8,
                          ),
                        ),
                      ),
                      _Tag(label: tag),
                    ],
                  ),
                ),
                child,
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 18,
            right: 18,
            child: IgnorePointer(
              child: Container(
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      PhantomColors.neon.withValues(alpha: 0.32),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: PhantomColors.neon.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: PhantomColors.neon.withValues(alpha: 0.42)),
      ),
      child: Text(
        label,
        style: kMonoStyle.copyWith(
          color: PhantomColors.neon,
          fontSize: 8,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _FirmwareSelector extends StatelessWidget {
  const _FirmwareSelector({
    required this.firmwares,
    required this.selected,
    required this.onSelect,
  });

  final List<_Firmware> firmwares;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < firmwares.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _FirmwareButton(
              label: firmwares[i].label,
              active: selected == firmwares[i].id,
              onTap: () => onSelect(firmwares[i].id),
            ),
          ),
        ],
      ],
    );
  }
}

class _FirmwareButton extends StatelessWidget {
  const _FirmwareButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: active
              ? PhantomColors.neon.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: active
                ? PhantomColors.neon.withValues(alpha: 0.55)
                : PhantomColors.lineStrong,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: kMonoStyle.copyWith(
            color: active ? PhantomColors.neon : PhantomColors.muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: kMonoStyle.copyWith(
        color: PhantomColors.muted,
        fontSize: 8.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.focusNode,
    this.textCapitalization = TextCapitalization.none,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: PhantomColors.sunken,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: PhantomColors.lineStrong),
      ),
      child: Row(
        children: [
          Text(
            '>',
            style: kMonoStyle.copyWith(
              color: PhantomColors.neon.withValues(alpha: 0.8),
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: textCapitalization,
              style: kMonoStyle.copyWith(
                color: PhantomColors.ink,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                hintText: hint,
                hintStyle: kMonoStyle.copyWith(
                  color: PhantomColors.muted,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultBox extends StatelessWidget {
  const _ResultBox({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: PhantomColors.sunken,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: PhantomColors.line),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 2,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: PhantomColors.neon.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(2),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 14, right: 13),
                child: Column(children: rows),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.value,
    required this.copied,
    required this.onCopy,
    this.isKey = false,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool copied;
  final VoidCallback onCopy;
  final bool isKey;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: PhantomColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: kMonoStyle.copyWith(
                    color: PhantomColors.muted,
                    fontSize: 8,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: kMonoStyle.copyWith(
                    color: isKey ? Colors.white : PhantomColors.ink,
                    fontSize: isKey ? 18 : 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: isKey ? 0.4 : 0.1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _CopyButton(copied: copied, onTap: onCopy),
        ],
      ),
    );
  }
}

class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.copied, required this.onTap});

  final bool copied;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(3),
      child: Container(
        constraints: const BoxConstraints(minWidth: 66),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: copied ? PhantomColors.neon : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: copied ? PhantomColors.neon : PhantomColors.lineStrong,
          ),
        ),
        child: Text(
          copied ? 'COPIED' : 'COPY',
          textAlign: TextAlign.center,
          style: kMonoStyle.copyWith(
            color: copied ? const Color(0xFF03110F) : PhantomColors.inkDim,
            fontSize: 8,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: kMonoStyle.copyWith(
        color: PhantomColors.muted,
        fontSize: 9.5,
        height: 1.5,
      ),
    );
  }
}

class _HintText extends StatelessWidget {
  const _HintText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: kMonoStyle.copyWith(
        color: PhantomColors.muted,
        fontSize: 9.5,
        height: 1.5,
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: kMonoStyle.copyWith(
        color: PhantomColors.danger,
        fontSize: 9.5,
        height: 1.5,
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  const _EmptyBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(color: PhantomColors.lineStrong),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Text(
          text,
          style: kMonoStyle.copyWith(
            color: PhantomColors.muted,
            fontSize: 10,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(5),
        ),
      );

    const dashWidth = 4.0;
    const dashSpace = 3.0;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashWidth, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
