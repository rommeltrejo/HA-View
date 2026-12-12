import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_bridge.dart';
import 'package:ha_view/services/ha_states_store.dart';
import 'package:ha_view/services/ha_todo_adapter.dart';
import 'package:ha_view/services/todo_data.dart';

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

  Future<HaTodoAdapter> startedPoller({
    required List<int> listEmissions,
    required List<List<TodoItem>> itemEmissions,
  }) async {
    final adapter = HaTodoAdapter(store: store, bridge: bridge);
    adapter.listsStream.listen((l) => listEmissions.add(l.length));
    adapter.itemsStream.listen(itemEmissions.add);
    adapter.start();
    transport.injectSnapshot([
      haState('todo.groceries', '3', {
        'friendly_name': 'Groceries',
        'supported_features': 15,
      }),
    ]);
    await pumpEventQueue();
    return adapter;
  }

  test('lists from store; items via todo/item/list', () async {
    final listEmissions = <int>[];
    final itemEmissions = <List<TodoItem>>[];
    final adapter = await startedPoller(
      listEmissions: listEmissions,
      itemEmissions: itemEmissions,
    );
    expect(listEmissions, [1]);

    transport.respondLast('request', {
      'items': [
        {
          'uid': 'u1',
          'summary': 'Milk',
          'status': 'needs_action',
          'due': '2030-01-02',
          'description': '',
        },
        {'uid': 'u2', 'summary': 'Eggs', 'status': 'completed'},
      ],
    });
    await pumpEventQueue();
    expect(itemEmissions.last.map((i) => i.summary), ['Milk', 'Eggs']);
    expect(itemEmissions.last.first.due, '2030-01-02');

    adapter.dispose();
  });

  test('item/list failure falls back to get_items response shapes', () async {
    final listEmissions = <int>[];
    final itemEmissions = <List<TodoItem>>[];
    final adapter = await startedPoller(
      listEmissions: listEmissions,
      itemEmissions: itemEmissions,
    );

    transport.failLast('request', 'unknown_command');
    await pumpEventQueue();
    transport.respondLast('callService', {
      'response': {
        'todo.groceries': {
          'items': [
            {'uid': 'u1', 'summary': 'Bread', 'status': 'needs_action'},
          ],
        },
      },
    });
    await pumpEventQueue();
    expect(itemEmissions.last.map((i) => i.summary), ['Bread']);

    adapter.dispose();
  });

  test('total fetch failure keeps last good items', () async {
    final listEmissions = <int>[];
    final itemEmissions = <List<TodoItem>>[];
    final adapter = await startedPoller(
      listEmissions: listEmissions,
      itemEmissions: itemEmissions,
    );
    transport.respondLast('request', {
      'items': [
        {'uid': 'u1', 'summary': 'Milk', 'status': 'needs_action'},
      ],
    });
    await pumpEventQueue();
    expect(itemEmissions.length, 1);

    final refresh = adapter.checkNow();
    await pumpEventQueue();
    transport.failLast('request', 'not_connected');
    await pumpEventQueue();
    transport.failLast('callService', 'not_connected');
    await refresh;
    await pumpEventQueue();
    expect(itemEmissions.length, 1);

    adapter.dispose();
  });

  test('control add encodes due date and description, then refetches',
      () async {
    final listEmissions = <int>[];
    final itemEmissions = <List<TodoItem>>[];
    final adapter = await startedPoller(
      listEmissions: listEmissions,
      itemEmissions: itemEmissions,
    );
    transport.respondLast('request', {'items': const []});
    await pumpEventQueue();

    final control = adapter.control(
      const TodoControl(
        service: 'add_item',
        entityId: 'todo.groceries',
        item: 'Cheese "aged"',
        dueDate: '2030-01-03',
        description: 'Sharp',
      ),
    );
    final script = transport.scriptContaining('callService');
    expect(script, contains('add_item'));
    expect(script, contains('due_date'));
    expect(script, contains('2030-01-03'));
    expect(script, contains('Sharp'));
    transport.respondLast('callService', null);
    await pumpEventQueue();
    // Refetch after control.
    transport.respondLast('request', {
      'items': [
        {'uid': 'u9', 'summary': 'Cheese "aged"', 'status': 'needs_action'},
      ],
    });
    await control;
    await pumpEventQueue();
    expect(itemEmissions.last.map((i) => i.summary), ['Cheese "aged"']);

    adapter.dispose();
  });

  test('control update encodes rename and clears due as null', () async {
    final listEmissions = <int>[];
    final itemEmissions = <List<TodoItem>>[];
    final adapter = await startedPoller(
      listEmissions: listEmissions,
      itemEmissions: itemEmissions,
    );
    transport.respondLast('request', {'items': const []});
    await pumpEventQueue();

    final control = adapter.control(
      const TodoControl(
        service: 'update_item',
        entityId: 'todo.groceries',
        item: 'u1',
        rename: 'Oat milk',
        clearDue: true,
      ),
    );
    final script = transport.scriptContaining('callService');
    expect(script, contains('update_item'));
    expect(script, contains('Oat milk'));
    expect(script, contains('due_date'));
    expect(script, contains('null'));
    transport.respondLast('callService', null);
    await pumpEventQueue();
    transport.respondLast('request', {'items': const []});
    await control;

    adapter.dispose();
  });
}
