import 'dart:convert';
import 'app_log.dart';

import 'package:flutter/material.dart';

/// Weather normalization, mirroring the old desktop weather-data.
/// Pure functions, unit-testable. No forecast is synthesized.

const weatherConditions = {
  'clear-night',
  'cloudy',
  'exceptional',
  'fog',
  'hail',
  'lightning',
  'lightning-rainy',
  'partlycloudy',
  'pouring',
  'rainy',
  'snowy',
  'snowy-rainy',
  'sunny',
  'windy',
  'windy-variant',
};

String conditionLabel(String? condition) {
  switch (condition) {
    case 'partlycloudy':
      return 'Partly cloudy';
    case 'clear-night':
      return 'Clear night';
    case 'lightning-rainy':
      return 'Thunderstorms';
    case 'snowy-rainy':
      return 'Sleet';
    case 'windy-variant':
      return 'Windy';
    case null:
      return 'Condition unavailable';
    default:
      return condition[0].toUpperCase() + condition.substring(1);
  }
}

String conditionIcon(String? condition) {
  switch (condition) {
    case 'sunny':
      return '☀';
    case 'clear-night':
      return '☾';
    case 'partlycloudy':
      return '⛅';
    case 'cloudy':
      return '☁';
    case 'fog':
      return '≋';
    case 'rainy':
    case 'pouring':
      return '☂';
    case 'lightning':
    case 'lightning-rainy':
      return 'ϟ';
    case 'snowy':
    case 'snowy-rainy':
    case 'hail':
      return '❄';
    case 'windy':
    case 'windy-variant':
      return '≋';
    default:
      return '—';
  }
}

/// Roadmap 2: the same condition as a Material icon, not a
/// unicode glyph. The glyphs above can render as boxes on a
/// device without a symbol font; the app's bundled Material
/// icon font always has these. The text label stays alongside
/// the icon,
/// so nothing is conveyed by the icon alone.
IconData conditionIconData(String? condition) {
  switch (condition) {
    case 'sunny':
      return Icons.wb_sunny;
    case 'clear-night':
      return Icons.nights_stay;
    case 'partlycloudy':
      return Icons.wb_cloudy;
    case 'cloudy':
      return Icons.cloud;
    case 'fog':
      return Icons.cloud_queue;
    case 'rainy':
    case 'pouring':
      return Icons.umbrella;
    case 'lightning':
    case 'lightning-rainy':
      return Icons.thunderstorm;
    case 'snowy':
    case 'snowy-rainy':
    case 'hail':
      return Icons.ac_unit;
    case 'windy':
    case 'windy-variant':
      return Icons.air;
    default:
      return Icons.cloud_queue;
  }
}

class WeatherEntity {
  const WeatherEntity({
    required this.entityId,
    required this.name,
    required this.condition,
    required this.temperature,
    required this.temperatureUnit,
    required this.feelsLike,
    required this.humidity,
    required this.windSpeed,
    required this.windUnit,
    required this.supportedFeatures,
  });

  final String entityId;
  final String name;
  final String condition;
  final double temperature;
  final String temperatureUnit;
  final double? feelsLike;
  final double? humidity;
  final double? windSpeed;
  final String windUnit;
  final int? supportedFeatures;

  /// 'hourly' when bit 2 is set, 'daily' when bit 1 is set, else null.
  String? get forecastType {
    final bits = supportedFeatures;
    if (bits == null) return null;
    if (bits & 2 != 0) return 'hourly';
    if (bits & 1 != 0) return 'daily';
    return null;
  }
}

class ForecastRow {
  const ForecastRow({
    required this.datetime,
    required this.temperature,
    required this.low,
    required this.precipitationProbability,
    required this.condition,
  });

  final DateTime datetime;
  final double temperature;
  final double? low;
  final double? precipitationProbability;
  final String? condition;
}

bool _isNumber(dynamic value) => value is num && value.isFinite;

double? _asDouble(dynamic value) =>
    _isNumber(value) ? (value as num).toDouble() : null;

String _asString(dynamic value) =>
    value is String ? value : '';

WeatherEntity? normalizeWeather(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^weather\.[a-z0-9_]+$').hasMatch(entityId) ||
      state is! String ||
      !weatherConditions.contains(state)) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final temperature = _asDouble(attrs['temperature']);
  if (temperature == null) return null;
  final humidity = _asDouble(attrs['humidity']);
  final windSpeed = _asDouble(attrs['wind_speed']);
  final supported = attrs['supported_features'];
  return WeatherEntity(
    entityId: entityId,
    name: _displayName(_asString(attrs['friendly_name']).isNotEmpty
        ? _asString(attrs['friendly_name'])
        : entityId),
    condition: state,
    temperature: temperature,
    temperatureUnit: _asString(attrs['temperature_unit']),
    feelsLike: _asDouble(attrs['apparent_temperature']),
    humidity: humidity != null && humidity >= 0 && humidity <= 100
        ? humidity
        : null,
    windSpeed: windSpeed != null && windSpeed >= 0 ? windSpeed : null,
    windUnit: _asString(attrs['wind_speed_unit']),
    supportedFeatures: supported is int ? supported : null,
  );
}

/// HA names some weather entities with a leading "Forecast"
/// ("Forecast Home"); the face shows just the place, never blank.
String _displayName(String name) {
  final stripped = name
    .replaceAll(RegExp(r'\bforecast\b', caseSensitive: false), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
  return stripped.isNotEmpty ? stripped : name;
}

/// Selects the weather entity: hourly support first, then daily,
/// then any, each by entity id. Matches the old selectWeather
/// without a retained id (no retained id exists in Flutter yet).
WeatherEntity? selectWeather(List<WeatherEntity> entities) {
  if (entities.isEmpty) return null;
  int rank(WeatherEntity entity) {
    switch (entity.forecastType) {
      case 'hourly':
        return 0;
      case 'daily':
        return 1;
      default:
        return 2;
    }
  }

  final sorted = List<WeatherEntity>.of(entities);
  sorted.sort((a, b) {
    final rankDiff = rank(a) - rank(b);
    if (rankDiff != 0) return rankDiff;
    return a.entityId.compareTo(b.entityId);
  });
  return sorted.first;
}

List<ForecastRow> parseForecast(
  dynamic value, {
  required String? type,
  DateTime? now,
}) {
  if (value is! String) return [];
  try {
    final decoded = jsonDecode(value);
    if (decoded is! List) return [];
    final effectiveNow = now ?? DateTime.now();
    final rows = <ForecastRow>[];
    for (final row in decoded) {
      if (row is! Map<String, dynamic>) continue;
      final temperature = _asDouble(row['temperature']);
      final datetimeRaw = row['datetime'];
      if (temperature == null || datetimeRaw is! String) continue;
      final datetime = DateTime.tryParse(datetimeRaw);
      if (datetime == null) continue;
      if (datetime.isBefore(
        effectiveNow.subtract(
          Duration(hours: type == 'daily' ? 24 : 1),
        ),
      )) {
        continue;
      }
      final precipitation = _asDouble(row['precipitation_probability']);
      final conditionRaw = row['condition'];
      rows.add(
        ForecastRow(
          datetime: datetime,
          temperature: temperature,
          low: _asDouble(row['templow']),
          precipitationProbability:
              precipitation != null && precipitation >= 0 && precipitation <= 100
                  ? precipitation
                  : null,
          condition: conditionRaw is String &&
                  weatherConditions.contains(conditionRaw)
              ? conditionRaw
              : null,
        ),
      );
    }
    rows.sort((a, b) => a.datetime.compareTo(b.datetime));
    final seen = <String>{};
    final deduped = rows
      .where((row) => seen.add(row.datetime.toIso8601String()))
      .toList();
    final limit = type == 'hourly' ? 8 : type == 'daily' ? 7 : 0;
    return deduped.take(limit).toList();
  } catch (e) {
    AppLog.warn('weather', 'forecast parse failed', e);
    return [];
  }
}

/// Sky for the background gradient: night, storm, or day.
String skyFor({required String condition, required bool isDaytime}) {
  if (!isDaytime) return 'night';
  if ([
    'rainy',
    'pouring',
    'lightning',
    'lightning-rainy',
    'cloudy',
    'fog',
  ].contains(condition)) {
    return 'storm';
  }
  return 'day';
}

bool isDaytimeFor({required String condition, DateTime? now}) {
  if (condition == 'clear-night') return false;
  final hour = (now ?? DateTime.now()).hour;
  return hour >= 6 && hour < 18;
}
