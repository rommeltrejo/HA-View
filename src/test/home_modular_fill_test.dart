import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/home_modular_app.dart';
import 'package:ha_view/faces/home_modular_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/home_modular_controller.dart';
import 'package:ha_view/services/home_modular_data.dart';

/// The reported bug (Windows, 2026-12-05): Home showed the HA
/// dashboard strip below the tiles. The modular views' root
/// container shrank to the scroll view's content height, so
/// the shell's HA WebView showed through underneath. The
/// gradient ground must cover the whole screen.
void main() {
  Finder gradientGround() => find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).gradient != null,
      );

  Future<void> pumpAt(
    WidgetTester tester,
    Widget child,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.dark.themeData,
        home: Scaffold(body: child),
      ),
    );
    await tester.pump();
  }

  testWidgets('Home app ground fills the screen', (tester) async {
    final controller = HomeModularController()
      ..setSnapshot(ModularSnapshot.empty);
    await pumpAt(
      tester,
      HomeModularView(
        controller: controller,
        onCameraTileTap: () {},
        onBack: () {},
      ),
    );
    expect(tester.getSize(gradientGround()), const Size(1280, 800));
    expect(find.text('No lights, fans or locks found'), findsOneWidget);
  });

  testWidgets('Home face ground fills the screen', (tester) async {
    final controller = HomeModularController()
      ..setSnapshot(ModularSnapshot.empty);
    await pumpAt(
      tester,
      HomeModularFaceView(controller: controller),
    );
    expect(tester.getSize(gradientGround()), const Size(1280, 800));
  });
}
