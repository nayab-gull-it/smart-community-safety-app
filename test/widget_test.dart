import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:safety_app/main.dart';
import 'package:safety_app/screens/splash_screen.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    // Provide required initialDarkMode parameter and remove const
    await tester.pumpWidget(SafetyApp(initialDarkMode: false));

    // Wait for frames to settle (optional)
    await tester.pumpAndSettle();

    // Since this is a safety app, replace counter check with SplashScreen check
    expect(find.byType(SplashScreen), findsOneWidget);

    // If you still have a counter somewhere in home screen, you can test taps:
    // expect(find.text('0'), findsOneWidget);
    // expect(find.text('1'), findsNothing);
    //
    // await tester.tap(find.byIcon(Icons.add));
    // await tester.pump();
    // expect(find.text('1'), findsOneWidget);
  });
}
