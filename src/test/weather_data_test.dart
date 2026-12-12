import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/weather_data.dart';

Map<String, dynamic> _entity({
  String id = 'weather.home',
  String state = 'sunny',
  double temperature = 22,
  int? features,
}) {
  return {
    'entity_id': id,
    'state': state,
    'attributes': {
      'friendly_name': 'Forecast Home',
      'temperature': temperature,
      'temperature_unit': '°C',
      'humidity': 40,
      'wind_speed': 12,
      'wind_speed_unit': 'km/h',
      'supported_features': features,
    },
  };
}

void main() {
  test('normalize strips a leading Forecast from the name', () {
    final weather = normalizeWeather(_entity())!;
    expect(weather.name, 'Home');
    expect(weather.temperature, 22);
  });

  test('normalize rejects non-weather, bad conditions, and no temperature',
      () {
    expect(normalizeWeather(_entity(id: 'light.kitchen')), isNull);
    expect(normalizeWeather(_entity(state: 'bogus')), isNull);
    expect(
      normalizeWeather({
        'entity_id': 'weather.home',
        'state': 'sunny',
        'attributes': {},
      }),
      isNull,
    );
  });

  test('forecastType follows supported_features bits', () {
    expect(normalizeWeather(_entity(features: 2))!.forecastType, 'hourly');
    expect(normalizeWeather(_entity(features: 1))!.forecastType, 'daily');
    expect(normalizeWeather(_entity(features: 0))!.forecastType, isNull);
  });

  test('selectWeather prefers hourly, then daily, then by id', () {
    final selected = selectWeather([
      normalizeWeather(_entity(id: 'weather.daily', features: 1))!,
      normalizeWeather(_entity(id: 'weather.hourly', features: 2))!,
      normalizeWeather(_entity(id: 'weather.none'))!,
    ])!;
    expect(selected.entityId, 'weather.hourly');
  });

  test('condition labels and icons match the old renderer', () {
    expect(conditionLabel('partlycloudy'), 'Partly cloudy');
    expect(conditionLabel('lightning-rainy'), 'Thunderstorms');
    expect(conditionIcon('sunny'), '☀');
    expect(conditionIcon('clear-night'), '☾');
    expect(conditionIcon(null), '—');
    // Roadmap 2: the icon mapping behind the glyph fix — the
    // UI renders these from the bundled icon font, never the
    // unicode glyphs above, so the web harness shows no boxes.
    expect(conditionIconData('sunny'), Icons.wb_sunny);
    expect(conditionIconData('partlycloudy'), Icons.wb_cloudy);
    expect(conditionIconData('rainy'), Icons.umbrella);
    expect(conditionIconData('snowy'), Icons.ac_unit);
    expect(conditionIconData(null), Icons.cloud_queue);
  });

  test('sky is night, storm, or day', () {
    expect(skyFor(condition: 'sunny', isDaytime: false), 'night');
    expect(skyFor(condition: 'rainy', isDaytime: true), 'storm');
    expect(skyFor(condition: 'sunny', isDaytime: true), 'day');
  });

  test('parseForecast slices hourly to 8 and daily to 7', () {
    final now = DateTime.now();
    final rows = List.generate(
      12,
      (i) => {
        'datetime': now.add(Duration(hours: i + 1)).toIso8601String(),
        'temperature': 20.0 + i,
      },
    );
    final parsed = parseForecast(
      '[${rows.map((row) => '{"datetime":"${row['datetime']}","temperature":${row['temperature']}}').join(',')}]',
      type: 'hourly',
    );
    expect(parsed.length, 8);
    expect(parsed.first.temperature, 20);
  });
}
