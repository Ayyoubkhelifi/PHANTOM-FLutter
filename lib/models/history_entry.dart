class HistoryEntry {
  const HistoryEntry({
    required this.ssid,
    required this.bssid,
    required this.password,
    required this.connectedAt,
  });

  final String ssid;
  final String bssid;
  final String password;
  final DateTime connectedAt;

  Map<String, dynamic> toJson() => {
    'ssid': ssid,
    'bssid': bssid,
    'password': password,
    'connectedAt': connectedAt.toIso8601String(),
  };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) {
    return HistoryEntry(
      ssid: json['ssid'] as String? ?? '',
      bssid: json['bssid'] as String? ?? '',
      password: json['password'] as String? ?? '',
      connectedAt:
          DateTime.tryParse(json['connectedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
