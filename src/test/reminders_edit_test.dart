import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/reminders_app.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/todo_data.dart';

const _list = TodoListEntity(
  entityId: 'todo.chores',
  name: 'Chores',
  incompleteCount: 1,
);

const _item = TodoItem(
  listId: 'todo.chores',
  uid: 'u1',
  summary: 'Mop',
  status: 'needs_action',
  due: '2026-11-10',
  description: 'Kitchen floor',
);

TodoController _controller({TodoListEntity list = _list}) {
  final controller = TodoController();
  controller.setLists([list]);
  controller.setItems([_item]);
  return controller;
}

void main() {
  test('edit applies optimistically and sends rename, due, description', () {
    final controller = _controller();
    final controls = <TodoControl>[];
    controller.onControl = controls.add;
    expect(
      controller.editItem(
        _item,
        rename: 'Mop the floor',
        dueDate: '2026-11-16',
        description: 'Kitchen and hall',
      ),
      isTrue,
    );
    final edited = controller.selectedItems.first;
    expect(edited.summary, 'Mop the floor');
    expect(edited.due, '2026-11-16');
    expect(edited.description, 'Kitchen and hall');
    expect(controls.length, 1);
    expect(controls.first.service, 'update_item');
    expect(controls.first.rename, 'Mop the floor');
    controller.dispose();
  });

  test('edit clears due and description when asked', () {
    final controller = _controller();
    expect(
      controller.editItem(_item, clearDue: true, clearDescription: true),
      isTrue,
    );
    final edited = controller.selectedItems.first;
    expect(edited.due, isNull);
    expect(edited.description, isNull);
    controller.dispose();
  });

  test('edit is refused when the list does not support updating', () {
    const readonly = TodoListEntity(
      entityId: 'todo.chores',
      name: 'Chores',
      incompleteCount: 1,
      supportedFeatures: 0,
    );
    final controller = _controller(list: readonly);
    var fired = false;
    controller.onControl = (_) => fired = true;
    expect(controller.editItem(_item, rename: 'Other'), isFalse);
    expect(controller.addItem('New'), isFalse);
    expect(fired, isFalse);
    controller.dispose();
  });

  test('add sends due date and description only when supported', () {
    final controller = _controller();
    final controls = <TodoControl>[];
    controller.onControl = controls.add;
    expect(
      controller.addItem(
        'Scrub',
        dueDate: '2026-11-15',
        description: 'Bathroom',
      ),
      isTrue,
    );
    expect(controls.first.service, 'add_item');
    expect(controls.first.dueDate, '2026-11-15');
    expect(controls.first.description, 'Bathroom');
    controller.dispose();
  });

  test('a satisfying snapshot clears the pending change', () {
    final controller = _controller();
    var controls = 0;
    controller.onControl = (_) => controls++;
    controller.toggleItem(_item);
    expect(controls, 1);
    controller.setItems([
      _item.copyWith(status: 'completed'),
    ]);
    expect(controller.errorMessage, isNull);
    controller.dispose();
  });

  test('toggle retries, then reports when HA never confirms', () {
    fakeAsync((async) {
      final controller = _controller();
      controller.retryDelay = const Duration(seconds: 3);
      var controls = 0;
      controller.onControl = (_) => controls++;
      controller.onRefreshRequest = () {};
      controller.toggleItem(_item);
      expect(controls, 1);
      // Fresh snapshots keep showing the old status: the
      // change never landed in HA.
      for (var i = 0; i < 2; i++) {
        controller.setItems([_item]);
        async.elapse(const Duration(seconds: 3));
      }
      expect(controls, 3);
      controller.setItems([_item]);
      async.elapse(const Duration(seconds: 3));
      expect(controls, 3);
      expect(controller.errorMessage, isNotNull);
      controller.dispose();
    });
  });

  testWidgets('3-line menu hides completed and clears them', (
    tester,
  ) async {
    final controller = TodoController();
    controller.setLists([_list]);
    controller.setItems([
      _item,
      const TodoItem(
        listId: 'todo.chores',
        uid: 'u2',
        summary: 'Done thing',
        status: 'completed',
      ),
    ]);
    final controls = <TodoControl>[];
    controller.onControl = controls.add;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: RemindersView(controller: controller))),
    );
    await tester.pump();
    // No big switch or button in the list itself.
    expect(find.text('Hide completed'), findsNothing);
    expect(find.text('Clear completed'), findsNothing);
    expect(find.text('Done thing'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.text('Hide completed'), findsOneWidget);
    expect(find.text('Clear completed'), findsOneWidget);
    await tester.tap(find.text('Hide completed'));
    await tester.pumpAndSettle();
    expect(find.text('Done thing'), findsNothing);
    expect(find.text('Mop'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear completed'));
    await tester.pumpAndSettle();
    expect(
      controls.any((c) => c.service == 'remove_completed_items'),
      isTrue,
    );
    controller.dispose();
  });
}
