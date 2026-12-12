import 'dart:async';
import 'dart:convert';

import 'app_log.dart';
import 'ha_bridge.dart';
import 'ha_states_store.dart';
import 'store_slice_emitter.dart';
import 'weather_data.dart';

/// Weather entities from the shared states store. Forecasts
/// come from bridge subscriptions (`weather/subscribe_forecast`,
/// as in the old desktop runtime): one subscription per
/// selected entity and type, re-established when the bridge
/// reconnects. Only a delivered forecast replaces the last
/// one; a failed subscription keeps it.
class HaWeatherAdapter {
  HaWeatherAdapter({required HaStatesStore store, required this.bridge})
    : store = store,
      _emitter = SliceEmitter<List<WeatherEntity>>(
        store: store,
        rawSlice: () => store.statesWithPrefix('weather.'),
        parse: (raw) => raw
          .map(normalizeWeather)
          .whereType<WeatherEntity>()
          .toList(),
      );

  final HaStatesStore store;
  final HaBridge bridge;
  final SliceEmitter<List<WeatherEntity>> _emitter;

  final StreamController<String?> _forecastController =
      StreamController<String?>.broadcast();
  final StreamController<String?> _dailyForecastController =
      StreamController<String?>.broadcast();

  Stream<List<WeatherEntity>> get currentStream => _emitter.stream;
  Stream<String?> get forecastStream => _forecastController.stream;
  Stream<String?> get dailyForecastStream =>
      _dailyForecastController.stream;

  String? _forecastEntityId;
  String? _forecastType;
  String? _dailyEntityId;
  StreamSubscription<dynamic>? _forecastSub;
  StreamSubscription<dynamic>? _dailySub;
  String? _subscribedForecastKey;
  String? _subscribedDailyKey;
  StreamSubscription<void>? _storeSub;
  bool _wasConnected = false;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _emitter.start();
    _storeSub = store.changes.listen((_) {
      final connected = store.connected;
      if (!connected && _wasConnected) {
        // JS-side subscriptions died with the old session;
        // forget them so the reconnect re-subscribes.
        _subscribedForecastKey = null;
        _subscribedDailyKey = null;
      }
      if (connected && !_wasConnected) {
        _resubscribe();
      }
      _wasConnected = connected;
    });
  }

  /// Selects the forecast subscriptions (the HA face calls
  /// this when the selected weather entity changes) and
  /// re-emits current conditions.
  Future<List<WeatherEntity>> checkNow({
    String? forecastEntityId,
    String? forecastType,
    String? dailyForecastEntityId,
  }) async {
    if (forecastEntityId != null) _forecastEntityId = forecastEntityId;
    if (forecastType != null) _forecastType = forecastType;
    if (dailyForecastEntityId != null) _dailyEntityId = dailyForecastEntityId;
    _resubscribe();
    return _emitter.emit(force: true) ?? const [];
  }

  void _resubscribe() {
    final forecastKey = _forecastEntityId == null || _forecastType == null
        ? null
        : '$_forecastEntityId|$_forecastType';
    if (forecastKey != null && forecastKey != _subscribedForecastKey) {
      _subscribedForecastKey = forecastKey;
      _forecastSub?.cancel();
      _forecastSub = _subscribeForecast(
        _forecastEntityId!,
        _forecastType!,
        _forecastController,
      );
    }
    final dailyKey = _dailyEntityId == null ? null : '$_dailyEntityId|daily';
    if (dailyKey != null && dailyKey != _subscribedDailyKey) {
      _subscribedDailyKey = dailyKey;
      _dailySub?.cancel();
      _dailySub = _subscribeForecast(
        _dailyEntityId!,
        'daily',
        _dailyForecastController,
      );
    }
  }

  StreamSubscription<dynamic> _subscribeForecast(
    String entityId,
    String forecastType,
    StreamController<String?> controller,
  ) {
    return bridge
      .subscribe({
          'type': 'weather/subscribe_forecast',
          'entity_id': entityId,
          'forecast_type': forecastType,
        })
      .listen(
          (message) {
            if (message is Map && message['forecast'] is List) {
              if (!controller.isClosed) {
                controller.add(jsonEncode(message['forecast']));
              }
            }
          },
          onError: (Object e) {
            AppLog.warn('weather', 'forecast subscription failed', e);
          },
        );
  }

  void dispose() {
    _started = false;
    _storeSub?.cancel();
    _storeSub = null;
    _forecastSub?.cancel();
    _dailySub?.cancel();
    _emitter.dispose();
    _forecastController.close();
    _dailyForecastController.close();
  }
}
