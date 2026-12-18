import 'package:flutter_test/flutter_test.dart';
import 'package:phantom_lab/services/fiberhome_credentials.dart';

void main() {
  group('RP4423 admin password derivation', () {
    test('matches published vectors', () {
      expect(
        FiberHomeCredentials.generateRp4423AdminPassword(
          'BC:46:32:4A:94:30',
        )?.password,
        '@2AcANs&\$Mpc4pdS',
      );
      expect(
        FiberHomeCredentials.generateRp4423AdminPassword(
          'BC:46:32:4A:94:33',
        )?.password,
        'd95Gc&s6MaMd&YMd',
      );
    });

    test('accepts dashed, compact, and lowercase MAC input', () {
      for (final input in [
        'bc46324a9430',
        'BC-46-32-4A-94-30',
        'bc:46:32:4a:94:30',
        '  BC:46:32:4A:94:30  ',
      ]) {
        final result = FiberHomeCredentials.generateRp4423AdminPassword(input);
        expect(result, isNotNull, reason: input);
        expect(result!.password, '@2AcANs&\$Mpc4pdS', reason: input);
        expect(result.username, 'admin');
        expect(result.normalizedMac, 'BC:46:32:4A:94:30');
      }
    });

    test('rejects malformed MAC input', () {
      for (final bad in ['', 'BC:46:32:4A:94', 'BC:46:32:4A:94:30:00', 'ZZZZZZZZZZZZ']) {
        expect(
          FiberHomeCredentials.generateRp4423AdminPassword(bad),
          isNull,
          reason: bad,
        );
      }
    });

    test('formats partial MAC input progressively', () {
      expect(FiberHomeCredentials.formatMacInput('bc4632'), 'BC:46:32');
      expect(
        FiberHomeCredentials.formatMacInput('bc-46-32-4a-94-30-ff'),
        'BC:46:32:4A:94:30',
      );
      expect(FiberHomeCredentials.formatMacInput('zz'), '');
    });
  });

  group('Wi-Fi password from SSID', () {
    test('matches published vectors', () {
      expect(
        FiberHomeCredentials.generateWifiPasswordFromSsid('fh_a1f9d1').password,
        'wlan5e062e',
      );
      expect(
        FiberHomeCredentials.generateWifiPasswordFromSsid(
          'fh_e12540_5G',
        ).password,
        'wlan1edabf',
      );
    });

    test('handles suffix and case variants', () {
      for (final input in ['fh_e12540_5g', 'fh_E12540_5G', '  fh_e12540_5G  ']) {
        expect(
          FiberHomeCredentials.generateWifiPasswordFromSsid(input).password,
          'wlan1edabf',
          reason: input,
        );
      }
    });

    test('reports invalid input with an error message', () {
      final result = FiberHomeCredentials.generateWifiPasswordFromSsid(
        'home_wifi',
      );
      expect(result.ok, isFalse);
      expect(result.error, isNotEmpty);
    });
  });
}
