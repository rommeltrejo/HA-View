import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/timer_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';

void main() {
  group('Timer theme', () {
    TimerController timerController() {
      final controller = TimerController();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      controller.setTimers([
        TimerEntity(
          entityId: 'timer.pasta',
          name: 'Pasta',
          state: 'active',
          durationSeconds: 600,
          remainingSeconds: 300,
          finishesAtMs: nowMs + 300000,
        ),
        TimerEntity(
          entityId: 'timer.tea',
          name: 'Tea',
          state: 'paused',
          durationSeconds: 180,
          remainingSeconds: 90,
          finishesAtMs: null,
        ),
      ]);
      return controller;
    }

    Future<void> pumpTimer(
      WidgetTester tester,
      ThemeMode mode, {
      bool glance = false,
      bool showOthers = false,
    }) async {
      final controller = timerController();
      if (showOthers) controller.setShowOthers(true);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: TimerView(
                timerController: controller,
                glance: glance,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    ThemeData themeSeen(WidgetTester tester) {
      final ctx = tester.element(find.byType(TimerView));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    void expectGround(WidgetTester tester, AppPalette palette) {
      // The face's root Container is the only Container in the
      // subtree with a colour set: it must be the palette ground.
      for (final container
          in tester.widgetList<Container>(find.byType(Container))) {
        if (container.color != null) {
          expect(container.color, palette.ground);
        }
      }
    }

    TextStyle styleOf(WidgetTester tester, String text) {
      final widget = tester.widget<Text>(find.text(text));
      return widget.style!;
    }

    testWidgets('Timer face is fully light in Light mode', (tester) async {
      await pumpTimer(tester, ThemeMode.light, glance: true);
      final palette = AppPalette.light;
      expectFullPalette(themeSeen(tester), palette);
      expectGround(tester, palette);
      // The glance shows the primary countdown only.
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Tea'), findsNothing);
      // Clock in palette text, remaining in the amber accent.
      expect(styleOf(tester, '5 MIN').color, const Color(0xFFFF9F0A));
      expect(styleOf(tester, 'Pasta').color, palette.secondary);
      final clock = tester
          .widgetList<Text>(find.byType(Text))
          .singleWhere((t) => t.style?.fontSize == 120.0);
      expect(clock.style?.color, palette.text);
    });

    testWidgets('Timer face is fully dark in Dark mode', (tester) async {
      await pumpTimer(tester, ThemeMode.dark, glance: true);
      final palette = AppPalette.dark;
      expectFullPalette(themeSeen(tester), palette);
      expectGround(tester, palette);
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Tea'), findsNothing);
      expect(styleOf(tester, '5 MIN').color, const Color(0xFFFF9F0A));
      expect(styleOf(tester, 'Pasta').color, palette.secondary);
      final clock = tester
          .widgetList<Text>(find.byType(Text))
          .singleWhere((t) => t.style?.fontSize == 120.0);
      expect(clock.style?.color, palette.text);
    });

    testWidgets('Timer app is fully light in Light mode', (tester) async {
      await pumpTimer(
        tester,
        ThemeMode.light,
        showOthers: true,
      );
      final palette = AppPalette.light;
      expectFullPalette(themeSeen(tester), palette);
      expectGround(tester, palette);
      // App view: primary + other timers + manage controls.
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Tea'), findsOneWidget);
      expect(find.text('Pause'), findsWidgets);
      expect(find.text('Cancel'), findsWidgets);
      expect(styleOf(tester, 'Tea').color, palette.text);
      expect(styleOf(tester, '5 MIN').color, const Color(0xFFFF9F0A));
      final clock = tester
          .widgetList<Text>(find.byType(Text))
          .singleWhere((t) => t.style?.fontSize == 120.0);
      expect(clock.style?.color, palette.text);
    });

    testWidgets('Timer app is fully dark in Dark mode', (tester) async {
      await pumpTimer(
        tester,
        ThemeMode.dark,
        showOthers: true,
      );
      final palette = AppPalette.dark;
      expectFullPalette(themeSeen(tester), palette);
      expectGround(tester, palette);
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Tea'), findsOneWidget);
      expect(find.text('Pause'), findsWidgets);
      expect(find.text('Cancel'), findsWidgets);
      expect(styleOf(tester, 'Tea').color, palette.text);
      expect(styleOf(tester, '5 MIN').color, const Color(0xFFFF9F0A));
      final clock = tester
          .widgetList<Text>(find.byType(Text))
          .singleWhere((t) => t.style?.fontSize == 120.0);
      expect(clock.style?.color, palette.text);
    });
  });
}
