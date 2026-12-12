import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/reminders_app.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/todo_data.dart';

void main() {
  testWidgets('completed reminder text carries lineThrough (guards the Roadmap 2 light-card restyle)', (tester) async {
    final controller = TodoController();
    controller.setLists([
      const TodoListEntity(entityId: 'todo.scheduled', name: 'Scheduled', incompleteCount: 1),
    ]);
    controller.setItems([
      const TodoItem(listId: 'todo.scheduled', uid: '1', summary: 'Done thing', status: 'completed'),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.light.themeData,
        darkTheme: AppPalette.dark.themeData,
        themeMode: ThemeMode.light,
        home: Scaffold(body: RemindersView(controller: controller)),
      ),
    );
    await tester.pump();
    // The app opens in the default (only) list, so the
    // completed item is already in view — no tile tap.
    final text = tester.widget<Text>(find.text('Done thing'));
    expect(text.style?.decoration, TextDecoration.lineThrough);
    // Roadmap 6: completed text is the palette text muted to
    // 54%, not a hardcoded black54.
    expect(
      text.style?.color,
      AppPalette.light.text.withValues(alpha: 0.54),
    );
  });
}
