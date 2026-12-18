import 'package:flutter_test/flutter_test.dart';
import 'package:phantom_lab/services/fiberhome_wifi.dart';

void main() {
  group('FiberHome SSID password derivation', () {
    test('matches published and verified vectors', () {
      expect(FiberHomeWifi.derivePassword('fh_a1f9d1'), 'wlan5e062e');
      expect(FiberHomeWifi.derivePassword('fh_e12540_5G'), 'wlan1edabf');
    });

    test('accepts suffix and case variants', () {
      for (final ssid in [
        'fh_e12540_5g',
        'fh_E12540_5G',
        '  fh_e12540_5G  ',
      ]) {
        expect(FiberHomeWifi.derivePassword(ssid), 'wlan1edabf', reason: ssid);
      }
    });

    test('handles complement boundaries with zero padding', () {
      expect(FiberHomeWifi.derivePassword('fh_ffffff'), 'wlan000000');
      expect(FiberHomeWifi.derivePassword('fh_000000'), 'wlanffffff');
      expect(FiberHomeWifi.derivePassword('fh_000001'), 'wlanfffffe');
      expect(FiberHomeWifi.derivePassword('fh_fffffe'), 'wlan000001');
    });

    test('rejects malformed SSIDs', () {
      for (final bad in [
        'fh_',
        'fh_12345',
        'fh_1234567',
        'fh_12345g',
        'fh-123456',
        'FH_123456',
        'my_fh_123456',
        'fh_123456_5G_extra',
        'home_wifi',
      ]) {
        expect(FiberHomeWifi.derivePassword(bad), isNull, reason: bad);
        expect(FiberHomeWifi.isSupportedSsid(bad), isFalse, reason: bad);
      }
    });
  });
}
