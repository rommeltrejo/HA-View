import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/weather_face.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/weather_data.dart';

void main() {
  testWidgets('weather glance renders conditions, temp and H/L only', (tester) async {
    final controller = WeatherController();
    controller.setEntities([const WeatherEntity(entityId: 'weather.home', name: 'Home', condition: 'sunny', temperature: 20, temperatureUnit: '°C', feelsLike: 19, humidity: 40, windSpeed: 5, windUnit: 'km/h', supportedFeatures: 3)]);
    controller.setForecast(jsonEncode([for (var i = 0; i < 8; i++) {'datetime': DateTime.now().add(Duration(hours: i + 1)).toIso8601String(), 'temperature': 20.0 + i, 'condition': 'sunny', 'precipitation_probability': 10}]), type: 'hourly');
    controller.setDailyForecast(jsonEncode([{'datetime': DateTime.now().toIso8601String(), 'temperature': 24, 'templow': 16, 'condition': 'sunny'}]));
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: WeatherView(weatherController: controller))));
    await tester.pump();
    expect(find.text('Sunny'), findsOneWidget);
    expect(find.text('20°'), findsOneWidget);
    // Roadmap 2: the photo's H/L format, and the face no
    // longer names the place (the app header does).
    expect(find.text('H24°  L16°'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    // glance: no forecast grid, no feels-like.
    // Roadmap 2: the photo's bottom row shows Wind and
    // Humidity when HA reports them, so they are present.
    expect(find.text('Feels like'), findsNothing);
    expect(find.text('Wind'), findsOneWidget);
    expect(find.text('Humidity'), findsOneWidget);
  });
}
