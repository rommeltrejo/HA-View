import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/calendar_face.dart';
import 'package:ha_view/faces/clock_faces.dart';
import 'package:ha_view/faces/flow_face.dart';
import 'package:ha_view/faces/safety_face.dart';
import 'package:ha_view/faces/weather_face.dart';
import 'package:ha_view/faces/world_clock_face.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/clock_format.dart';
import 'package:ha_view/services/safety_controller.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/weather_data.dart';
import 'package:ha_view/services/world_clock_controller.dart';
import 'package:ha_view/widgets/complication_tile.dart';

Map<String, dynamic> _safety({
  String id = 'binary_sensor.kitchen_smoke',
  String state = 'on',
  String deviceClass = 'smoke',
  String name = 'Kitchen Smoke',
}) {
  return {
    'entity_id': id,
    'state': state,
    'attributes': {'friendly_name': name, 'device_class': deviceClass},
  };
}

WeatherController _weatherController() {
  final controller = WeatherController();
  controller.setEntities([
    const WeatherEntity(
      entityId: 'weather.home',
      name: 'Home',
      condition: 'sunny',
      temperature: 20,
      temperatureUnit: '°C',
      feelsLike: 19,
      humidity: 40,
      windSpeed: 5,
      windUnit: 'km/h',
      supportedFeatures: 3,
    ),
  ]);
  controller.setForecast(
    jsonEncode([
      for (var i = 0; i < 8; i++)
        {
          'datetime': DateTime.now()
              .add(Duration(hours: i + 1))
              .toIso8601String(),
          'temperature': 20.0 + i,
          'condition': 'sunny',
          'precipitation_probability': 10,
        },
    ]),
    type: 'hourly',
  );
  controller.setDailyForecast(
    jsonEncode([
      {
        'datetime': DateTime.now().toIso8601String(),
        'temperature': 24,
        'templow': 16,
        'condition': 'sunny',
      },
    ]),
  );
  return controller;
}

CalendarController _calendarController() {
  final controller = CalendarController();
  final now = DateTime.now();
  controller.setEntities([
    const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
  ]);
  // All-day spanning events, not now+2h: a now+2h event lands
  // tomorrow after 22:00 and broke the today/tomorrow
  // expectations nightly. All-day events belong to their day
  // at any hour, and their ends stay after now, so upcoming
  // still includes them.
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));
  controller.setEvents([
    CalendarEvent(
      id: '1',
      calendarEntity: 'calendar.family',
      summary: 'Next meeting',
      start: today,
      end: tomorrow,
      allDay: true,
      location: '',
    ),
    CalendarEvent(
      id: '2',
      calendarEntity: 'calendar.family',
      summary: 'Later event',
      start: tomorrow,
      end: tomorrow.add(const Duration(days: 1)),
      allDay: true,
      location: '',
    ),
  ]);
  return controller;
}

void main() {
  group('Glance faces', () {
    testWidgets('Clock1 is clean: time and date, no pill or glow layers',
        (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Clock1View())),
      );
      await tester.pump();
      expect(find.textContaining(RegExp(r'^\d{1,2}:\d{2}$')), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Analog Clock renders a true dial, no digital time',
        (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Clock2View())),
      );
      await tester.pump();
      // No digital time readout: time is shown by hands.
      // Apple-style rebuild: no date below the dial, no dial
      // circle or ticks — hands and faint numerals only.
      expect(find.textContaining(RegExp(r'^\d{1,2}:\d{2}$')), findsNothing);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(
        find.text(formatMonthDayYear(DateTime.now()).toUpperCase()),
        findsNothing,
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Flow renders as a digital clock over art, no tiles',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: FlowView())),
      );
      await tester.pump();
      expect(find.byType(FlowView), findsOneWidget);
      expect(find.byType(ComplicationTile), findsNothing);
      // Roadmap 2 correction: stacked hour over minutes in
      // translucent white glyphs, NO panel and NO blur behind
      // them — the BackdropFilter is gone, and the time is two
      // separate lines, not one colon string.
      expect(find.byType(BackdropFilter), findsNothing);
      final now = DateTime.now();
      // The hour is zero-padded like the minutes (07 over 47).
      // findsWidgets, not findsOneWidget: when the hour and
      // the minutes read the same (10:10), the stacked clock
      // holds two identical texts, one per line.
      expect(find.text(flowHourText(now)), findsWidgets);
      expect(
        find.text(now.minute.toString().padLeft(2, '0')),
        findsWidgets,
      );
    });

    testWidgets('Weather glance shows conditions, temp and H/L only',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeatherView(weatherController: _weatherController()),
          ),
        ),
      );
      await tester.pump();
      // Roadmap 2: the face no longer names the place (the
      // app header does), H/L use the photo's format, and
      // the photo's bottom row shows Wind and Humidity when
      // HA reports them.
      expect(find.text('Home'), findsNothing);
      expect(find.text('Sunny'), findsOneWidget);
      expect(find.text('20°'), findsOneWidget);
      expect(find.text('H24°  L16°'), findsOneWidget);
      expect(find.text('Feels like'), findsNothing);
      expect(find.text('Wind'), findsOneWidget);
      expect(find.text('Humidity'), findsOneWidget);
      // No tap affordance without a destination: no dead tap.
      expect(find.byType(ComplicationTile), findsNothing);
    });

    testWidgets('Weather glance tile taps to the HA app destination',
        (tester) async {
      var tapped = false;
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeatherView(
              weatherController: _weatherController(),
              onOpenHaApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ComplicationTile), findsOneWidget);
      await tester.tap(find.text('Sunny'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Calendar face shows month grid, tap day shows events',
        (tester) async {
      final controller = _calendarController();
      final now = DateTime.now();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: CalendarView(calendarController: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // HomeView split: the face is the month grid.
      expect(find.text(monthTitle(now.year, now.month)), findsOneWidget);
      // Roadmap 2: the HomeView photo's weekday row is single
      // red letters, S M T W T F S.
      for (final day in ['S', 'M', 'T', 'W', 'F']) {
        expect(find.text(day), findsWidgets);
      }
      // Grid cells show day numbers only, not event summaries.
      expect(find.text('Next meeting'), findsNothing);
      // Selecting a day shows that day's events below the grid.
      controller.setSelectedDay(
        DateTime(now.year, now.month, now.day),
      );
      await tester.pump();
      expect(find.text('Next meeting'), findsWidgets);
      expect(find.byType(ComplicationTile), findsNothing);
    });

    testWidgets('Calendar face day tap shows that day events',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: CalendarView(
                calendarController: _calendarController(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Next meeting'), findsNothing);
      // Apple-style today is a small dark-blue circle with a
      // white number in the grid cell (the huge red digit
      // lives behind the grid, non-interactive); other-month
      // duplicates of the same day number are pale grey, not
      // white, so the white number identifies today's cell.
      final todayCell = find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.data == '${today.day}' &&
            widget.style?.color == Colors.white,
      );
      expect(todayCell, findsOneWidget);
      await tester.ensureVisible(todayCell);
      await tester.pumpAndSettle();
      await tester.tap(todayCell);
      await tester.pump();
      expect(find.text('Next meeting'), findsWidgets);
    });

    testWidgets('World Clock glance shows at most 4 dials, no editor',
        (tester) async {
      final controller = WorldClockController();
      controller.setZones([
        'Europe/London',
        'Asia/Tokyo',
        'America/New_York',
        'Australia/Sydney',
        'Europe/Paris',
      ]);
      // The controller keeps all five for the app.
      expect(controller.zones, hasLength(5));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorldClockView(controller: controller)),
        ),
      );
      await tester.pump();
      // Roadmap 2: four analog dials, like the reference photo.
      expect(find.text('London'), findsOneWidget);
      expect(find.text('Tokyo'), findsOneWidget);
      expect(find.text('New York'), findsOneWidget);
      expect(find.text('Sydney'), findsOneWidget);
      expect(find.text('Paris'), findsNothing);
      // Dials, not digital rows: a CustomPaint per dial
      // (plus framework painters, so at least four).
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(4));
      // No add/remove editor on the glance face.
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Add'), findsNothing);
      expect(find.text('Remove'), findsNothing);
    });

    testWidgets('Safety glance shows alerts only, tile taps to HA app',
        (tester) async {
      var tapped = false;
      final controller = SafetyController();
      controller.setStates([
        _safety(),
        _safety(
          id: 'binary_sensor.basement_co',
          state: 'off',
          deviceClass: 'carbon_monoxide',
          name: 'Basement CO',
        ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafetyView(
              controller: controller,
              onOpenHaApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Kitchen Smoke'), findsOneWidget);
      expect(find.text('ALERT'), findsOneWidget);
      // Clear sensors are not face tiles.
      expect(find.text('Basement CO'), findsNothing);
      expect(find.text('Clear'), findsNothing);
      expect(find.byType(ComplicationTile), findsOneWidget);
      await tester.tap(find.text('Kitchen Smoke'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Safety glance with no alerts shows all-clear, no tiles',
        (tester) async {
      final controller = SafetyController();
      controller.setStates([
        _safety(
          id: 'binary_sensor.basement_co',
          state: 'off',
          deviceClass: 'carbon_monoxide',
          name: 'Basement CO',
        ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SafetyView(controller: controller)),
        ),
      );
      await tester.pump();
      expect(find.text('No active safety alerts'), findsOneWidget);
      expect(find.byType(ComplicationTile), findsNothing);
    });
  });
}
