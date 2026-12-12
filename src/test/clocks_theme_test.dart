import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/clock_faces.dart';
import 'package:ha_view/faces/flow_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/clock_format.dart';

void main() {
  group('Clocks theme', () {
    Future<void> pumpFace(
      WidgetTester tester,
      Widget face,
      ThemeMode mode,
    ) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: face,
        ),
      );
      // No pumpAndSettle: Clock1/Flow run periodic timers.
      // A 300ms pump lets AnimatedTheme finish the 200ms
      // light/dark transition when the mode changes between
      // pumps in the same test, so Theme.of reads the new mode.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    ThemeData themeSeen(WidgetTester tester, Type faceType) {
      final ctx = tester.element(find.byType(faceType));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    Color? textColor(WidgetTester tester, String text) {
      final widget = tester.widget<Text>(find.text(text).first);
      return widget.style?.color;
    }

    testWidgets('Digital Clock is fully light in Light mode', (tester) async {
      await pumpFace(tester, const Clock1View(), ThemeMode.light);
      expectFullPalette(
        themeSeen(tester, Clock1View),
        AppPalette.light,
      );
      // Time and date render, in the light palette text colour,
      // on the light palette ground.
      final time = find.textContaining(RegExp(r'^\d{1,2}:\d{2}$'));
      expect(time, findsOneWidget);
      expect(textColor(tester, tester.widget<Text>(time).data!), AppPalette.light.text);
      expect(find.textContaining(RegExp(r'^(AM|PM)$')), findsOneWidget);
      final period = find.textContaining(RegExp(r'^(AM|PM)$'));
      expect(
        tester.widget<Text>(period).style?.color,
        AppPalette.light.secondary,
      );
      final grounds = tester
          .widgetList<Container>(find.byType(Container))
          .map((c) => c.color);
      expect(grounds, contains(AppPalette.light.ground));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Digital Clock is fully dark in Dark mode', (tester) async {
      await pumpFace(tester, const Clock1View(), ThemeMode.dark);
      expectFullPalette(
        themeSeen(tester, Clock1View),
        AppPalette.dark,
      );
      final time = find.textContaining(RegExp(r'^\d{1,2}:\d{2}$'));
      expect(time, findsOneWidget);
      expect(textColor(tester, tester.widget<Text>(time).data!), AppPalette.dark.text);
      expect(find.textContaining(RegExp(r'^(AM|PM)$')), findsOneWidget);
      final period = find.textContaining(RegExp(r'^(AM|PM)$'));
      expect(
        tester.widget<Text>(period).style?.color,
        AppPalette.dark.secondary,
      );
      final grounds = tester
          .widgetList<Container>(find.byType(Container))
          .map((c) => c.color);
      expect(grounds, contains(AppPalette.dark.ground));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Analog Clock has a dark variant in Dark mode',
        (tester) async {
      // Light mode: the photo pink, 0xFFF9E6E1 exactly.
      await pumpFace(tester, const Clock2View(), ThemeMode.light);
      expectFullPalette(themeSeen(tester, Clock2View), AppPalette.light);
      expect(
        find.textContaining(RegExp(r'^\d{1,2}:\d{2}$')),
        findsNothing,
      );
      expect(find.byType(CustomPaint), findsWidgets);
      var colours = tester
          .widgetList<Container>(find.byType(Container))
          .map((c) => c.color);
      expect(colours, contains(const Color(0xFFF9E6E1)));
      expect(find.byType(BackdropFilter), findsNothing);

      // Dark mode (2026-11-10): the pink-stays
      // instruction was temporary — the face gets a dark
      // variant, a deep warm plum-brown ground, not pink.
      await pumpFace(tester, const Clock2View(), ThemeMode.dark);
      expectFullPalette(themeSeen(tester, Clock2View), AppPalette.dark);
      expect(find.byType(CustomPaint), findsWidgets);
      colours = tester
          .widgetList<Container>(find.byType(Container))
          .map((c) => c.color);
      expect(colours, contains(const Color(0xFF2A1A1C)));
      expect(colours, isNot(contains(const Color(0xFFF9E6E1))));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Flow renders in both modes with white glyphs',
        (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final palette = AppPalette.of(
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        await pumpFace(tester, const FlowView(), mode);
        expectFullPalette(themeSeen(tester, FlowView), palette);
        expect(find.byType(FlowView), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);
        // Stacked hour over minutes, no panel and no blur.
        expect(find.byType(BackdropFilter), findsNothing);
        final now = DateTime.now();
        // The hour is zero-padded like the minutes (07 over 47).
        expect(find.text(flowHourText(now)), findsWidgets);
        expect(
          find.text(now.minute.toString().padLeft(2, '0')),
          findsWidgets,
        );
        // Roadmap 6 judgment: the frosted-glass font colour
        // stays translucent white in both modes (0.92 for the
        // hour/minutes) — the dark art is darkened so white
        // stays readable on it.
        final glyphColours = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.style?.color);
        expect(
          glyphColours,
          contains(Colors.white.withValues(alpha: 0.92)),
        );
      }
    });
  });
}
