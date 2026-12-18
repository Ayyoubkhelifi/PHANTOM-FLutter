import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phantom_lab/screens/scan_screen.dart';
import 'package:phantom_lab/theme/phantom_theme.dart';

void main() {
  testWidgets('scan screen renders blacklist and scan action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPhantomTheme(),
        home: Scaffold(
          body: ScanScreen(
            onConnected: (_) async {},
            onManageBlacklist: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('UNAUTHORIZED NETWORKS'), findsOneWidget);
    expect(find.text('SCAN NEARBY NETWORKS'), findsOneWidget);
    expect(find.text('No networks scanned yet'), findsOneWidget);
    expect(find.text('ADD BLACKLISTED NETWORKS'), findsOneWidget);
  });
}