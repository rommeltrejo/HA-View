import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/widgets/web_view_host.dart';

/// The Apple-style sheet header over web destinations:
/// grabber, title, circular close button, drag-down dismiss.
void main() {
  Future<void> pumpHeader(
    WidgetTester tester, {
    required VoidCallback onClose,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WebSheetHeader(title: 'Hermes', onClose: onClose),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the title and a labeled close button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpHeader(tester, onClose: () {});
    expect(find.text('Hermes'), findsOneWidget);
    expect(find.bySemanticsLabel('Close Hermes'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    handle.dispose();
  });

  testWidgets('tapping the close button dismisses', (tester) async {
    var closes = 0;
    await pumpHeader(tester, onClose: () => closes++);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(closes, 1);
  });

  testWidgets('dragging the header down dismisses', (tester) async {
    var closes = 0;
    await pumpHeader(tester, onClose: () => closes++);
    await tester.drag(find.text('Hermes'), const Offset(0, 80));
    await tester.pump();
    expect(closes, greaterThanOrEqualTo(1));
  });

  testWidgets('a small drag does not dismiss', (tester) async {
    var closes = 0;
    await pumpHeader(tester, onClose: () => closes++);
    await tester.drag(find.text('Hermes'), const Offset(0, 20));
    await tester.pump();
    expect(closes, 0);
  });
}
