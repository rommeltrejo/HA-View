import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/widgets/persistent_web_views.dart';

/// Regression coverage for the 2026-12-07 report: open Hermes,
/// close it, then Home Assistant shows the Hermes site (and
/// keeps showing it). Mounted web apps sat above the HA
/// WebView in the shell Stack, so the topmost web app painted
/// whenever HA was uncovered. Only the active web view may be
/// onstage and tappable now.
void main() {
  Widget view(String id, List<String> taps) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => taps.add(id),
      child: ColoredBox(color: Colors.blue, child: Text(id)),
    );
  }

  Future<void> pumpStack(
    WidgetTester tester, {
    required String? activeId,
    required List<String> taps,
    bool foreground = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PersistentWebViews(
          haChild: view('ha', taps),
          webApps: [
            (id: 'hermes', child: view('hermes', taps)),
            (id: 'openclaw', child: view('openclaw', taps)),
          ],
          activeId: activeId,
          foreground: foreground
              ? const ColoredBox(color: Colors.red, child: Text('home'))
              : null,
        ),
      ),
    );
  }

  bool offstage(WidgetTester tester, String id) {
    final widget = tester.widget<Offstage>(
      find.byKey(ValueKey('persistent-webview-$id')),
    );
    return widget.offstage;
  }

  testWidgets('HA active: every web app is offstage and untappable',
      (tester) async {
    final taps = <String>[];
    await pumpStack(tester, activeId: 'ha', taps: taps);

    expect(offstage(tester, 'hermes'), isTrue);
    expect(offstage(tester, 'openclaw'), isTrue);

    await tester.tap(find.text('ha'));
    expect(taps, ['ha']);
  });

  testWidgets('Hermes active: only Hermes is onstage and tappable',
      (tester) async {
    final taps = <String>[];
    await pumpStack(tester, activeId: 'hermes', taps: taps);

    expect(offstage(tester, 'hermes'), isFalse);
    expect(offstage(tester, 'openclaw'), isTrue);

    await tester.tap(find.text('hermes'));
    expect(taps, ['hermes']);
  });

  testWidgets('Hermes then HA again: HA wins, Hermes stays hidden',
      (tester) async {
    final taps = <String>[];
    await pumpStack(tester, activeId: 'hermes', taps: taps);
    await pumpStack(tester, activeId: 'ha', taps: taps);

    expect(offstage(tester, 'hermes'), isTrue);
    expect(offstage(tester, 'openclaw'), isTrue);

    await tester.tap(find.text('ha'));
    expect(taps, ['ha']);

    // Repeat: still HA, never Hermes.
    await pumpStack(tester, activeId: 'ha', taps: taps);
    await tester.tap(find.text('ha'));
    expect(taps, ['ha', 'ha']);
  });

  testWidgets('foreground covers the stack: no web view is tappable',
      (tester) async {
    final taps = <String>[];
    await pumpStack(tester, activeId: null, taps: taps, foreground: true);

    expect(offstage(tester, 'hermes'), isTrue);
    expect(offstage(tester, 'openclaw'), isTrue);

    await tester.tap(find.text('home'));
    expect(taps, isEmpty);
  });
}
