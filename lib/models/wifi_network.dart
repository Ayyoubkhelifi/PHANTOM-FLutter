class WifiNetwork {
  const WifiNetwork({
    required this.ssid,
    required this.bssid,
    required this.level,
    required this.frequency,
    required this.capabilities,
    required this.timestamp,
  });

  final String ssid;
  final String bssid;
  final int level;
  final int frequency;
  final String capabilities;
  final int timestamp;

  factory WifiNetwork.fromMap(Map<Object?, Object?> map) {
    return WifiNetwork(
      ssid: (map['ssid'] as String? ?? '').trim(),
      bssid: (map['bssid'] as String? ?? '').trim().toUpperCase(),
      level: (map['level'] as num? ?? -100).toInt(),
      frequency: (map['frequency'] as num? ?? 0).toInt(),
      capabilities: map['capabilities'] as String? ?? '',
      timestamp: (map['timestamp'] as num? ?? 0).toInt(),
    );
  }

  bool get isFiberHomeDefaultSsid =>
      RegExp(r'^fh_[0-9a-fA-F]{6}(?:_(?:5G|5g))?$').hasMatch(ssid);

  bool get isOpen =>
      !capabilities.contains('WPA') &&
      !capabilities.contains('WEP') &&
      !capabilities.contains('SAE');

  String get securityLabel {
    if (capabilities.contains('WPA3') || capabilities.contains('SAE')) {
      return 'WPA3';
    }
    if (capabilities.contains('WPA2')) return 'WPA2';
    if (capabilities.contains('WPA')) return 'WPA';
    if (capabilities.contains('WEP')) return 'WEP';
    return 'OPEN';
  }

  String get band => frequency >= 4900 ? '5 GHz' : '2.4 GHz';

  int get signalBars {
    if (level >= -55) return 4;
    if (level >= -67) return 3;
    if (level >= -78) return 2;
    return 1;
  }
}
