import 'package:flutter/material.dart';
import 'app_clock.dart';

import 'weather_data.dart';

/// Holds the latest weather snapshot from the HA face WebView.
/// Notifies listeners (the Weather face and the availability gating)
/// on every snapshot. No forecast is synthesized: until the
/// subscription delivers, the forecast section stays hidden.
class WeatherController extends ChangeNotifier {
  WeatherController({this._clock = const SystemClock()});

  final AppClock _clock;
  List<WeatherEntity> _entities = [];
  List<ForecastRow> _forecast = [];
  List<ForecastRow> _dailyForecast = [];
  String? _forecastEntityId;

  /// The user's explicit weather-entity pick, or
  /// null for "auto-pick". A pick that is no longer in the
  /// entity list falls back to auto-pick (see [current]), so a
  /// removed entity never leaves the face blank.
  String? _pickedEntityId;

  String? get pickedEntityId => _pickedEntityId;

  List<WeatherEntity> get entities => List.unmodifiable(_entities);

  WeatherEntity? get current {
    if (_pickedEntityId != null) {
      for (final entity in _entities) {
        if (entity.entityId == _pickedEntityId) return entity;
      }
    }
    return selectWeather(_entities);
  }

  /// Picks one entity by id, or null to return to auto-pick.
  /// An unknown id is ignored (no notify). Used by the Weather
  /// app picker, shown only when more than one entity exists.
  void selectEntity(String? entityId) {
    if (entityId != null &&
        !_entities.any((e) => e.entityId == entityId)) {
      return;
    }
    if (_pickedEntityId == entityId) return;
    _pickedEntityId = entityId;
    // A changed selection needs a new forecast subscription.
    _forecastEntityId = current?.entityId;
    _forecast = [];
    notifyListeners();
  }

  /// Restores a persisted pick without notifying (startup
  /// load, before listeners exist). The pick is validated
  /// against the live list by [current] on first use.
  void setPickedEntityId(String? entityId) {
    _pickedEntityId = entityId;
  }
  List<ForecastRow> get forecast => List.unmodifiable(_forecast);
  List<ForecastRow> get dailyForecast => List.unmodifiable(_dailyForecast);
  String? get forecastType => current?.forecastType;

  /// The entity the forecast subscription is for, or null.
  String? get forecastEntityId => _forecastEntityId;

  void setEntities(List<WeatherEntity> next) {
    _entities = List.of(next);
    final selected = current;
    // A changed selection needs a new forecast subscription.
    if (selected?.entityId != _forecastEntityId) {
      _forecastEntityId = selected?.entityId;
      _forecast = [];
    }
    notifyListeners();
  }

  void setForecast(String? json, {required String? type}) {
    _forecast = parseForecast(json, type: type, now: _clock.now());
    notifyListeners();
  }

  void setDailyForecast(String? json) {
    _dailyForecast = parseForecast(json, type: 'daily', now: _clock.now());
    notifyListeners();
  }
}
