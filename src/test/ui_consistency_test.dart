import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/calendar_app.dart';
import 'package:ha_view/faces/clock_faces.dart';
import 'package:ha_view/faces/flow_face.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/clock_format.dart';

void main() {
  group('UI consistency corrections', () {
    test('analog hand angles: 12 at top, clockwise', () {
      // 10:09:00 -> hour hand past 10, minute hand just past 9.
      final now = DateTime(2026, 10, 30, 10, 9, 0);
      expect(analogHourAngle(now), closeTo(214.5, 0.001));
      expect(analogMinuteAngle(now), closeTo(-36.0, 0.001));
      expect(analogSecondAngle(now), closeTo(-90.0, 0.001));
      // Noon: hour and minute hands both point up (-90 degrees).
      final noon = DateTime(2026, 10, 30, 12, 0, 0);
      expect(analogHourAngle(noon), closeTo(-90.0, 0.001));
      expect(analogMinuteAngle(noon), closeTo(-90.0, 0.001));
    });

    testWidgets('Flow shows a digital clock, not art alone',
        (tester) async {
      // Flow reads the clock at build; bracket the pump so a
      // minute (or hour) rollover mid-test cannot flake it.
      final before = DateTime.now();
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: FlowView())),
      );
      await tester.pump();
      final after = DateTime.now();
      // Roadmap 2 correction: stacked hour over minutes,
      // panel-free — no BackdropFilter, no colon string.
      expect(find.byType(BackdropFilter), findsNothing);
      // The hour is zero-padded like the minutes (07 over 47).
      // findsWidgets, not findsOneWidget: when the hour and
      // the minutes read the same (10:10), the stacked clock
      // holds two identical texts, one per line.
      final hours = {flowHourText(before), flowHourText(after)};
      final minutes = {
        before.minute.toString().padLeft(2, '0'),
        after.minute.toString().padLeft(2, '0'),
      };
      expect(
        hours.any((h) => find.text(h).evaluate().isNotEmpty),
        isTrue,
        reason: 'Flow hour should read one of $hours',
      );
      expect(
        minutes.any((m) => find.text(m).evaluate().isNotEmpty),
        isTrue,
        reason: 'Flow minutes should read one of $minutes',
      );
    });

    testWidgets('Calendar app is a list with no grid tabs',
        (tester) async {
      final controller = CalendarController();
      final now = DateTime.now();
      controller.setEntities([
        const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
      ]);
      // All-day spanning today, not now+1h: after 23:00 a
      // now+1h event lands tomorrow and leaves today's list
      // (this test failed nightly at 23:xx).
      final today = DateTime(now.year, now.month, now.day);
      controller.setEvents([
        CalendarEvent(
          id: '1',
          calendarEntity: 'calendar.family',
          summary: 'Grouped event',
          start: today,
          end: today.add(const Duration(days: 1)),
          allDay: true,
          location: '',
        ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 700,
              child: CalendarAppView(calendarController: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Grouped event'), findsOneWidget);
      expect(find.text('Month'), findsNothing);
      expect(find.text('Agenda'), findsNothing);
    });
  });
}
