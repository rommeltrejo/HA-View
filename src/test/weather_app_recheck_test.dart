import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/weather_app.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/weather_data.dart';
import 'dart:convert';

void main() {
  testWidgets('Weather app: Apple top + Conditions strip',
      (tester) async {
    final controller = WeatherController();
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
        for (var i = 0; i < 4; i++)
          {
            'datetime':
                DateTime.now().add(Duration(hours: i + 1)).toIso8601String(),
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
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WeatherAppView(weatherController: controller)),
      ),
    );
    await tester.pump();
    // Apple top: centred city, huge temp, condition, H/L.
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('20°'), findsWidgets);
    expect(find.text('Sunny'), findsWidgets);
    expect(find.text('H:24°  L:16°'), findsWidgets);
    // Top status row, like the Apple photo: menu icon
    // top left, device clock top right (HH:MM, 12-hour).
    // Tapping the menu opens the left overlay panel,
    // not a centred popup.
    expect(find.byIcon(Icons.list), findsOneWidget);
    await tester.tap(find.byIcon(Icons.list));
    await tester.pump();
    expect(find.text('Weather'), findsOneWidget);
    // Tapping the location card closes the panel again.
    await tester.tap(find.text('Home').last);
    await tester.pump();
    expect(find.text('Weather'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.data != null &&
            RegExp(r'^\d{1,2}:\d{2}$').hasMatch(w.data!),
      ),
      findsOneWidget,
    );
    // Conditions toggle: temperature strip first, then
    // tapping the drop switches to the precipitation strip.
    // Wind is shown disabled, not hidden — no wind strip.
    expect(find.text('Conditions'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('Temperature (°C)'), findsOneWidget);
    expect(find.byIcon(Icons.air), findsOneWidget);
    await tester.tap(find.byIcon(Icons.water_drop));
    await tester.pump();
    expect(find.text('Precipitation'), findsOneWidget);
    expect(find.text('10%'), findsWidgets);
    // No vertical Hourly section any more.
    expect(find.text('Hourly'), findsNothing);
  });
}
