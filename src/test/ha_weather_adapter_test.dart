import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_bridge.dart';
import 'package:ha_view/services/ha_states_store.dart';
import 'package:ha_view/services/ha_weather_adapter.dart';
import 'package:ha_view/services/weather_controller.dart';

import 'fake_bridge_transport.dart';

void main() {
  late FakeBridgeTransport transport;
  late HaStatesStore store;
  late HaBridge bridge;

  setUp(() async {
    transport = FakeBridgeTransport();
    store = HaStatesStore();
    bridge = await testBridge(transport, store);
  });

  tearDown(() {
    bridge.detach();
    store.dispose();
  });

  test('no answer emits no entities; snapshot emits current conditions',
      () async {
    final adapter = HaWeatherAdapter(store: store, bridge: bridge);
    final emissions = <int>[];
    final sub = adapter.currentStream.listen((e) => emissions.add(e.length));
    adapter.start();
    await pumpEventQueue();
    expect(emissions, isEmpty);

    transport.injectSnapshot([
      haState('weather.home', 'sunny', {
        'friendly_name': 'Home',
        'temperature': 20,
        'temperature_unit': '°C',
        'supported_features': 3,
      }),
    ]);
    await pumpEventQueue();
    expect(emissions, [1]);

    await sub.cancel();
    adapter.dispose();
  });

  test('forecast subscription delivers only delivered forecasts', () async {
    final adapter = HaWeatherAdapter(store: store, bridge: bridge);
    final forecasts = <String?>[];
    final sub = adapter.forecastStream.listen(forecasts.add);
    adapter.start();
    transport.injectSnapshot([
      haState('weather.home', 'sunny', {
        'friendly_name': 'Home',
        'temperature': 20,
        'temperature_unit': '°C',
        'supported_features': 3,
      }),
    ]);
    await adapter.checkNow(
      forecastEntityId: 'weather.home',
      forecastType: 'hourly',
    );
    final script = transport.scriptContaining('subscribe');
    expect(script, contains('weather/subscribe_forecast'));
    expect(script, contains('hourly'));
    final subId = transport.lastRequestId('subscribe');

    await pumpEventQueue();
    expect(forecasts, isEmpty);

    transport.subscriptionMessage(subId, {
      'forecast': [
        {'datetime': '2030-01-01T12:00:00', 'temperature': 21, 'condition': 'sunny'},
      ],
    });
    await pumpEventQueue();
    expect(forecasts.length, 1);
    expect(forecasts.last, contains('21'));

    await sub.cancel();
    adapter.dispose();
  });

  test('daily subscription is separate from hourly', () async {
    final adapter = HaWeatherAdapter(store: store, bridge: bridge);
    final daily = <String?>[];
    final sub = adapter.dailyForecastStream.listen(daily.add);
    adapter.start();
    transport.injectSnapshot([
      haState('weather.home', 'sunny', {'supported_features': 3}),
    ]);
    await adapter.checkNow(
      forecastEntityId: 'weather.home',
      forecastType: 'hourly',
      dailyForecastEntityId: 'weather.home',
    );
    expect(transport.countScripts('weather/subscribe_forecast'), 2);
    final dailyId = transport.lastRequestId('subscribe');
    transport.subscriptionMessage(dailyId, {
      'forecast': [
        {'datetime': '2030-06-01T12:00:00', 'temperature': 24, 'templow': 16},
      ],
    });
    await pumpEventQueue();
    expect(daily.single, contains('24'));

    await sub.cancel();
    adapter.dispose();
  });

  test('reconnect re-establishes forecast subscriptions', () async {
    final adapter = HaWeatherAdapter(store: store, bridge: bridge);
    adapter.start();
    transport.injectSnapshot([
      haState('weather.home', 'sunny', {'supported_features': 3}),
    ]);
    await adapter.checkNow(
      forecastEntityId: 'weather.home',
      forecastType: 'hourly',
    );
    expect(transport.countScripts('weather/subscribe_forecast'), 1);

    transport.injectMeta(connected: false);
    await pumpEventQueue();
    transport.injectSnapshot([
      haState('weather.home', 'sunny', {'supported_features': 3}),
    ]);
    await pumpEventQueue();
    expect(transport.countScripts('weather/subscribe_forecast'), 2);

    adapter.dispose();
  });

  test('weather controller keeps daily forecast for H/L', () {
    final controller = WeatherController();
    controller.setDailyForecast(
      '[{"datetime":"2030-06-01T12:00:00","temperature":24,"templow":16,"condition":"sunny"}]',
    );
    expect(controller.dailyForecast.length, 1);
    expect(controller.dailyForecast.first.temperature, 24);
  });
}
