import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// FiberHome HG6145F1 credential generators.
///
/// Pure, synchronous, dependency-free ports of the web app generators so the
/// Flutter app exposes the same features: RP4421/RP4422 factory defaults,
/// RP4423 MAC-derived admin password (CVE-2026-37752), and the SSID-derived
/// Wi-Fi PSK (CVE-2025-63353).
abstract final class FiberHomeCredentials {
  static const String defaultAdminUsername = 'admin';
  static const String defaultAdminPassword = '%0|F?H@f!berhO3e';
  static const String rp4423SuperadminUsername = 'superadmin';

  static const String _upper = 'ACDFGHJMNPRSTUWXY';
  static const String _lower = 'abcdfghjkmpstuwxy';
  static const String _digit = '2345679';
  static const String _symbol = '!@\$&%';

  static const List<int> _md5Shifts = [
    7, 12, 17, 22, 5, 9, 14, 20, 4, 11, 16, 23, 6, 10, 15, 21,
  ];

  static final List<int> _md5K = List<int>.generate(64, (i) {
    return (math.sin(i + 1).abs() * 0x100000000).floor() & 0xFFFFFFFF;
  });

  static final RegExp _macChars = RegExp(r'^[0-9a-fA-F:.\-\s]+$');
  static final RegExp _macHex = RegExp(r'^[0-9A-F]{12}$');
  static final RegExp _ssidPattern = RegExp(
    r'^fh_([0-9a-fA-F]{6})(?:_(?:5G|5g))?$',
  );

  /// Normalize a MAC address to uppercase colon-separated form.
  static String? normalizeMac(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty || !_macChars.hasMatch(trimmed)) return null;

    final hex = trimmed.replaceAll(RegExp(r'[:.\-\s]'), '').toUpperCase();
    if (!_macHex.hasMatch(hex)) return null;

    final parts = <String>[];
    for (var i = 0; i < 12; i += 2) {
      parts.add(hex.substring(i, i + 2));
    }
    return parts.join(':');
  }

  /// Format partial MAC input progressively as the user types.
  static String formatMacInput(String input) {
    final hex = input
        .replaceAll(RegExp(r'[^0-9a-fA-F]'), '')
        .toUpperCase();
    final sliced = hex.length > 12 ? hex.substring(0, 12) : hex;

    final parts = <String>[];
    for (var i = 0; i < sliced.length; i += 2) {
      final end = i + 2 <= sliced.length ? i + 2 : sliced.length;
      parts.add(sliced.substring(i, end));
    }
    return parts.join(':');
  }

  /// Derive the RP4423 admin password from the router MAC.
  static Rp4423AdminResult? generateRp4423AdminPassword(String macInput) {
    final mac = normalizeMac(macInput);
    if (mac == null) return null;

    final digest = _md5Hex('${mac}AEJLY');
    final vals = List<int>.generate(
      20,
      (i) => int.parse(digest[i], radix: 16),
    );

    final password = List<String>.filled(16, '');
    for (var i = 0; i < 16; i++) {
      final v = vals[i];
      switch (v % 4) {
        case 0:
          password[i] = _upper[(v * 2) % 17];
        case 1:
          password[i] = _lower[(v * 2 + 1) % 17];
        case 2:
          password[i] = _digit[6 - (v % 7)];
        default:
          password[i] = _symbol[4 - (v % 5)];
      }
    }

    final positions = <int>[];
    for (var k = 0; k < 4; k++) {
      var position = (vals[16 + k] + 1) % 16;
      while (positions.contains(position)) {
        position = (position + 1) % 16;
      }
      positions.add(position);
    }

    password[positions[0]] = _upper[(vals[16] * 2) % 17];
    password[positions[1]] = _lower[(vals[17] * 2 + 1) % 17];
    password[positions[2]] = _digit[6 - (vals[18] % 7)];
    password[positions[3]] = _symbol[4 - (vals[19] % 5)];

    return Rp4423AdminResult(
      username: defaultAdminUsername,
      password: password.join(),
      normalizedMac: mac,
      digest: digest,
    );
  }

  /// Derive the factory-default Wi-Fi PSK from a FiberHome SSID.
  static WifiPasswordResult generateWifiPasswordFromSsid(String ssidInput) {
    if (ssidInput.trim().isEmpty) {
      return const WifiPasswordResult(ok: false);
    }

    final ssid = ssidInput.trim();
    final match = _ssidPattern.firstMatch(ssid);
    if (match == null) {
      return const WifiPasswordResult(
        ok: false,
        error:
            'Use the format fh_XXXXXX or fh_XXXXXX_5G (lowercase fh_, six hex digits).',
      );
    }

    final hexA = match.group(1)!.toLowerCase();
    final valueA = int.parse(hexA, radix: 16);
    final valueB = 0xFFFFFF - valueA;
    final hexB = valueB.toRadixString(16).padLeft(6, '0');
    final has5gSuffix = RegExp(r'_5g$', caseSensitive: false).hasMatch(ssid);

    return WifiPasswordResult(
      ok: true,
      password: 'wlan$hexB',
      hexA: hexA,
      hexB: hexB,
      normalizedSsid: 'fh_$hexA${has5gSuffix ? '_5G' : ''}',
      has5gSuffix: has5gSuffix,
    );
  }

  /* ------------------------------ MD5 (RFC 1321) ---------------------------- */

  static String _md5Hex(String input) {
    final bytes = utf8.encode(input);
    final bitLength = bytes.length * 8;
    final paddedLength = ((bytes.length + 8) ~/ 64 + 1) * 64;

    final buffer = Uint8List(paddedLength);
    buffer.setRange(0, bytes.length, bytes);
    buffer[bytes.length] = 0x80;

    final view = ByteData.view(buffer.buffer);
    view.setUint32(paddedLength - 8, bitLength & 0xFFFFFFFF, Endian.little);
    view.setUint32(
      paddedLength - 4,
      (bitLength >> 32) & 0xFFFFFFFF,
      Endian.little,
    );

    var a0 = 0x67452301;
    var b0 = 0xEFCDAB89;
    var c0 = 0x98BADCFE;
    var d0 = 0x10325476;

    for (var offset = 0; offset < paddedLength; offset += 64) {
      final words = List<int>.generate(
        16,
        (i) => view.getUint32(offset + i * 4, Endian.little),
      );

      var a = a0;
      var b = b0;
      var c = c0;
      var d = d0;

      for (var i = 0; i < 64; i++) {
        int f;
        int g;
        if (i < 16) {
          f = (b & c) | (~b & d);
          g = i;
        } else if (i < 32) {
          f = (d & b) | (~d & c);
          g = (5 * i + 1) % 16;
        } else if (i < 48) {
          f = b ^ c ^ d;
          g = (3 * i + 5) % 16;
        } else {
          f = c ^ (b | ~d);
          g = (7 * i) % 16;
        }

        f = (f + a + _md5K[i] + words[g]) & 0xFFFFFFFF;
        a = d;
        d = c;
        c = b;

        final shift = _md5Shifts[((i >> 4) << 2) | (i & 3)];
        b = (b + (((f << shift) & 0xFFFFFFFF) | (f >> (32 - shift)))) &
            0xFFFFFFFF;
      }

      a0 = (a0 + a) & 0xFFFFFFFF;
      b0 = (b0 + b) & 0xFFFFFFFF;
      c0 = (c0 + c) & 0xFFFFFFFF;
      d0 = (d0 + d) & 0xFFFFFFFF;
    }

    return _wordToHexLE(a0) +
        _wordToHexLE(b0) +
        _wordToHexLE(c0) +
        _wordToHexLE(d0);
  }

  static String _wordToHexLE(int word) {
    final buffer = StringBuffer();
    for (var i = 0; i < 4; i++) {
      buffer.write(
        ((word >> (i * 8)) & 0xFF).toRadixString(16).padLeft(2, '0'),
      );
    }
    return buffer.toString();
  }
}

class Rp4423AdminResult {
  const Rp4423AdminResult({
    required this.username,
    required this.password,
    required this.normalizedMac,
    required this.digest,
  });

  final String username;
  final String password;
  final String normalizedMac;
  final String digest;
}

class WifiPasswordResult {
  const WifiPasswordResult({
    required this.ok,
    this.error = '',
    this.password,
    this.hexA,
    this.hexB,
    this.normalizedSsid,
    this.has5gSuffix = false,
  });

  final bool ok;
  final String error;
  final String? password;
  final String? hexA;
  final String? hexB;
  final String? normalizedSsid;
  final bool has5gSuffix;
}
