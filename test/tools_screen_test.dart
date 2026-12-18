import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom_lab/screens/tools_screen.dart';
import 'package:phantom_lab/theme/phantom_theme.dart';

void main() {
  testWidgets('tools screen mirrors admin and wifi generators', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPhantomTheme(),
        home: const Scaffold(body: ToolsScreen()),
      ),
    );
    await tester.pump();

    // Default firmware (RP4422) shows factory default credentials.
    expect(find.text('ADMIN PASSWORD'), findsOneWidget);
    expect(find.text('WI-FI PASSWORD'), findsOneWidget);
    expect(find.text('DEFAULT'), findsOneWidget);
    expect(find.text('%0|F?H@f!berhO3e'), findsOneWidget);
    expect(find.text('Factory default. May be changed by the ISP.'), findsOneWidget);
    expect(find.text('Enter the default SSID to derive its key.'), findsOneWidget);

    // Switching to RP4423 shows the MAC-derived flow.
    await tester.tap(find.text('RP4423'));
    await tester.pump();
    expect(find.text('MAC-DERIVED'), findsOneWidget);
    expect(find.text('Enter a MAC address to generate.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'BC:46:32:4A:94:30');
    await tester.pump();
    expect(find.text('superadmin'), findsOneWidget);
    expect(find.text('@2AcANs&\$Mpc4pdS'), findsOneWidget);
    expect(find.text('Same password for both logins.'), findsOneWidget);

    // Wi-Fi password panel derives the WPA key from an fh_ SSID.
    await tester.enterText(find.byType(TextField).last, 'fh_a1f9d1');
    await tester.pump();
    expect(find.text('wlan5e062e'), findsOneWidget);
  });
}
