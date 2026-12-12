import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/weather_data.dart';

void main() {
  group('Weather picker', () {
    const home = WeatherEntity(
      entityId: 'weather.home',
      name: 'Home',
      condition: 'sunny',
      temperature: 20,
      temperatureUnit: '°C',
      feelsLike: null,
      humidity: null,
      windSpeed: null,
      windUnit: '',
      supportedFeatures: 2,
    );
    const office = WeatherEntity(
      entityId: 'weather.office',
      name: 'Office',
      condition: 'cloudy',
      temperature: 18,
      temperatureUnit: '°C',
      feelsLike: null,
      humidity: null,
      windSpeed: null,
      windUnit: '',
      supportedFeatures: 1,
    );

    test('auto-pick first, explicit pick wins, unknown ignored', () {
      final controller = WeatherController();
      controller.setEntities([home, office]);
      expect(controller.current?.entityId, 'weather.home');
      controller.selectEntity('weather.office');
      expect(controller.current?.entityId, 'weather.office');
      expect(controller.pickedEntityId, 'weather.office');
      controller.selectEntity('weather.nope');
      expect(controller.current?.entityId, 'weather.office');
      controller.selectEntity(null);
      expect(controller.current?.entityId, 'weather.home');
    });

    test('a pick that disappears falls back to auto-pick', () {
      final controller = WeatherController();
      controller.setEntities([home, office]);
      controller.selectEntity('weather.office');
      controller.setEntities([home]);
      expect(controller.current?.entityId, 'weather.home');
    });
  });
}
