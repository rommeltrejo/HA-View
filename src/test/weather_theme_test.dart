import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/weather_face.dart';
import 'package:ha_view/faces/weather_app.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/weather_data.dart';

void main() {
  group('Weather theme', () {
    late WeatherController controller;

    setUp(() {
      controller = WeatherController();
      controller.setEntities([
        const WeatherEntity(
          entityId: 'weather.home',
          name: 'Home',
          condition: 'sunny',
          temperature: 20,
          temperatureUnit: '°C',
          feelsLike: 19,
          humidity: 40,
          windSpeed: 5,
          windUnit: 'km/h',
          supportedFeatures: 3,
        ),
      ]);
      controller.setForecast(
        jsonEncode([
          for (var i = 0; i < 8; i++)
            {
              'datetime': DateTime.now()
                  .add(Duration(hours: i + 1))
                  .toIso8601String(),
              'temperature': 20.0 + i,
              'condition': 'sunny',
              'precipitation_probability': 10,
            },
        ]),
        type: 'hourly',
      );
      controller.setDailyForecast(
        jsonEncode([
          {
            'datetime': DateTime.now().toIso8601String(),
            'temperature': 24,
            'templow': 16,
            'condition': 'sunny',
          },
        ]),
      );
    });

    Future<void> pumpSurface(
      WidgetTester tester,
      ThemeMode mode,
      Widget surface,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(body: surface),
        ),
      );
      // No pumpAndSettle: the face/app run a 30s clock timer
      // and a looping cloud-drift animation, so settling
      // never completes. One pump renders the surface.
      await tester.pump();
    }

    ThemeData themeSeen(WidgetTester tester, Type surfaceType) {
      final ctx = tester.element(find.byType(surfaceType));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    testWidgets('Weather face is fully light in Light mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        WeatherView(weatherController: controller),
      );
      expectFullPalette(themeSeen(tester, WeatherView), AppPalette.light);
      expect(find.text('Sunny'), findsOneWidget);
      expect(find.text('20°'), findsOneWidget);
      expect(find.text('H24°  L16°'), findsOneWidget);
      expect(find.text('Wind'), findsOneWidget);
      expect(find.text('Humidity'), findsOneWidget);
    });

    testWidgets('Weather face is fully dark in Dark mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        WeatherView(weatherController: controller),
      );
      expectFullPalette(themeSeen(tester, WeatherView), AppPalette.dark);
      expect(find.text('Sunny'), findsOneWidget);
      expect(find.text('20°'), findsOneWidget);
      expect(find.text('H24°  L16°'), findsOneWidget);
      expect(find.text('Wind'), findsOneWidget);
      expect(find.text('Humidity'), findsOneWidget);
    });

    testWidgets('Weather face empty state is light in Light mode', (
      tester,
    ) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        WeatherView(weatherController: WeatherController()),
      );
      expectFullPalette(themeSeen(tester, WeatherView), AppPalette.light);
      final text = tester.widget<Text>(find.text('No weather found'));
      expect(text.style?.color, AppPalette.light.text);
    });

    testWidgets('Weather face empty state is dark in Dark mode', (
      tester,
    ) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        WeatherView(weatherController: WeatherController()),
      );
      expectFullPalette(themeSeen(tester, WeatherView), AppPalette.dark);
      final text = tester.widget<Text>(find.text('No weather found'));
      expect(text.style?.color, AppPalette.dark.text);
    });

    testWidgets('Weather app is fully light in Light mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        WeatherAppView(weatherController: controller),
      );
      expectFullPalette(themeSeen(tester, WeatherAppView), AppPalette.light);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Conditions'), findsOneWidget);
      expect(find.text('Now'), findsOneWidget);
      expect(find.text('No forecast yet'), findsNothing);
      // Daily and Highlights sit below the fold in the
      // 800px viewport: scroll to them.
      await tester.scrollUntilVisible(find.text('Daily'), 200);
      await tester.pump();
      expect(find.text('Daily'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Highlights'), 200);
      await tester.pump();
      expect(find.text('Highlights'), findsOneWidget);
    });

    testWidgets('Weather app is fully dark in Dark mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        WeatherAppView(weatherController: controller),
      );
      expectFullPalette(themeSeen(tester, WeatherAppView), AppPalette.dark);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Conditions'), findsOneWidget);
      expect(find.text('Now'), findsOneWidget);
      expect(find.text('No forecast yet'), findsNothing);
      await tester.scrollUntilVisible(find.text('Daily'), 200);
      await tester.pump();
      expect(find.text('Daily'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Highlights'), 200);
      await tester.pump();
      expect(find.text('Highlights'), findsOneWidget);
    });

    testWidgets('Weather app empty state is light in Light mode', (
      tester,
    ) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        WeatherAppView(weatherController: WeatherController()),
      );
      expectFullPalette(themeSeen(tester, WeatherAppView), AppPalette.light);
      final text = tester.widget<Text>(find.text('No forecast yet'));
      expect(text.style?.color, AppPalette.light.secondary);
    });

    testWidgets('Weather app empty state is dark in Dark mode', (
      tester,
    ) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        WeatherAppView(weatherController: WeatherController()),
      );
      expectFullPalette(themeSeen(tester, WeatherAppView), AppPalette.dark);
      final text = tester.widget<Text>(find.text('No forecast yet'));
      expect(text.style?.color, AppPalette.dark.secondary);
    });

    testWidgets('Weather app locations menu is light in Light mode', (
      tester,
    ) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        WeatherAppView(weatherController: controller),
      );
      await tester.tap(find.byIcon(Icons.list));
      await tester.pump();
      expectFullPalette(themeSeen(tester, WeatherAppView), AppPalette.light);
      final title = tester.widget<Text>(find.text('Weather'));
      expect(title.style?.color, AppPalette.light.text);
      // 'Home' appears twice with the menu open: the app
      // header and the menu row.
      expect(find.text('Home'), findsNWidgets(2));
    });

    testWidgets('Weather app locations menu is dark in Dark mode', (
      tester,
    ) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        WeatherAppView(weatherController: controller),
      );
      await tester.tap(find.byIcon(Icons.list));
      await tester.pump();
      expectFullPalette(themeSeen(tester, WeatherAppView), AppPalette.dark);
      final title = tester.widget<Text>(find.text('Weather'));
      expect(title.style?.color, AppPalette.dark.text);
      expect(find.text('Home'), findsNWidgets(2));
    });
  });
}
