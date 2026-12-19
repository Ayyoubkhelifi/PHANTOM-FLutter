import 'package:flutter/services.dart';

import '../models/wifi_network.dart';

class WifiException implements Exception {
  const WifiException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

class WifiConnectionResult {
  const WifiConnectionResult({required this.connected, this.message});

  final bool connected;
  final String? message;
}

class WifiService {
  static const MethodChannel _channel = MethodChannel('phantom/wifi');

  Future<List<WifiNetwork>> scan() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('scan');
      if (raw is! List) return const [];

      final networks = <WifiNetwork>[];
      for (final item in raw) {
        if (item is Map) {
          networks.add(WifiNetwork.fromMap(Map<Object?, Object?>.from(item)));
        }
      }

      networks.removeWhere((network) => network.ssid.isEmpty);
      networks.sort((a, b) {
        final bySignal = b.level.compareTo(a.level);
        if (bySignal != 0) return bySignal;
        return a.ssid.compareTo(b.ssid);
      });
      return networks;
    } on PlatformException catch (error) {
      throw WifiException(_messageFor(error), code: error.code);
    } on MissingPluginException {
      throw const WifiException(
        'Wi-Fi scanning is only available in the Android build.',
      );
    }
  }

  Future<bool> isLocationEnabled() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('isLocationEnabled');
      return raw == true;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  Future<void> openLocationSettings() async {
    try {
      await _channel.invokeMethod<Object?>('openLocationSettings');
    } on PlatformException {
      // Settings could not be opened; the error stays visible on screen.
    } on MissingPluginException {
      // Not running on Android.
    }
  }

  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<Object?>('openAppSettings');
    } on PlatformException {
      // Settings could not be opened; the error stays visible on screen.
    } on MissingPluginException {
      // Not running on Android.
    }
  }

  Future<WifiConnectionResult> connect({
    required String ssid,
    required String bssid,
    required String password,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Object?>('connect', {
        'ssid': ssid,
        'bssid': bssid,
        'password': password,
      });

      if (raw is Map) {
        final map = Map<Object?, Object?>.from(raw);
        return WifiConnectionResult(
          connected: map['connected'] == true,
          message: map['message'] as String?,
        );
      }
      return const WifiConnectionResult(
        connected: false,
        message: 'Unexpected response from Android.',
      );
    } on PlatformException catch (error) {
      throw WifiException(_messageFor(error), code: error.code);
    } on MissingPluginException {
      throw const WifiException(
        'Wi-Fi connection is only available in the Android build.',
      );
    }
  }

  Future<void> disconnect() async {
    try {
      await _channel.invokeMethod<void>('disconnect');
    } on PlatformException {
      // Nothing to disconnect.
    } on MissingPluginException {
      // Nothing to disconnect.
    }
  }

  String _messageFor(PlatformException error) {
    switch (error.code) {
      case 'location_disabled':
        return 'Location services are turned off. Turn on location to scan Wi-Fi networks.';
      case 'permission_denied':
        return 'Location and Nearby Wi-Fi permissions are required for Wi-Fi access.';
      case 'wifi_disabled':
        return 'Turn on Wi-Fi and try again.';
      case 'scan_busy':
        return 'A Wi-Fi scan is already running.';
      case 'connect_busy':
        return 'A connection is already in progress.';
      case 'bad_args':
        return 'Missing router details for the connection request.';
      case 'connect_failed':
        return error.message ?? 'Could not start the connection.';
      default:
        return error.message ?? 'Wi-Fi operation failed (${error.code}).';
    }
  }
}
