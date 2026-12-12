import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_auth_adapter.dart';
import 'package:ha_view/services/ha_bridge.dart';
import 'package:ha_view/services/ha_camera_adapter.dart';
import 'package:ha_view/services/ha_context_adapter.dart';
import 'package:ha_view/services/ha_entity_adapter.dart';
import 'package:ha_view/services/ha_media_adapter.dart';
import 'package:ha_view/services/ha_modular_adapter.dart';
import 'package:ha_view/services/ha_states_store.dart';
import 'package:ha_view/services/ha_theme_adapter.dart';
import 'package:ha_view/services/ha_timer_adapter.dart';
import 'package:ha_view/services/media_data.dart';
import 'package:ha_view/services/home_modular_data.dart';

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

  group('HaTimerAdapter (store adapter)', () {
    test('no answer emits nothing; snapshot emits parsed timers', () async {
      final adapter = HaTimerAdapter(store: store, bridge: bridge);
      final emissions = <int>[];
      final sub = adapter.stream.listen((t) => emissions.add(t.length));
      adapter.start();
      await pumpEventQueue();
      expect(emissions, isEmpty);

      transport.injectSnapshot([
        haState('timer.eggs', 'active', {
          'friendly_name': 'Eggs',
          'duration': '0:05:00',
          'remaining': '0:04:00',
          'finishes_at': '2030-01-01T00:05:00+00:00',
        }),
        haState('light.kitchen', 'on'),
      ]);
      await pumpEventQueue();
      expect(emissions, [1]);

      transport.injectStateChanged('timer.eggs', haState('timer.eggs', 'idle'));
      await pumpEventQueue();
      expect(emissions, [1, 1]);

      await sub.cancel();
      adapter.dispose();
    });

    test('disconnect keeps last timers, emits nothing new', () async {
      final adapter = HaTimerAdapter(store: store, bridge: bridge);
      final emissions = <int>[];
      final sub = adapter.stream.listen((t) => emissions.add(t.length));
      adapter.start();
      transport.injectSnapshot([haState('timer.eggs', 'idle')]);
      await pumpEventQueue();
      transport.injectMeta(connected: false);
      await pumpEventQueue();
      expect(emissions, [1]);
      await sub.cancel();
      adapter.dispose();
    });

    test('control and startTimer call services through the bridge', () async {
      final adapter = HaTimerAdapter(store: store, bridge: bridge);
      final pause = adapter.control('pause', 'timer.eggs');
      var script = transport.scriptContaining('callService');
      expect(script, contains('"timer"'));
      expect(script, contains('"pause"'));
      expect(script, contains('timer.eggs'));
      transport.respondLast('callService', null);
      await pause;

      final start = adapter.startTimer('timer.eggs', 300);
      script = transport.scriptContaining('callService');
      expect(script, contains('"start"'));
      expect(script, contains('0:05:00'));
      transport.respondLast('callService', null);
      await start;
      adapter.dispose();
    });
  });

  group('HaMediaAdapter (store adapter)', () {
    test('slice parses media players; seek control carries position',
        () async {
      final adapter = HaMediaAdapter(store: store, bridge: bridge);
      final emissions = <int>[];
      final sub = adapter.stream.listen((p) => emissions.add(p.length));
      adapter.start();
      transport.injectSnapshot([
        haState('media_player.living_room', 'playing', {
          'friendly_name': 'Living Room',
          'media_title': 'Song',
          'media_duration': 300,
          'media_position': 30,
        }),
      ]);
      await pumpEventQueue();
      expect(emissions, [1]);

      final seek = adapter.control(
        const MediaControl(
          service: 'media_seek',
          entityId: 'media_player.living_room',
          seekPosition: 150,
        ),
      );
      final script = transport.scriptContaining('callService');
      expect(script, contains('media_seek'));
      expect(script, contains('seek_position'));
      expect(script, contains('150'));
      transport.respondLast('callService', null);
      await seek;

      await sub.cancel();
      adapter.dispose();
    });
  });

  group('HaModularAdapter (store adapter)', () {
    test('no answer emits nothing; a real empty answer emits once', () async {
      final adapter = HaModularAdapter(store: store, bridge: bridge);
      var emissions = 0;
      final sub = adapter.stream.listen((_) => emissions++);
      adapter.start();
      await pumpEventQueue();
      expect(emissions, 0);

      transport.injectSnapshot([]);
      await pumpEventQueue();
      expect(emissions, 1);

      await sub.cancel();
      adapter.dispose();
    });

    test('control sends temperature only for climate', () async {
      final adapter = HaModularAdapter(store: store, bridge: bridge);
      final climate = adapter.control(
        const ModularControl(
          domain: 'climate',
          service: 'set_temperature',
          entityId: 'climate.thermostat',
          temperature: 21.5,
        ),
      );
      var script = transport.scriptContaining('callService');
      expect(script, contains('temperature'));
      expect(script, contains('21.5'));
      transport.respondLast('callService', null);
      await climate;

      final light = adapter.control(
        const ModularControl(
          domain: 'light',
          service: 'turn_on',
          entityId: 'light.kitchen',
        ),
      );
      script = transport.scriptContaining('callService');
      expect(script, isNot(contains('temperature')));
      transport.respondLast('callService', null);
      await light;
      adapter.dispose();
    });
  });

  group('HaEntityAdapter (store adapter)', () {
    test('slice carries person/device_tracker/binary_sensor raw states',
        () async {
      final adapter = HaEntityAdapter(store: store);
      final emissions = <List<Map<String, dynamic>>>[];
      final sub = adapter.stream.listen(emissions.add);
      adapter.start();
      transport.injectSnapshot([
        haState('person.alex', 'home', {'friendly_name': 'Alex'}),
        haState('binary_sensor.door', 'off', {'device_class': 'door'}),
        haState('light.kitchen', 'on'),
      ]);
      await pumpEventQueue();
      expect(emissions.single.map((s) => s['entity_id']).toSet(), {
        'person.alex',
        'binary_sensor.door',
      });
      expect(
        emissions.single.first['last_changed'],
        '2030-01-01T00:00:00+00:00',
      );
      await sub.cancel();
      adapter.dispose();
    });
  });

  group('HaCameraAdapter (store adapter)', () {
    test('slice parses cameras; snapshots off by default', () async {
      final adapter = HaCameraAdapter(store: store, bridge: bridge);
      final emissions = <int>[];
      final sub = adapter.stream.listen((c) => emissions.add(c.length));
      adapter.start();
      transport.injectSnapshot([
        haState('camera.door', 'idle', {
          'friendly_name': 'Door',
          'entity_picture': '/api/camera_proxy/camera.door?token=x',
        }),
      ]);
      await pumpEventQueue();
      expect(emissions, [1]);
      expect(transport.countScripts('snapshot'), 0);
      await sub.cancel();
      adapter.dispose();
    });

    test('enabled snapshots fetch once per interval per camera', () async {
      final adapter = HaCameraAdapter(store: store, bridge: bridge);
      final thumbs = <Map<String, dynamic>>[];
      final sub = adapter.snapshotStream.listen(
        (m) => thumbs.add(m.map((k, v) => MapEntry(k, v.length))),
      );
      adapter.start();
      adapter.setSnapshotTargets({
        'camera.door': '/api/camera_proxy/camera.door?token=x',
      });
      adapter.snapshotsEnabled = true;

      final kick = adapter.kickSnapshots();
      expect(transport.countScripts('__haViewBridge.snapshot'), 1);
      final jpeg = base64Encode([0xFF, 0xD8, 0xFF, 0xD9]);
      transport.respondLast('snapshot', 'data:image/jpeg;base64,$jpeg');
      await kick;
      await pumpEventQueue();
      expect(thumbs.single.keys, ['camera.door']);

      // Throttled: a second kick inside the interval fetches nothing.
      await adapter.kickSnapshots();
      expect(transport.countScripts('__haViewBridge.snapshot'), 1);

      await sub.cancel();
      adapter.dispose();
    });
  });

  group('HaAuthAdapter (store adapter)', () {
    test('emits only when the authenticated state changes', () async {
      final adapter = HaAuthAdapter(store: store);
      final emissions = <bool>[];
      final sub = adapter.stream.listen(emissions.add);
      adapter.start();
      await pumpEventQueue();
      expect(emissions, [false]);

      transport.injectSnapshot([]);
      await pumpEventQueue();
      expect(emissions, [false, true]);

      transport.injectMeta(connected: true); // unchanged
      await pumpEventQueue();
      expect(emissions, [false, true]);

      transport.injectMeta(connected: false);
      await pumpEventQueue();
      expect(emissions, [false, true, false]);

      await sub.cancel();
      adapter.dispose();
    });
  });

  group('HaThemeAdapter (store adapter)', () {
    test('emits HA mode changes including to null', () async {
      final adapter = HaThemeAdapter(store: store, bridge: bridge);
      final emissions = <bool?>[];
      final sub = adapter.stream.listen(emissions.add);
      adapter.start();
      await pumpEventQueue();
      expect(emissions, [null]);

      transport.injectSnapshot([], darkMode: true);
      await pumpEventQueue();
      expect(emissions, [null, true]);

      transport.injectMeta(connected: false, darkMode: null);
      await pumpEventQueue();
      expect(emissions, [null, true, null]);

      await sub.cancel();
      adapter.dispose();
    });

    test('pushTheme calls frontend.set_theme with the default theme',
        () async {
      final adapter = HaThemeAdapter(store: store, bridge: bridge);
      final push = adapter.pushTheme(dark: true);
      final script = transport.scriptContaining('callService');
      expect(script, contains('frontend'));
      expect(script, contains('set_theme'));
      expect(script, contains('dark'));
      transport.respondLast('callService', null);
      await push;
      adapter.dispose();
    });
  });

  group('HaContextAdapter (store adapter)', () {
    test('sample reads policy ids from the store', () async {
      var ids = ['person.alex', 'binary_sensor.door'];
      final adapter = HaContextAdapter(store: store, idsProvider: () => ids);
      final emissions = <Map<String, String>>[];
      final sub = adapter.stream.listen(emissions.add);
      adapter.start();
      transport.injectSnapshot([
        haState('person.alex', 'home'),
        haState('binary_sensor.door', 'on'),
        haState('light.kitchen', 'on'),
      ]);
      await pumpEventQueue();
      expect(emissions.last, {
        'person.alex': 'home',
        'binary_sensor.door': 'on',
      });

      ids = ['person.alex'];
      expect(await adapter.checkNow(), {'person.alex': 'home'});

      await sub.cancel();
      adapter.dispose();
    });

    test('a disconnected store yields an empty sample, not a stale one',
        () async {
      final adapter = HaContextAdapter(
        store: store,
        idsProvider: () => ['person.alex'],
      );
      final emissions = <Map<String, String>>[];
      final sub = adapter.stream.listen(emissions.add);
      adapter.start();
      transport.injectSnapshot([haState('person.alex', 'home')]);
      await pumpEventQueue();
      expect(emissions.last, {'person.alex': 'home'});

      transport.injectMeta(connected: false);
      await pumpEventQueue();
      expect(emissions.last, isEmpty);

      await sub.cancel();
      adapter.dispose();
    });
  });
}
