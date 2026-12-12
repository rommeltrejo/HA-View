import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_states_store.dart';

import 'fake_bridge_transport.dart';

void main() {
  group('HaStatesStore', () {
    test('starts unanswered and disconnected', () {
      final store = HaStatesStore();
      expect(store.hasAnswered, isFalse);
      expect(store.connected, isFalse);
      expect(store.darkMode, isNull);
      expect(store.allStates, isEmpty);
      store.dispose();
    });

    test('snapshot answers, connects, and slices by domain', () {
      final store = HaStatesStore();
      store.applySnapshot([
        haState('light.kitchen', 'on'),
        haState('timer.eggs', 'idle'),
        haState('person.alex', 'home'),
      ], darkMode: true);

      expect(store.hasAnswered, isTrue);
      expect(store.connected, isTrue);
      expect(store.darkMode, isTrue);
      expect(
        store.statesWithPrefix('timer.').map((s) => s['entity_id']),
        ['timer.eggs'],
      );
      expect(
        store
            .statesForDomains({'light', 'person'})
            .map((s) => s['entity_id'])
            .toSet(),
        {'light.kitchen', 'person.alex'},
      );
      store.dispose();
    });

    test('state_changed upserts and removes', () {
      final store = HaStatesStore();
      store.applySnapshot([haState('light.kitchen', 'off')]);
      store.applyStateChanged('light.kitchen', haState('light.kitchen', 'on'));
      expect(store.state('light.kitchen')?['state'], 'on');

      store.applyStateChanged('light.kitchen', null);
      expect(store.state('light.kitchen'), isNull);
      store.dispose();
    });

    test('disconnect keeps last states; next snapshot replaces them', () {
      final store = HaStatesStore();
      store.applySnapshot([haState('light.kitchen', 'on')]);
      store.markDisconnected();
      expect(store.connected, isFalse);
      expect(store.hasAnswered, isTrue);
      expect(store.state('light.kitchen')?['state'], 'on');

      store.applySnapshot([haState('light.hall', 'off')]);
      expect(store.state('light.kitchen'), isNull);
      expect(store.state('light.hall')?['state'], 'off');
      expect(store.connected, isTrue);
      store.dispose();
    });

    test('changes fire on snapshot, delta, and meta change only', () async {
      final store = HaStatesStore();
      var changes = 0;
      final sub = store.changes.listen((_) => changes++);

      store.applySnapshot([haState('light.kitchen', 'on')]);
      store.applyStateChanged('light.kitchen', haState('light.kitchen', 'off'));
      store.applyMeta(connected: true, darkMode: null); // no change
      store.applyMeta(connected: false, darkMode: null);
      await pumpEventQueue();

      expect(changes, 3);
      await sub.cancel();
      store.dispose();
    });
  });
}
