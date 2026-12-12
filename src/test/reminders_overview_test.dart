import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/reminders_app.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/todo_data.dart';

TodoController _controller() {
  final controller = TodoController();
  controller.setLists([
    const TodoListEntity(
      entityId: 'todo.scheduled',
      name: 'Scheduled',
      incompleteCount: 2,
    ),
    const TodoListEntity(
      entityId: 'todo.groceries',
      name: 'Groceries',
      incompleteCount: 1,
    ),
  ]);
  controller.setItems([
    const TodoItem(
      listId: 'todo.scheduled',
      uid: '1',
      summary: 'Call the dentist',
      status: 'needs_action',
    ),
    const TodoItem(
      listId: 'todo.scheduled',
      uid: '3',
      summary: 'Take out recycling',
      status: 'completed',
    ),
    const TodoItem(
      listId: 'todo.groceries',
      uid: '4',
      summary: 'Milk',
      status: 'needs_action',
    ),
  ]);
  return controller;
}

void main() {
  testWidgets('overview shows only real lists with counts, tap opens list', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RemindersView(
            controller: _controller(),
            startAtOverview: true,
          ),
        ),
      ),
    );
    await tester.pump();
    // Both real lists, with their incomplete counts; no items yet.
    // Overview only: each list appears once, as a tile.
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Call the dentist'), findsNothing);
    expect(find.text('Milk'), findsNothing);
    // No invented list.
    expect(find.text('My Tasks'), findsNothing);
    // Open Groceries (the tile), then back to the overview
    // with the top-left back arrow.
    await tester.tap(find.text('Groceries').first);
    await tester.pump();
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Call the dentist'), findsNothing);
    await tester.tap(find.byTooltip('Back to lists'));
    await tester.pump();
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
  });

  testWidgets('add list opens the HA instructions, OK dismisses them', (
    tester,
  ) async {
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RemindersView(
            controller: controller,
            startAtOverview: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Add List'));
    await tester.pump();
    // The short steps, in HA's own UI — no list is invented here.
    expect(find.text('Create a list in Home Assistant'), findsOneWidget);
    expect(find.text('1. Tap Create Helper'), findsOneWidget);
    expect(find.text('2. Tap Local To-Do'), findsOneWidget);
    expect(find.text('3. Type a name'), findsOneWidget);
    expect(find.text('4. Tap Submit'), findsOneWidget);
    expect(find.text('Shopping'), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(find.text('Create a list in Home Assistant'), findsNothing);
    // No HA URL in this test (sample-data mode): the flow ends
    // at the instructions, and the lists are unchanged.
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
  });

  testWidgets('completed item is struck through and greyed in the list view', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.light.themeData,
        darkTheme: AppPalette.dark.themeData,
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: RemindersView(
            controller: _controller(),
            startAtOverview: false,
          ),
        ),
      ),
    );
    await tester.pump();
    final text = tester.widget<Text>(find.text('Take out recycling'));
    expect(text.style?.decoration, TextDecoration.lineThrough);
    // Roadmap 6: completed text is the palette text muted to
    // 54%, and open text is the palette text — no hardcoded
    // black54 / black.
    expect(
      text.style?.color,
      AppPalette.light.text.withValues(alpha: 0.54),
    );
    final open = tester.widget<Text>(find.text('Call the dentist'));
    expect(open.style?.decoration, isNull);
    expect(open.style?.color, AppPalette.light.text);
  });

  testWidgets('overview partitions 6 lists: first 4 tiles, rest rows, each once', (
    tester,
  ) async {
    final controller = TodoController();
    controller.setLists([
      for (final name in [
        'Scheduled',
        'Groceries',
        'My Tasks',
        'Wellness',
        'Shop',
        'Chores',
      ])
        TodoListEntity(
          entityId: 'todo.${name.toLowerCase().replaceAll(' ', '_')}',
          name: name,
          incompleteCount: 1,
        ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RemindersView(
            controller: controller,
            startAtOverview: true,
          ),
        ),
      ),
    );
    await tester.pump();
    // Each list appears once total, never duplicated.
    for (final name in [
      'Scheduled',
      'Groceries',
      'My Tasks',
      'Wellness',
      'Shop',
      'Chores',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    // First 4 are tiles, 5th onwards are rows.
    expect(find.byKey(const ValueKey('tile-todo.scheduled')), findsOneWidget);
    expect(find.byKey(const ValueKey('tile-todo.groceries')), findsOneWidget);
    expect(find.byKey(const ValueKey('tile-todo.my_tasks')), findsOneWidget);
    expect(find.byKey(const ValueKey('tile-todo.wellness')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-todo.shop')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-todo.chores')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-todo.scheduled')), findsNothing);
    expect(find.byKey(const ValueKey('tile-todo.shop')), findsNothing);
  });

  testWidgets('app opens in the default list every time, back goes to lists', (
    tester,
  ) async {
    final controller = _controller();
    // Stored default is Groceries: the app opens in
    // Groceries, not in the first list, not in the overview.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RemindersView(
            controller: controller,
            defaultListId: 'todo.groceries',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Call the dentist'), findsNothing);
    expect(find.text('Groceries'), findsOneWidget);
    // Back arrow returns to the lists view.
    await tester.tap(find.byTooltip('Back to lists'));
    await tester.pump();
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    // Tap another list in-session, then open the app
    // again (a fresh widget instance): it starts in the
    // default list again, not in the last-tapped list.
    // Closing the app removes the widget from the tree
    // (like going Home in the real app), so pump a
    // placeholder first to dispose the old state.
    await tester.tap(find.text('Scheduled'));
    await tester.pump();
    expect(find.text('Call the dentist'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox())),
    );
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RemindersView(
            controller: controller,
            defaultListId: 'todo.groceries',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Milk'), findsOneWidget);
  });

  testWidgets('default list falls back to first for null and stale ids', (
    tester,
  ) async {
    // Null stored id: first list.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RemindersView(controller: _controller())),
      ),
    );
    await tester.pump();
    expect(find.text('Call the dentist'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    // Stale stored id: also first list, never a crash.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RemindersView(
            controller: _controller(),
            defaultListId: 'todo.missing',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Call the dentist'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    // Controller-level resolution, same rule.
    final controller = _controller();
    expect(controller.defaultList(null)?.name, 'Scheduled');
    expect(controller.defaultList('todo.groceries')?.name, 'Groceries');
    expect(controller.defaultList('todo.missing')?.name, 'Scheduled');
  });
}
