import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_bridge.dart';
import 'package:ha_view/services/ha_calendar_adapter.dart';
import 'package:ha_view/services/ha_camera_adapter.dart';
import 'package:ha_view/services/ha_entity_adapter.dart';
import 'package:ha_view/services/ha_media_adapter.dart';
import 'package:ha_view/services/ha_states_store.dart';
import 'package:ha_view/services/ha_timer_adapter.dart';
import 'package:ha_view/services/ha_todo_adapter.dart';
import 'package:ha_view/services/ha_weather_adapter.dart';

import 'fake_bridge_transport.dart';

/// Wait-for-data across every store adapter: before HA's first
/// snapshot, nothing emits (faces show loading, never "none
/// found"); a real empty snapshot emits empty exactly once.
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

  test('timer: no answer emits nothing, [] emits empty', () async {
    final adapter = HaTimerAdapter(store: store, bridge: bridge);
    final emissions = <int>[];
    final sub = adapter.stream.listen((t) => emissions.add(t.length));
    adapter.start();
    await pumpEventQueue();
    expect(emissions, isEmpty);
    transport.injectSnapshot([]);
    await pumpEventQueue();
    expect(emissions, [0]);
    await sub.cancel();
    adapter.dispose();
  });

  test('media: no answer emits nothing', () async {
    final adapter = HaMediaAdapter(store: store, bridge: bridge);
    final emissions = <int>[];
    final sub = adapter.stream.listen((p) => emissions.add(p.length));
    adapter.start();
    await pumpEventQueue();
    expect(emissions, isEmpty);
    transport.injectSnapshot([]);
    await pumpEventQueue();
    expect(emissions, [0]);
    await sub.cancel();
    adapter.dispose();
  });

  test('camera: no answer emits nothing, [] emits empty', () async {
    final adapter = HaCameraAdapter(store: store, bridge: bridge);
    final emissions = <int>[];
    final sub = adapter.stream.listen((c) => emissions.add(c.length));
    adapter.start();
    await pumpEventQueue();
    expect(emissions, isEmpty);
    transport.injectSnapshot([]);
    await pumpEventQueue();
    expect(emissions, [0]);
    await sub.cancel();
    adapter.dispose();
  });

  test('entity: no answer emits nothing', () async {
    final adapter = HaEntityAdapter(store: store);
    final emissions = <int>[];
    final sub = adapter.stream.listen((s) => emissions.add(s.length));
    adapter.start();
    await pumpEventQueue();
    expect(emissions, isEmpty);
    transport.injectSnapshot([]);
    await pumpEventQueue();
    expect(emissions, [0]);
    await sub.cancel();
    adapter.dispose();
  });

  test('weather: no answer emits no entities', () async {
    final adapter = HaWeatherAdapter(store: store, bridge: bridge);
    final emissions = <int>[];
    final sub = adapter.currentStream.listen((e) => emissions.add(e.length));
    adapter.start();
    await pumpEventQueue();
    expect(emissions, isEmpty);
    transport.injectSnapshot([]);
    await pumpEventQueue();
    expect(emissions, [0]);
    await sub.cancel();
    adapter.dispose();
  });

  test('todo: no answer emits no lists', () async {
    final adapter = HaTodoAdapter(store: store, bridge: bridge);
    final emissions = <int>[];
    final sub = adapter.listsStream.listen((l) => emissions.add(l.length));
    adapter.start();
    await pumpEventQueue();
    expect(emissions, isEmpty);
    transport.injectSnapshot([]);
    await pumpEventQueue();
    expect(emissions, [0]);
    await sub.cancel();
    adapter.dispose();
  });

  test('calendar: no answer emits no entities', () async {
    final adapter = HaCalendarAdapter(
      store: store,
      bridge: bridge,
      requestProvider: () => null,
    );
    final emissions = <int>[];
    final sub = adapter.entitiesStream.listen((e) => emissions.add(e.length));
    adapter.start();
    transport.failLast('callApi', 'not_connected');
    await pumpEventQueue();
    expect(emissions, isEmpty);
    transport.injectSnapshot([]);
    await pumpEventQueue();
    expect(emissions, [0]);
    await sub.cancel();
    adapter.dispose();
  });
}
