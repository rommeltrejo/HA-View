import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/clock_faces.dart';

void main() {
  testWidgets('Clock1 renders clean time and date, no pill/glow', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Clock1View())),
    );
    await tester.pump();
    // Time text is present (format is H:MM, period is AM/PM).
    expect(find.textContaining(RegExp(r'^\d{1,2}:\d{2}$')), findsOneWidget);
    expect(find.textContaining(RegExp(r'^(AM|PM)$')), findsOneWidget);
    // clean glance: no frosted pill (BackdropFilter),
    // no glow/arc layers.
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
