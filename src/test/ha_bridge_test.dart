import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_bridge.dart';
import 'package:ha_view/services/ha_states_store.dart';

import 'fake_bridge_transport.dart';

void main() {
  group('HaBridge', () {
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

    test('attach injects the bridge script', () {
      expect(transport.scripts, contains('// test bridge script'));
    });

    test('snapshot and state_changed messages feed the store', () async {
      transport.injectSnapshot([
        haState('light.kitchen', 'off'),
      ], darkMode: true);
      await pumpEventQueue();
      expect(store.hasAnswered, isTrue);
      expect(store.darkMode, isTrue);
      expect(store.state('light.kitchen')?['state'], 'off');

      transport.injectStateChanged(
        'light.kitchen',
        haState('light.kitchen', 'on'),
      );
      await pumpEventQueue();
      expect(store.state('light.kitchen')?['state'], 'on');
    });

    test('meta messages flip connection and dark mode', () async {
      transport.injectMeta(connected: true, darkMode: false);
      await pumpEventQueue();
      expect(store.connected, isTrue);
      expect(store.darkMode, isFalse);

      transport.injectMeta(connected: false, darkMode: null);
      await pumpEventQueue();
      expect(store.connected, isFalse);
      expect(store.darkMode, isNull);
    });

    test('request correlates responses by id, out of order', () async {
      final first = bridge.request({'type': 'one'});
      final second = bridge.request({'type': 'two'});
      final firstId = transport.lastRequestId('request');
      // lastRequestId is the second call; the first is one less.
      transport.respond(firstId, 'second-result');
      transport.respond(firstId - 1, 'first-result');

      expect(await first, 'first-result');
      expect(await second, 'second-result');
    });

    test('request error completes with HaBridgeException', () async {
      final future = bridge.request({'type': 'todo/item/list'});
      transport.failLast('request', 'not_connected');
      await expectLater(future, throwsA(isA<HaBridgeException>()));
    });

    test('request times out', () async {
      final fast = HaBridge(
        store: store,
        transport: transport,
        scriptLoader: () async => '// test bridge script',
        requestTimeout: const Duration(milliseconds: 50),
      );
      await fast.attach();
      await expectLater(
        fast.request({'type': 'never'}),
        throwsA(isA<HaBridgeException>()),
      );
      fast.detach();
    });

    test('callService script carries domain, service, data, target',
        () async {
      final call = bridge.callService(
        'timer',
        'start',
        data: {'duration': '0:05:00'},
        target: {'entity_id': 'timer.eggs'},
      );
      final script = transport.scriptContaining('callService');
      expect(script, contains('"timer"'));
      expect(script, contains('"start"'));
      expect(script, contains('duration'));
      expect(script, contains('timer.eggs'));
      transport.respondLast('callService', null);
      await call;
    });

    test('subscribe routes messages and unsubscribes on cancel', () async {
      final messages = <dynamic>[];
      final sub = bridge
          .subscribe({'type': 'weather/subscribe_forecast'})
          .listen(messages.add);
      final id = transport.lastRequestId('subscribe');

      transport.subscriptionMessage(id, {
        'forecast': [1, 2],
      });
      await pumpEventQueue();
      expect(messages, [
        {
          'forecast': [1, 2],
        },
      ]);

      await sub.cancel();
      await pumpEventQueue();
      expect(transport.scriptContaining('unsubscribe($id)'), isNotEmpty);
    });

    test('subscription_error surfaces as a stream error', () async {
      final errors = <Object>[];
      final sub = bridge
          .subscribe({'type': 'weather/subscribe_forecast'})
          .listen((_) {}, onError: errors.add);
      transport.subscriptionError(
        transport.lastRequestId('subscribe'),
        'not_connected',
      );
      await pumpEventQueue();
      expect(errors.single, isA<HaBridgeException>());
      await sub.cancel();
    });

    test('fetchSnapshot returns the data URL, null on failure', () async {
      final ok = bridge.fetchSnapshot('/api/camera_proxy/camera.door');
      transport.respondLast('snapshot', 'data:image/jpeg;base64,AAAA');
      expect(await ok, 'data:image/jpeg;base64,AAAA');

      final bad = bridge.fetchSnapshot('/api/camera_proxy/camera.door');
      transport.failLast('snapshot', 'not_connected');
      expect(await bad, isNull);
    });

    test('detach fails pending requests and disconnects the store', () async {
      transport.injectSnapshot([]);
      final pending = bridge.request({'type': 'hangs'});
      bridge.detach();
      await expectLater(pending, throwsA(isA<HaBridgeException>()));
      expect(store.connected, isFalse);
    });
  });
}
