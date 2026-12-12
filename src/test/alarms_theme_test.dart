import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/alarm_face.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/services/alarm_data.dart';
import 'package:ha_view/services/alarm_schedule.dart';
import 'package:ha_view/services/app_theme.dart';

void main() {
  group('Alarms theme', () {
    Future<void> pumpAlarmApp(
      WidgetTester tester,
      ThemeMode mode,
      AlarmController controller,
    ) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: AlarmView(controller: controller),
          ),
        ),
      );
      // No pumpAndSettle: the view runs a 30-second periodic
      // timer, which would keep pumpAndSettle pumping. The
      // 300ms pump lets AnimatedTheme finish the 200ms
      // light/dark transition when the mode changes between
      // pumps in the same test, so Theme.of reads the new mode.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> pumpAlarmFace(
      WidgetTester tester,
      ThemeMode mode,
      AlarmController controller,
    ) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: AlarmFaceView(controller: controller, onOpenApp: () {}),
          ),
        ),
      );
      await tester.pump();
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump(const Duration(milliseconds: 300));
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

    void expectGround(WidgetTester tester, AppPalette palette) {
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Container && widget.color == palette.ground,
        ),
        findsWidgets,
      );
    }

    /// An alarm that is not firing right now, so the app shows
    /// the list instead of the firing alert.
    AlarmController controllerWithListAlarm() {
      final controller = AlarmController();
      final now = DateTime.now();
      final notNow = (now.hour * 60 + now.minute + 5) % 1440;
      controller.addAlarm(timeMinutes: notNow, label: 'Morning');
      return controller;
    }

    /// An alarm firing at this minute, so the view shows the
    /// firing alert (label + time + Snooze + Dismiss).
    AlarmController controllerWithFiringAlarm() {
      final controller = AlarmController();
      final now = DateTime.now();
      controller.addAlarm(
        timeMinutes: now.hour * 60 + now.minute,
        label: 'Wake up',
      );
      return controller;
    }

    testWidgets('Alarms app is fully light in Light mode', (tester) async {
      final controller = controllerWithListAlarm();
      await pumpAlarmApp(tester, ThemeMode.light, controller);
      final theme = themeSeen(tester, AlarmView);
      expectFullPalette(theme, AppPalette.light);
      expectGround(tester, AppPalette.light);
      // Title, alarm time and label carry the palette colours.
      expect(
        tester.widget<Text>(find.text('Alarms')).style?.color,
        AppPalette.light.text,
      );
      expect(find.text('Morning'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Morning')).style?.color,
        AppPalette.light.secondary,
      );
      // The list row and the add button render; the old
      // Hour/Min text boxes and Remove button are gone.
      expect(find.byType(Switch), findsOneWidget);
      expect(find.byKey(const ValueKey('alarms-add')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Remove'), findsNothing);
      expect(find.text('Add'), findsNothing);
    });

    testWidgets('Alarms app is fully dark in Dark mode', (tester) async {
      final controller = controllerWithListAlarm();
      await pumpAlarmApp(tester, ThemeMode.dark, controller);
      final theme = themeSeen(tester, AlarmView);
      expectFullPalette(theme, AppPalette.dark);
      expectGround(tester, AppPalette.dark);
      expect(
        tester.widget<Text>(find.text('Alarms')).style?.color,
        AppPalette.dark.text,
      );
      expect(find.text('Morning'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Morning')).style?.color,
        AppPalette.dark.secondary,
      );
      expect(find.byType(Switch), findsOneWidget);
      expect(find.byKey(const ValueKey('alarms-add')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Alarms app empty state renders in both modes', (
      tester,
    ) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final palette = mode == ThemeMode.dark
            ? AppPalette.dark
            : AppPalette.light;
        await pumpAlarmApp(tester, mode, AlarmController());
        expectFullPalette(themeSeen(tester, AlarmView), palette);
        expectGround(tester, palette);
        expect(find.text('No alarms yet.'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('No alarms yet.')).style?.color,
          palette.secondary,
        );
        // The add button is still there with no alarms.
        expect(find.byKey(const ValueKey('alarms-add')), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
      }
    });

    testWidgets('Alarms firing alert renders in both modes', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final palette = mode == ThemeMode.dark
            ? AppPalette.dark
            : AppPalette.light;
        await pumpAlarmApp(tester, mode, controllerWithFiringAlarm());
        expectFullPalette(themeSeen(tester, AlarmView), palette);
        expectGround(tester, palette);
        expect(find.text('Wake up'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Wake up')).style?.color,
          palette.text,
        );
        expect(find.text('Dismiss'), findsOneWidget);
        expect(find.text('Snooze'), findsOneWidget);
        // The list and add button are replaced by the alert.
        expect(find.byType(TextField), findsNothing);
        expect(find.byKey(const ValueKey('alarms-add')), findsNothing);
      }
    });

    testWidgets('Alarms face glance renders in both modes', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final palette = mode == ThemeMode.dark
            ? AppPalette.dark
            : AppPalette.light;
        // Quiet state, no alarms at all.
        await pumpAlarmFace(tester, mode, AlarmController());
        expectFullPalette(themeSeen(tester, AlarmFaceView), palette);
        expectGround(tester, palette);
        expect(find.text('No alarms'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('No alarms')).style?.color,
          palette.secondary,
        );
        // Quiet state, a future alarm: the next alarm shows.
        final controller = controllerWithListAlarm();
        await pumpAlarmFace(tester, mode, controller);
        expect(find.text('Morning'), findsOneWidget);
        // Firing state: label + time, no list or add form.
        await pumpAlarmFace(tester, mode, controllerWithFiringAlarm());
        expectFullPalette(themeSeen(tester, AlarmFaceView), palette);
        expectGround(tester, palette);
        expect(find.text('Wake up'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Wake up')).style?.color,
          palette.text,
        );
        expect(find.byType(TextField), findsNothing);
      }
    });

    testWidgets('Alarms face shows the next alarm day label', (
      tester,
    ) async {
      final controller = AlarmController();
      final now = DateTime.now();
      final minutes = (now.hour * 60 + now.minute + 30) % 1440;
      controller.addAlarm(timeMinutes: minutes, label: 'Morning');
      await pumpAlarmFace(tester, ThemeMode.light, controller);
      expect(find.text(formatAlarmTime(minutes)), findsOneWidget);
      final fire = nextAlarmFireTime(minutes, now);
      final isToday = fire.year == now.year &&
          fire.month == now.month &&
          fire.day == now.day;
      expect(find.text(isToday ? 'Today' : 'Tomorrow'), findsOneWidget);
    });

    testWidgets('Add opens the picker sheet and Save adds the alarm',
        (tester) async {
      final controller = AlarmController();
      await pumpAlarmApp(tester, ThemeMode.light, controller);
      await tester.tap(find.byKey(const ValueKey('alarms-add')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Add alarm'), findsOneWidget);
      expect(find.byType(CupertinoDatePicker), findsOneWidget);
      expect(find.byKey(const ValueKey('alarm-label')), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // Saved at the picker's initial time (now): the alarm
      // is firing, so the alert shows instead of the list —
      // unless the minute ticked past between opening the
      // picker and saving (at 23:59 that tick is also the
      // day rollover), in which case the saved alarm sits
      // in the list for tomorrow. Either way it saved.
      expect(controller.alarms.length, 1);
      if (controller.activeAlarmAt(DateTime.now()) != null) {
        expect(find.text('Dismiss'), findsOneWidget);
        expect(find.text('Snooze'), findsOneWidget);
      } else {
        expect(
          find.text(formatAlarmTime(controller.alarms.first.timeMinutes)),
          findsOneWidget,
        );
      }
    });

    testWidgets('Edit opens the sheet and Delete removes the alarm',
        (tester) async {
      final controller = controllerWithListAlarm();
      final time = formatAlarmTime(controller.alarms.first.timeMinutes);
      await pumpAlarmApp(tester, ThemeMode.light, controller);
      await tester.tap(find.text(time));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Edit alarm'), findsOneWidget);
      expect(find.text('Delete alarm'), findsOneWidget);
      await tester.tap(find.text('Delete alarm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.alarms, isEmpty);
      expect(find.text('No alarms yet.'), findsOneWidget);
    });

    testWidgets('Snooze silences the alert, Dismiss ends it', (
      tester,
    ) async {
      final controller = controllerWithFiringAlarm();
      await pumpAlarmApp(tester, ThemeMode.light, controller);
      expect(find.text('Snooze'), findsOneWidget);
      await tester.tap(find.text('Snooze'));
      await tester.pump();
      // Snoozed: the list is back, the alert is gone.
      expect(find.text('Snooze'), findsNothing);
      expect(find.text('Wake up'), findsOneWidget);
      // A fresh firing alarm, dismissed: gone for today.
      final controller2 = controllerWithFiringAlarm();
      await pumpAlarmApp(tester, ThemeMode.light, controller2);
      await tester.tap(find.text('Dismiss'));
      await tester.pump();
      expect(find.text('Dismiss'), findsNothing);
      expect(find.text('Wake up'), findsOneWidget);
    });
  });
}
