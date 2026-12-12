import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/todo_data.dart';

void main() {
  test('todo list state is the incomplete count, unknown is null', () {
    final lists = parseTodoLists(
      '[{"entity_id":"todo.chores","state":"3","attributes":{"friendly_name":"Chores"}},'
      '{"entity_id":"todo.unknown","state":"unknown","attributes":{}}]',
    );
    expect(lists.first.incompleteCount, 3);
    expect(lists.last.incompleteCount, isNull);
    expect(parseTodoLists('[{"entity_id":"light.x","state":"on"}]'), isEmpty);
  });

  test('parseTodoItems accepts needs_action and completed only', () {
    final items = parseTodoItems(
      '[{"list":"todo.chores","uid":"u1","summary":"Mop","status":"needs_action"},'
      '{"list":"todo.chores","uid":"u2","summary":"Done","status":"completed"},'
      '{"list":"todo.chores","uid":"u3","summary":"Bad","status":"other"}]',
    );
    expect(items.map((i) => i.summary), ['Mop', 'Done']);
    expect(orderItems(items).first.summary, 'Mop');
  });

  test('controls use uid and status, add validates input', () {
    final item = TodoItem(
      listId: 'todo.chores',
      uid: 'u1',
      summary: 'Mop',
      status: 'needs_action',
    );
    expect(toggleControl(item)!.status, 'completed');
    expect(removeControl(item)!.service, 'remove_item');
    expect(addControl('todo.chores', '  New  ')!.item, 'New');
    expect(addControl('todo.chores', '   '), isNull);
    expect(toggleControl(item.copyWith())!.item, 'u1');
  });

  test('supported_features gates capabilities, unknown is capable', () {
    final lists = parseTodoLists(
      '[{"entity_id":"todo.full","state":"1","attributes":'
      '{"friendly_name":"Full","supported_features":127}},'
      '{"entity_id":"todo.readonly","state":"0","attributes":'
      '{"friendly_name":"Read-only","supported_features":0}},'
      '{"entity_id":"todo.unknown","state":"0","attributes":'
      '{"friendly_name":"Unknown"}}]',
    );
    final full = lists.firstWhere((l) => l.entityId == 'todo.full');
    expect(full.canCreate, isTrue);
    expect(full.canUpdate, isTrue);
    expect(full.canSetDueDate, isTrue);
    expect(full.canSetDescription, isTrue);
    final readonly =
        lists.firstWhere((l) => l.entityId == 'todo.readonly');
    expect(readonly.canCreate, isFalse);
    expect(readonly.canUpdate, isFalse);
    expect(readonly.canSetDueDate, isFalse);
    final unknown =
        lists.firstWhere((l) => l.entityId == 'todo.unknown');
    expect(unknown.supportedFeatures, isNull);
    expect(unknown.canCreate, isTrue);
  });

  test('add and update controls carry due date, description, rename', () {
    final add = addControl(
      'todo.chores',
      'Mop',
      dueDate: '2026-11-15',
      description: 'Kitchen floor',
    )!;
    expect(add.service, 'add_item');
    expect(add.dueDate, '2026-11-15');
    expect(add.description, 'Kitchen floor');
    final item = TodoItem(
      listId: 'todo.chores',
      uid: 'u1',
      summary: 'Mop',
      status: 'needs_action',
      due: '2026-11-10',
      description: 'Old note',
    );
    final update = updateControl(
      item,
      rename: 'Mop the floor',
      dueDate: '2026-11-16',
      clearDescription: true,
    )!;
    expect(update.service, 'update_item');
    expect(update.rename, 'Mop the floor');
    expect(update.dueDate, '2026-11-16');
    expect(update.clearDescription, isTrue);
    expect(updateControl(item), isNull);
    expect(
      removeCompletedControl('todo.chores')!.service,
      'remove_completed_items',
    );
    expect(removeCompletedControl('light.x'), isNull);
  });

  test('controller toggles optimistically and selects first list', () {
    final controller = TodoController();
    controller.setLists([
      const TodoListEntity(
        entityId: 'todo.chores',
        name: 'Chores',
        incompleteCount: 1,
      ),
    ]);
    controller.setItems([
      const TodoItem(
        listId: 'todo.chores',
        uid: 'u1',
        summary: 'Mop',
        status: 'needs_action',
      ),
    ]);
    expect(controller.available, isTrue);
    controller.toggleItem(controller.selectedItems.first);
    expect(controller.selectedItems.first.isCompleted, isTrue);
  });
}
