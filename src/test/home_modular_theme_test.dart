import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/home_modular_face.dart';
import 'package:ha_view/faces/home_modular_app.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/home_modular_controller.dart';
import 'package:ha_view/services/home_modular_data.dart';

void main() {
  group('Home Modular theme', () {
    HomeModularController controller() {
      final c = HomeModularController();
      c.setSnapshot(
        normalizeModular([
          {
            'entity_id': 'climate.living_room',
            'state': 'heat',
            'attributes': {
              'friendly_name': 'Living Room',
              'current_temperature': 20.4,
              'temperature': 21,
              'min_temp': 15,
              'max_temp': 25,
              'temperature_unit': '°C',
            },
          },
          {
            'entity_id': 'light.room0',
            'state': 'on',
            'attributes': {'friendly_name': 'Room 0'},
          },
          {
            'entity_id': 'light.room1',
            'state': 'off',
            'attributes': {'friendly_name': 'Room 1'},
          },
          {
            'entity_id': 'lock.front_door',
            'state': 'locked',
            'attributes': {'friendly_name': 'Front Door Lock'},
          },
          {
            'entity_id': 'camera.front_door',
            'state': 'streaming',
            'attributes': {'friendly_name': 'Front Door'},
          },
          {
            'entity_id': 'scene.movie',
            'state': 'scening',
            'attributes': {'friendly_name': 'Movie'},
          },
          {
            'entity_id': 'cover.blind',
            'state': 'open',
            'attributes': {
              'friendly_name': 'Blind',
              'current_position': 50,
            },
          },
        ]),
      );
      return c;
    }

    Future<void> pumpFace(WidgetTester tester, ThemeMode mode) async {
      // Tall viewport: the app view's wide layout fixes the top
      // row to 62% of the height (pre-existing layout, untouched).
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 900,
              child: HomeModularFaceView(
                controller: controller(),
                onOpenApp: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> pumpApp(WidgetTester tester, ThemeMode mode) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 1200,
              child: HomeModularView(
                controller: controller(),
                onCameraTileTap: () {},
              ),
            ),
          ),
        ),
      );
      // No pumpAndSettle: the app view runs a 1-second clock
      // timer, so pump once like the face/app pair tests do.
      await tester.pump();
    }

    ThemeData themeSeen(WidgetTester tester, Type type) {
      final ctx = tester.element(find.byType(type));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    testWidgets('Home Modular face is fully light in Light mode', (
      tester,
    ) async {
      await pumpFace(tester, ThemeMode.light);
      expectFullPalette(
        themeSeen(tester, HomeModularFaceView),
        AppPalette.light,
      );
      // Face: title, thermostat, favourites; scenes/covers stay
      // in the app.
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.text('20°C'), findsOneWidget);
      expect(find.text('Room 0'), findsOneWidget);
      expect(find.text('Open Home app'), findsOneWidget);
      expect(find.text('Movie'), findsNothing);
      expect(find.text('Blind'), findsNothing);
      // Title text follows the palette, not a hardcoded colour.
      final title = tester.widget<Text>(find.text('Home'));
      expect(title.style?.color, AppPalette.light.text);
      // On-state light icon keeps its amber accent; the locked
      // lock icon follows the palette text (white was invisible
      // on the pale light glass).
      expect(
        tester.widget<Icon>(find.byIcon(Icons.lightbulb).first).color,
        Colors.amber,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.lock)).color,
        AppPalette.light.text,
      );
    });

    testWidgets('Home Modular face is fully dark in Dark mode', (
      tester,
    ) async {
      await pumpFace(tester, ThemeMode.dark);
      expectFullPalette(
        themeSeen(tester, HomeModularFaceView),
        AppPalette.dark,
      );
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.text('20°C'), findsOneWidget);
      expect(find.text('Room 0'), findsOneWidget);
      expect(find.text('Open Home app'), findsOneWidget);
      final title = tester.widget<Text>(find.text('Home'));
      expect(title.style?.color, AppPalette.dark.text);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.lightbulb).first).color,
        Colors.amber,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.lock)).color,
        AppPalette.dark.text,
      );
    });

    testWidgets('Home Modular app is fully light in Light mode', (
      tester,
    ) async {
      await pumpApp(tester, ThemeMode.light);
      expectFullPalette(
        themeSeen(tester, HomeModularView),
        AppPalette.light,
      );
      // App: the full grid — thermostat, camera, accessories,
      // scenes and covers.
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.text('20°C'), findsOneWidget);
      expect(find.text('Front Door'), findsOneWidget);
      expect(find.text('Room 1'), findsOneWidget);
      expect(find.text('Movie'), findsOneWidget);
      expect(find.text('Blind'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      final name = tester.widget<Text>(find.text('Living Room'));
      expect(name.style?.color, AppPalette.light.secondary);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.lock)).color,
        AppPalette.light.text,
      );
    });

    testWidgets('Home Modular app is fully dark in Dark mode', (
      tester,
    ) async {
      await pumpApp(tester, ThemeMode.dark);
      expectFullPalette(
        themeSeen(tester, HomeModularView),
        AppPalette.dark,
      );
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.text('20°C'), findsOneWidget);
      expect(find.text('Front Door'), findsOneWidget);
      expect(find.text('Room 1'), findsOneWidget);
      expect(find.text('Movie'), findsOneWidget);
      expect(find.text('Blind'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      final name = tester.widget<Text>(find.text('Living Room'));
      expect(name.style?.color, AppPalette.dark.secondary);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.lock)).color,
        AppPalette.dark.text,
      );
    });
  });
}
