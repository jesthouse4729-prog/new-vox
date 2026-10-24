// Smoke test placeholder: pumps only pure widgets.
//
// Full-app pumping needs providers + network, which belong in integration_test.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Material smoke test renders a MaterialApp', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('VoiceClub'))),
      ),
    );
    expect(find.text('VoiceClub'), findsOneWidget);
  });
}
