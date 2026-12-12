import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/doorbell_face.dart';
import 'package:ha_view/faces/find_my_face.dart';
import 'package:ha_view/faces/live_activities_face.dart';
import 'package:ha_view/faces/safety_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/doorbell_controller.dart';
import 'package:ha_view/services/find_my_controller.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/media_data.dart';
import 'package:ha_view/services/safety_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';

DoorbellController _doorbellController() {
  final controller = DoorbellController();
  controller.setStates([
    {
      'entity_id': 'binary_sensor.front_doorbell',
      'state': 'on',
      'last_changed': '2026-11-10T08:52:00',
      'attributes': {
        'friendly_name': 'Front Doorbell',
        'device_class': 'doorbell',
      },
    },
    {
      'entity_id': 'binary_sensor.hall_motion',
      'state': 'off',
      'attributes': {
        'friendly_name': 'Hall Motion',
        'device_class': 'motion',
      },
    },
  ]);
  return controller;
}

SafetyController _safetyController() {
  final controller = SafetyController();
  controller.setStates([
    {
      'entity_id': 'binary_sensor.kitchen_smoke',
      'state': 'on',
      'attributes': {
        'friendly_name': 'Kitchen Smoke',
        'device_class': 'smoke',
      },
    },
  ]);
  return controller;
}

FindMyController _findMyController() {
  final controller = FindMyController();
  controller.setStates([
    {
      'entity_id': 'person.alex',
      'state': 'home',
      'attributes': {'friendly_name': 'Alex', 'battery_level': 82},
      'last_changed': '2026-10-29T14:32:00Z',
    },
    {
      'entity_id': 'person.amy',
      'state': 'work',
      'attributes': {'friendly_name': 'Amy'},
    },
  ]);
  return controller;
}

({
  TimerController timers,
  MediaController media,
  CalendarController calendar,
}) _liveControllers() {
  final timers = TimerController();
  timers.setTimers([
    const TimerEntity(
      entityId: 'timer.pasta',
      name: 'Pasta',
      state: 'paused',
      durationSeconds: 600,
      remainingSeconds: 300,
      finishesAtMs: null,
    ),
  ]);
  final media = MediaController();
  media.setPlayers([
    const MediaPlayerEntity(
      entityId: 'media_player.living',
      name: 'Living Room',
      state: 'playing',
      mediaTitle: 'Song',
      sourceList: [],
    ),
  ]);
  final now = DateTime.now();
  final calendar = CalendarController();
  calendar.setEntities([
    const CalendarEntity(entityId: 'calendar.home', name: 'Home'),
  ]);
  // All-day spanning today, not now+1h: after 23:00 a
  // now+1h event lands tomorrow (23:00 + 1h is the next
  // day), which breaks today/upcoming expectations nightly.
  final today = DateTime(now.year, now.month, now.day);
  calendar.setEvents([
    CalendarEvent(
      id: 'e1',
      calendarEntity: 'calendar.home',
      summary: 'Dentist',
      start: today,
      end: today.add(const Duration(days: 1)),
      allDay: true,
      location: '',
    ),
  ]);
  return (timers: timers, media: media, calendar: calendar);
}

void main() {
  group('small faces theme', () {
    Future<void> pumpSurface(
      WidgetTester tester,
      ThemeMode mode,
      Widget child,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(body: child),
        ),
      );
      // LiveActivitiesView runs a 1-second ticker, so pump once
      // instead of pumpAndSettle (which would never settle).
      // The 300ms pump lets AnimatedTheme finish the 200ms
      // light/dark transition when the mode changes between
      // pumps in the same test, so Theme.of reads the new mode.
      await tester.pump();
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

    void expectGround(WidgetTester tester, Type type, AppPalette palette) {
      final containers = tester.widgetList<Container>(
        find.descendant(of: find.byType(type), matching: find.byType(Container)),
      );
      expect(containers, isNotEmpty);
      expect(containers.first.color, palette.ground);
    }

    testWidgets('Doorbell is fully light in Light mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        DoorbellView(controller: _doorbellController()),
      );
      expectFullPalette(themeSeen(tester, DoorbellView), AppPalette.light);
      expectGround(tester, DoorbellView, AppPalette.light);
      expect(find.text('Front Doorbell'), findsOneWidget);
      expect(find.text('Ringing'), findsOneWidget);
      expect(find.text('Hall Motion'), findsOneWidget);
      // Active tile: primary tint with on-primary-container text.
      final scheme = themeSeen(tester, DoorbellView).colorScheme;
      expect(
        tester.widget<Card>(find.byType(Card).first).color,
        scheme.primaryContainer,
      );
      expect(
        tester.widget<Text>(find.text('Ringing')).style?.color,
        scheme.onPrimaryContainer,
      );
      // The whole active tile reads in on-primary-container:
      // the name and the last-changed line too, not just the
      // trailing state. (2026-11-10: they used the surface
      // colours and were unreadable on the primary fill in
      // both modes — dark on blue in Light, white on pale
      // blue in Dark.)
      expect(
        tester.widget<Text>(find.text('Front Doorbell')).style?.color,
        scheme.onPrimaryContainer,
      );
      expect(
        tester
            .widget<Text>(find.textContaining('Last changed'))
            .style
            ?.color,
        scheme.onPrimaryContainer,
      );
    });

    testWidgets('Doorbell is fully dark in Dark mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        DoorbellView(controller: _doorbellController()),
      );
      expectFullPalette(themeSeen(tester, DoorbellView), AppPalette.dark);
      expectGround(tester, DoorbellView, AppPalette.dark);
      expect(find.text('Front Doorbell'), findsOneWidget);
      expect(find.text('Ringing'), findsOneWidget);
      // Same on-primary-container text as Light mode: the
      // name and last-changed line must read on the pale
      // blue fill, not the white surface text.
      final scheme = themeSeen(tester, DoorbellView).colorScheme;
      expect(
        tester.widget<Text>(find.text('Front Doorbell')).style?.color,
        scheme.onPrimaryContainer,
      );
      expect(
        tester
            .widget<Text>(find.textContaining('Last changed'))
            .style
            ?.color,
        scheme.onPrimaryContainer,
      );
      expect(
        tester.widget<Text>(find.text('Ringing')).style?.color,
        scheme.onPrimaryContainer,
      );
    });

    testWidgets('Doorbell alert banner follows the theme in both modes',
        (tester) async {
      for (final (mode, palette) in [
        (ThemeMode.light, AppPalette.light),
        (ThemeMode.dark, AppPalette.dark),
      ]) {
        await pumpSurface(
          tester,
          mode,
          DoorbellAlertBanner(controller: _doorbellController()),
        );
        final theme = themeSeen(tester, DoorbellAlertBanner);
        expectFullPalette(theme, palette);
        final scheme = theme.colorScheme;
        expect(
          tester
              .widget<Container>(
                find.descendant(
                  of: find.byType(DoorbellAlertBanner),
                  matching: find.byType(Container),
                ),
              )
              .color,
          scheme.primaryContainer,
        );
        expect(
          tester
              .widget<Text>(find.textContaining('Front Doorbell'))
              .style
              ?.color,
          scheme.onPrimaryContainer,
        );
      }
    });

    testWidgets('Safety is fully light in Light mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        SafetyView(controller: _safetyController()),
      );
      expectFullPalette(themeSeen(tester, SafetyView), AppPalette.light);
      expectGround(tester, SafetyView, AppPalette.light);
      expect(find.text('Kitchen Smoke'), findsOneWidget);
      expect(find.text('ALERT'), findsOneWidget);
      // Red alert accent stays: error container + on-error text.
      final scheme = themeSeen(tester, SafetyView).colorScheme;
      expect(
        tester.widget<Card>(find.byType(Card)).color,
        scheme.errorContainer,
      );
      expect(
        tester.widget<Text>(find.text('Kitchen Smoke')).style?.color,
        scheme.onErrorContainer,
      );
    });

    testWidgets('Safety is fully dark in Dark mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        SafetyView(controller: _safetyController()),
      );
      expectFullPalette(themeSeen(tester, SafetyView), AppPalette.dark);
      expectGround(tester, SafetyView, AppPalette.dark);
      expect(find.text('Kitchen Smoke'), findsOneWidget);
      expect(find.text('ALERT'), findsOneWidget);
    });

    testWidgets('Find My is fully light in Light mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.light,
        FindMyView(controller: _findMyController()),
      );
      expectFullPalette(themeSeen(tester, FindMyView), AppPalette.light);
      expectGround(tester, FindMyView, AppPalette.light);
      expect(find.text('Alex'), findsOneWidget);
      expect(find.textContaining('Home'), findsOneWidget);
      expect(find.textContaining('82% battery'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Alex')).style?.color,
        AppPalette.light.text,
      );
      expect(
        tester.widget<Divider>(find.byType(Divider)).color,
        AppPalette.light.divider,
      );
    });

    testWidgets('Find My is fully dark in Dark mode', (tester) async {
      await pumpSurface(
        tester,
        ThemeMode.dark,
        FindMyView(controller: _findMyController()),
      );
      expectFullPalette(themeSeen(tester, FindMyView), AppPalette.dark);
      expectGround(tester, FindMyView, AppPalette.dark);
      expect(find.text('Alex'), findsOneWidget);
      expect(find.textContaining('82% battery'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Alex')).style?.color,
        AppPalette.dark.text,
      );
      expect(
        tester.widget<Divider>(find.byType(Divider)).color,
        AppPalette.dark.divider,
      );
    });

    testWidgets('Live Activities is fully light in Light mode',
        (tester) async {
      final controllers = _liveControllers();
      await pumpSurface(
        tester,
        ThemeMode.light,
        LiveActivitiesView(
          timerController: controllers.timers,
          mediaController: controllers.media,
          calendarController: controllers.calendar,
        ),
      );
      expectFullPalette(
        themeSeen(tester, LiveActivitiesView),
        AppPalette.light,
      );
      expectGround(tester, LiveActivitiesView, AppPalette.light);
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Song'), findsOneWidget);
      expect(find.text('Dentist'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Pasta')).style?.color,
        AppPalette.light.text,
      );
    });

    testWidgets('Live Activities is fully dark in Dark mode',
        (tester) async {
      final controllers = _liveControllers();
      await pumpSurface(
        tester,
        ThemeMode.dark,
        LiveActivitiesView(
          timerController: controllers.timers,
          mediaController: controllers.media,
          calendarController: controllers.calendar,
        ),
      );
      expectFullPalette(
        themeSeen(tester, LiveActivitiesView),
        AppPalette.dark,
      );
      expectGround(tester, LiveActivitiesView, AppPalette.dark);
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Song'), findsOneWidget);
      expect(find.text('Dentist'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Pasta')).style?.color,
        AppPalette.dark.text,
      );
    });

    testWidgets('Empty states render in both modes', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await pumpSurface(
          tester,
          mode,
          DoorbellView(controller: DoorbellController(), glance: true),
        );
        expect(find.text('No doorbell ring'), findsOneWidget);

        await pumpSurface(
          tester,
          mode,
          SafetyView(controller: SafetyController()),
        );
        expect(find.text('No smoke or CO sensors found'), findsOneWidget);

        await pumpSurface(
          tester,
          mode,
          FindMyView(controller: FindMyController()),
        );
        expect(find.text('No people found'), findsOneWidget);

        await pumpSurface(
          tester,
          mode,
          LiveActivitiesView(
            timerController: TimerController(),
            mediaController: MediaController(),
            calendarController: CalendarController(),
          ),
        );
        expect(find.text('No live activities'), findsOneWidget);
      }
    });
  });
}
