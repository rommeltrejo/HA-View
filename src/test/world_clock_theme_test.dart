import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/world_clock_face.dart';
import 'package:ha_view/screens/world_clock_screen.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/world_clock_controller.dart';

void main() {
  group('World Clock theme', () {
    Future<void> pumpFace(
      WidgetTester tester,
      ThemeMode mode,
      WorldClockController controller,
    ) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(body: WorldClockView(controller: controller)),
        ),
      );
      await tester.pump();
    }

    Future<void> pumpApp(
      WidgetTester tester,
      ThemeMode mode,
      WorldClockController controller,
    ) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          // A fresh State per mode: WorldClockAppView registers
          // its controller listener in initState, and pumpWidget
          // reuses State for the same widget type — without the
          // key, the dark iteration would still listen to the
          // light iteration's controller and never rebuild when
          // the new controller's zones change.
          home: Scaffold(
            body: WorldClockAppView(
              key: ValueKey(mode),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pump();
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump(const Duration(milliseconds: 300));
    }

    void expectFullPalette(WidgetTester tester, AppPalette palette) {
      final ctx = tester.element(find.byType(Scaffold).first);
      final theme = Theme.of(ctx);
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    testWidgets('World Clock face is fully light in Light mode',
        (tester) async {
      final controller = WorldClockController()
        ..setZones(['Europe/London', 'America/New_York']);
      await pumpFace(tester, ThemeMode.light, controller);
      expectFullPalette(tester, AppPalette.light);
      // Title follows the palette text, not hardcoded white.
      final title = tester.widget<Text>(find.text('World Clock'));
      expect(title.style?.color, AppPalette.light.text);
      // Dials and cities render.
      expect(find.text('London'), findsOneWidget);
      expect(find.text('New York'), findsOneWidget);
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(2));
    });

    testWidgets('World Clock face is fully dark in Dark mode',
        (tester) async {
      final controller = WorldClockController()
        ..setZones(['Europe/London', 'America/New_York']);
      await pumpFace(tester, ThemeMode.dark, controller);
      expectFullPalette(tester, AppPalette.dark);
      final title = tester.widget<Text>(find.text('World Clock'));
      expect(title.style?.color, AppPalette.dark.text);
      expect(find.text('London'), findsOneWidget);
      expect(find.text('New York'), findsOneWidget);
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(2));
    });

    testWidgets('World Clock face empty state renders in both modes',
        (tester) async {
      final controller = WorldClockController()..setZones([]);
      await pumpFace(tester, ThemeMode.light, controller);
      expect(find.text('No time zones added yet.'), findsOneWidget);
      await pumpFace(tester, ThemeMode.dark, controller);
      expect(find.text('No time zones added yet.'), findsOneWidget);
    });

    testWidgets('World Clock app is fully light in Light mode',
        (tester) async {
      final controller = WorldClockController()
        ..setZones(['Europe/London', 'America/New_York']);
      await pumpApp(tester, ThemeMode.light, controller);
      expectFullPalette(tester, AppPalette.light);
      final title = tester.widget<Text>(find.text('World Clock'));
      expect(title.style?.color, AppPalette.light.text);
      final subtitle = tester.widget<Text>(
        find.text('The face shows the first 3 zones in this order.'),
      );
      expect(subtitle.style?.color, AppPalette.light.secondary);
      expect(find.text('London'), findsOneWidget);
      expect(find.text('New York'), findsOneWidget);
      // Zone add/search: the dropdown hint and menu surface
      // follow the palette.
      expect(find.text('Add a time zone'), findsOneWidget);
      final dropdown = tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );
      expect(dropdown.dropdownColor, AppPalette.light.surface);
    });

    testWidgets('World Clock app is fully dark in Dark mode',
        (tester) async {
      final controller = WorldClockController()
        ..setZones(['Europe/London', 'America/New_York']);
      await pumpApp(tester, ThemeMode.dark, controller);
      expectFullPalette(tester, AppPalette.dark);
      final title = tester.widget<Text>(find.text('World Clock'));
      expect(title.style?.color, AppPalette.dark.text);
      final subtitle = tester.widget<Text>(
        find.text('The face shows the first 3 zones in this order.'),
      );
      expect(subtitle.style?.color, AppPalette.dark.secondary);
      expect(find.text('London'), findsOneWidget);
      expect(find.text('New York'), findsOneWidget);
      expect(find.text('Add a time zone'), findsOneWidget);
      final dropdown = tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );
      expect(dropdown.dropdownColor, AppPalette.dark.surface);
    });

    testWidgets('World Clock app zone add works in both modes',
        (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final controller = WorldClockController()
          ..setZones(['Europe/London']);
        await pumpApp(tester, mode, controller);
        await tester.tap(find.text('Add a time zone'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // The add menu lists a zone that is not added yet.
        expect(find.text('Tokyo (Asia/Tokyo)'), findsOneWidget);
        await tester.tap(find.text('Tokyo (Asia/Tokyo)'));
        // Let the dropdown menu's pop animation finish before
        // the next iteration re-pumps: the Navigator is reused
        // across pumpWidget calls, so a still-popping menu
        // would leave a duplicate menu item in the tree.
        await tester.pump(const Duration(milliseconds: 400));
        expect(controller.zones, contains('Asia/Tokyo'));
        expect(find.text('Tokyo'), findsOneWidget);
      }
    });
  });
}
