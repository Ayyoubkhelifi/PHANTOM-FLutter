import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class LabBlacklist {
  LabBlacklist({FlutterSecureStorage? storage}) 
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _key = 'phantom_lab_blacklist_v1';

  final FlutterSecureStorage _storage;

  Future<List<String>> load() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return [];
    
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<String>()
          .toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> save(List<String> blacklist) async {
    await _storage.write(
      key: _key,
      value: jsonEncode(blacklist),
    );
  }

  Future<bool> isBlacklisted(String bssid) async {
    final blacklist = await load();
    return blacklist.contains(bssid.toUpperCase());
  }

  Future<bool> isBlacklistedBySsid(String ssid) async {
    final blacklist = await load();
    return blacklist.contains(ssid.trim().toUpperCase());
  }
}