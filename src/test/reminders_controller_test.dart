import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/todo_data.dart';

void main() {
  group('Reminders controller', () {
    test('hide-completed filters, order stays open first', () {
      final controller = TodoController();
      controller.setLists([
        const TodoListEntity(
          entityId: 'todo.shopping',
          name: 'Shopping',
          incompleteCount: 1,
        ),
      ]);
      controller.setItems([
        const TodoItem(
          listId: 'todo.shopping',
          uid: '1',
          summary: 'Milk',
          status: 'needs_action',
          description: 'Whole, 1 litre',
        ),
        const TodoItem(
          listId: 'todo.shopping',
          uid: '2',
          summary: 'Bread',
          status: 'completed',
        ),
      ]);
      expect(controller.selectedItems.length, 2);
      expect(controller.selectedItems.first.description, 'Whole, 1 litre');
      controller.setHideCompleted(true);
      expect(controller.selectedItems.length, 1);
      expect(controller.selectedItems.first.summary, 'Milk');
    });
  });
}
