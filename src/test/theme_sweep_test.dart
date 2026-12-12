import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';
import 'package:ha_view/widgets/homeview_glass.dart';
import 'package:ha_view/widgets/live_activity_chips.dart';

/// Roadmap 6 final sweep: the shared widgets that no single
/// surface owned — HomeViewGlass / HomeViewGlassRow and the
/// LiveActivityChips strip. Pumped in both modes; the theme
/// the surface sees must be fully the palette, and the
/// shared colours must follow it.
void main() {
  group('sweep theme', () {
    Future<void> pumpSurface(
      WidgetTester tester,
      ThemeMode mode,
      Widget child,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(body: child),
        ),
      );
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    ThemeData themeSeen(WidgetTester tester, Type type) {
      final ctx = tester.element(find.byType(type));
      return Theme.of(ctx);
    }

    BoxDecoration glassDecoration(WidgetTester tester, Type type) {
      final container = tester.widget<Container>(
        find.descendant(of: find.byType(type), matching: find.byType(Container)),
      );
      return container.decoration! as BoxDecoration;
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    testWidgets('HomeViewGlass is dark glass in Dark, palette card in Light',
        (tester) async {
      // Dark mode: unchanged white-12% fill / white-18% border.
      await pumpSurface(
        tester,
        ThemeMode.dark,
        const HomeViewGlass(child: Text('Tile')),
      );
      expectFullPalette(themeSeen(tester, HomeViewGlass), AppPalette.dark);
      var decoration = glassDecoration(tester, HomeViewGlass);
      expect(
        decoration.color,
        Colors.white.withValues(alpha: 0.12),
      );
      expect(
        decoration.border,
        Border.all(color: Colors.white.withValues(alpha: 0.18)),
      );
      expect(find.text('Tile'), findsOneWidget);

      // Light mode: palette surface + divider border, so the
      // tile keeps definition on the pale ground.
      await pumpSurface(
        tester,
        ThemeMode.light,
        const HomeViewGlass(child: Text('Tile')),
      );
      expectFullPalette(themeSeen(tester, HomeViewGlass), AppPalette.light);
      decoration = glassDecoration(tester, HomeViewGlass);
      expect(decoration.color, AppPalette.light.surface);
      expect(
        decoration.border,
        Border.all(color: AppPalette.light.divider),
      );
      expect(find.text('Tile'), findsOneWidget);
    });

    testWidgets('HomeViewGlassRow is dark glass in Dark, palette card in Light',
        (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        const HomeViewGlassRow(child: Text('Row')),
      );
      expectFullPalette(themeSeen(tester, HomeViewGlassRow), AppPalette.dark);
      var decoration = glassDecoration(tester, HomeViewGlassRow);
      expect(
        decoration.color,
        Colors.white.withValues(alpha: 0.12),
      );
      expect(
        decoration.border,
        Border.all(color: Colors.white.withValues(alpha: 0.18)),
      );

      await pumpSurface(
        tester,
        ThemeMode.light,
        const HomeViewGlassRow(child: Text('Row')),
      );
      expectFullPalette(themeSeen(tester, HomeViewGlassRow), AppPalette.light);
      decoration = glassDecoration(tester, HomeViewGlassRow);
      expect(decoration.color, AppPalette.light.surface);
      expect(
        decoration.border,
        Border.all(color: AppPalette.light.divider),
      );
      expect(find.text('Row'), findsOneWidget);
    });

    testWidgets('Section label still renders (white on saturated glass)',
        (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        const HomeViewSectionLabel(label: 'Daily'),
      );
      expect(find.text('Daily'), findsOneWidget);
      await pumpSurface(
        tester,
        ThemeMode.dark,
        const HomeViewSectionLabel(label: 'Daily'),
      );
      expect(find.text('Daily'), findsOneWidget);
    });

    testWidgets('LiveActivityChips strip follows the palette ground',
        (tester) async {
      Future<void> pumpChips(ThemeMode mode, AppPalette palette) async {
        final timers = TimerController();
        timers.setTimers([
          const TimerEntity(
            entityId: 'timer.pasta',
            name: 'Pasta',
            state: 'paused',
            durationSeconds: 600,
            remainingSeconds: 300,
            finishesAtMs: null,
          ),
        ]);
        final media = MediaController();
        final calendar = CalendarController();
        await pumpSurface(
          tester,
          mode,
          LiveActivityChips(
            timerController: timers,
            mediaController: media,
            calendarController: calendar,
            onOpenApp: (_) {},
          ),
        );
        expectFullPalette(
          themeSeen(tester, LiveActivityChips),
          palette,
        );
        // The timer chip renders, and the strip behind the
        // chips is exactly the palette ground — no hardcoded
        // black / 0xFFF2F2F7 strip in either mode.
        expect(find.byType(ActionChip), findsOneWidget);
        expect(find.textContaining('Pasta'), findsOneWidget);
        final containers =
            tester.widgetList<Container>(find.byType(Container)).toList();
        expect(
          containers.any((c) => c.color == palette.ground),
          isTrue,
        );
        expect(
          containers.any(
            (c) =>
                c.color == Colors.black ||
                c.color == const Color(0xFFF2F2F7),
          ),
          isFalse,
        );
      }

      await pumpChips(ThemeMode.dark, AppPalette.dark);
      await pumpChips(ThemeMode.light, AppPalette.light);
    });
  });
}
