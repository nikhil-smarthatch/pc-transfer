// This is a basic Flutter widget test for AirBridge.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package.

import 'package:flutter_test/flutter_test.dart';

import 'package:airbridge/main.dart';

void main() {
  testWidgets('AirBridge app loads successfully', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const AirBridgeApp());

    // Let the app settle
    await tester.pumpAndSettle();

    // Verify that the app title is displayed.
    expect(find.text('AirBridge'), findsOneWidget);
  });
}
