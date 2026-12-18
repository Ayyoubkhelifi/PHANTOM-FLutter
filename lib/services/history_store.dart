import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/history_entry.dart';

class HistoryStore {
  HistoryStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _key = 'phantom_lab_history_v1';

  final FlutterSecureStorage _storage;

  Future<List<HistoryEntry>> load() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((item) => HistoryEntry.fromJson(Map<String, dynamic>.from(item)))
          .where((entry) => entry.ssid.isNotEmpty && entry.bssid.isNotEmpty)
          .toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> save(List<HistoryEntry> entries) async {
    await _storage.write(
      key: _key,
      value: jsonEncode(entries.map((entry) => entry.toJson()).toList()),
    );
  }
}
