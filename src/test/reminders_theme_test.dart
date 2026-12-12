import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/reminders_face.dart';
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
      due: '2026-11-10',
      description: 'Annual checkup',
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
  group('Reminders theme', () {
    Future<void> pumpReminders(
      WidgetTester tester,
      ThemeMode mode, {
      bool overview = false,
      bool glance = false,
    }) async {
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: glance
                ? RemindersFaceView(controller: _controller())
                : RemindersView(
                    controller: _controller(),
                    startAtOverview: overview,
                  ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    ThemeData themeSeen(WidgetTester tester, Type type) {
      final ctx = tester.element(find.byType(type));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    Color muted(AppPalette palette) =>
        palette.text.withValues(alpha: 0.54);

    testWidgets('list view is fully light in Light mode', (tester) async {
      await pumpReminders(tester, ThemeMode.light);
      const palette = AppPalette.light;
      expectFullPalette(themeSeen(tester, RemindersView), palette);
      // Primary and completed text follow the palette, not
      // hardcoded black / black54.
      final open = tester.widget<Text>(find.text('Call the dentist'));
      expect(open.style?.color, palette.text);
      final done = tester.widget<Text>(find.text('Take out recycling'));
      expect(done.style?.color, muted(palette));
      expect(done.style?.decoration, TextDecoration.lineThrough);
      // The 3-line menu panel follows the palette surface.
      final menu = tester.widget<PopupMenuButton<String>>(
        find.byType(PopupMenuButton<String>),
      );
      expect(menu.color, palette.surface);
      // The add button inverts with the palette: dark text
      // colour on the light surface in Light mode.
      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.backgroundColor, palette.text);
      expect(fab.foregroundColor, palette.surface);
    });

    testWidgets('list view is fully dark in Dark mode', (tester) async {
      await pumpReminders(tester, ThemeMode.dark);
      const palette = AppPalette.dark;
      expectFullPalette(themeSeen(tester, RemindersView), palette);
      final open = tester.widget<Text>(find.text('Call the dentist'));
      expect(open.style?.color, palette.text);
      final done = tester.widget<Text>(find.text('Take out recycling'));
      expect(done.style?.color, muted(palette));
      expect(done.style?.decoration, TextDecoration.lineThrough);
      final menu = tester.widget<PopupMenuButton<String>>(
        find.byType(PopupMenuButton<String>),
      );
      expect(menu.color, palette.surface);
      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.backgroundColor, palette.text);
      expect(fab.foregroundColor, palette.surface);
    });

    testWidgets('overview is fully light in Light mode', (tester) async {
      await pumpReminders(tester, ThemeMode.light, overview: true);
      const palette = AppPalette.light;
      expectFullPalette(themeSeen(tester, RemindersView), palette);
      final title = tester.widget<Text>(find.text('Reminders'));
      expect(title.style?.color, palette.text);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      // Add List popup follows the palette, not forced light.
      await tester.tap(find.text('Add List'));
      await tester.pumpAndSettle();
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.backgroundColor, palette.surface);
      expect(find.text('Create a list in Home Assistant'), findsOneWidget);
      final step = tester.widget<Text>(find.text('1. Tap Create Helper'));
      expect(step.style?.color, palette.text);
    });

    testWidgets('overview is fully dark in Dark mode', (tester) async {
      await pumpReminders(tester, ThemeMode.dark, overview: true);
      const palette = AppPalette.dark;
      expectFullPalette(themeSeen(tester, RemindersView), palette);
      final title = tester.widget<Text>(find.text('Reminders'));
      expect(title.style?.color, palette.text);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      await tester.tap(find.text('Add List'));
      await tester.pumpAndSettle();
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.backgroundColor, palette.surface);
      expect(find.text('Create a list in Home Assistant'), findsOneWidget);
      final step = tester.widget<Text>(find.text('1. Tap Create Helper'));
      expect(step.style?.color, palette.text);
    });

    testWidgets('glance is fully light in Light mode', (tester) async {
      await pumpReminders(tester, ThemeMode.light, glance: true);
      const palette = AppPalette.light;
      expectFullPalette(themeSeen(tester, RemindersFaceView), palette);
      final count = tester.widget<Text>(find.text('2 to do'));
      expect(count.style?.color, palette.text);
      expect(find.text('Call the dentist'), findsOneWidget);
      final due = tester.widget<Text>(find.text('Due 2026-11-10'));
      expect(due.style?.color, muted(palette));
    });

    testWidgets('glance is fully dark in Dark mode', (tester) async {
      await pumpReminders(tester, ThemeMode.dark, glance: true);
      const palette = AppPalette.dark;
      expectFullPalette(themeSeen(tester, RemindersFaceView), palette);
      final count = tester.widget<Text>(find.text('2 to do'));
      expect(count.style?.color, palette.text);
      expect(find.text('Call the dentist'), findsOneWidget);
      final due = tester.widget<Text>(find.text('Due 2026-11-10'));
      expect(due.style?.color, muted(palette));
    });

    testWidgets('add sheet renders in both modes', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final palette = AppPalette.of(
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        await pumpReminders(tester, mode);
        expectFullPalette(themeSeen(tester, RemindersView), palette);
        await tester.tap(find.byTooltip('New Reminder'));
        await tester.pumpAndSettle();
        expect(find.text('Add a reminder'), findsOneWidget);
        final field = tester.widget<TextField>(
          find.byType(TextField).first,
        );
        expect(field.style?.color, palette.text);
        expect(find.text('Add'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        // Close the inline add field before the next iteration
        // re-pumps: pumpWidget reuses the view's State, so a
        // still-open field would hide the New Reminder button.
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('edit sheet renders in both modes', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final palette = AppPalette.of(
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        await pumpReminders(tester, mode);
        expectFullPalette(themeSeen(tester, RemindersView), palette);
        await tester.tap(find.text('Call the dentist'));
        await tester.pumpAndSettle();
        expect(find.text('Save'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        // The due-date row shows this item's due date.
        expect(find.text('2026-11-10'), findsOneWidget);
        final nameField = tester.widget<TextField>(
          find.byType(TextField).first,
        );
        expect(nameField.style?.color, palette.text);
        expect(nameField.controller?.text, 'Call the dentist');
        // Close the inline edit panel before the next iteration
        // re-pumps: pumpWidget reuses the view's State, so a
        // still-open panel would duplicate the item's text.
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('3-line menu renders in both modes', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final palette = AppPalette.of(
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        await pumpReminders(tester, mode);
        expectFullPalette(themeSeen(tester, RemindersView), palette);
        await tester.tap(find.byIcon(Icons.menu));
        // A plain 400ms pump, not pumpAndSettle: after a
        // light/dark switch, pumpAndSettle pops the popup menu
        // route (verified against stock themes too), while the
        // menu stays open after a duration pump.
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Hide completed'), findsOneWidget);
        expect(find.text('Clear completed'), findsOneWidget);
        final item = tester.widget<Text>(find.text('Hide completed'));
        expect(item.style?.color, palette.text);
        // Close the menu before the next iteration re-pumps:
        // the Navigator is reused across pumpWidget calls, so
        // a still-open menu would intercept the next tap.
        await tester.tap(find.text('Hide completed'));
        await tester.pump(const Duration(milliseconds: 400));
      }
    });
  });
}
