import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom_lab/screens/scan_screen.dart';
import 'package:phantom_lab/theme/phantom_theme.dart';

Widget _app() {
  return MaterialApp(
    theme: buildPhantomTheme(),
    home: Scaffold(
      body: ScanScreen(
        onConnected: (_) async {},
        onManageBlacklist: () {},
      ),
    ),
  );
}

void main() {
  testWidgets('scan screen renders blacklist and scan action', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.text('SCAN NEARBY NETWORKS'), findsOneWidget);
    expect(find.text('No networks scanned yet'), findsOneWidget);
    expect(find.text('MANAGE BLACKLIST'), findsOneWidget);
    expect(find.text('UNAUTHORIZED NETWORKS'), findsNothing);
  });

  testWidgets('scan screen warns when location services are disabled', (
    tester,
  ) async {
    const channel = MethodChannel('phantom/wifi');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isLocationEnabled') return false;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Location services are turned off. Turn on location to scan Wi-Fi networks.',
      ),
      findsOneWidget,
    );
    expect(find.text('OPEN LOCATION SETTINGS'), findsOneWidget);
  });
}
