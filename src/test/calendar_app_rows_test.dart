import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/calendar_app.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';

CalendarController _controller({bool timed = false}) {
  final controller = CalendarController();
  controller.setEntities([
    const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
  ]);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  if (timed) {
    controller.setEvents([
      CalendarEvent(
        id: '1',
        calendarEntity: 'calendar.family',
        summary: 'Birthday celebration',
        start: DateTime(today.year, today.month, today.day, 15),
        end: DateTime(today.year, today.month, today.day, 16),
        allDay: false,
        location: '',
      ),
    ]);
  } else {
    controller.setEvents([
      CalendarEvent(
        id: '1',
        calendarEntity: 'calendar.family',
        summary: 'Maiko\'s birthday',
        start: today,
        end: today.add(const Duration(days: 1)),
        allDay: true,
        location: '',
      ),
    ]);
  }
  return controller;
}

Future<void> _pumpApp(
  WidgetTester tester,
  CalendarController controller, {
  bool showCalendarName = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 800,
          height: 700,
          child: CalendarAppView(
            calendarController: controller,
            showCalendarName: showCalendarName,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  test('timed event second line is date + time, HomeView style', () {
    final event = CalendarEvent(
      id: '1',
      calendarEntity: 'calendar.family',
      summary: 'Birthday celebration',
      start: DateTime(2026, 4, 17, 15),
      end: DateTime(2026, 4, 17, 16),
      allDay: false,
      location: '',
    );
    expect(
      formatEventDateTimeRange(event),
      'Apr 17, 3:00–4:00 PM',
    );
  });

  testWidgets('calendar app all-day row is slim: all-day on title line, no calendar name by default',
      (tester) async {
    await _pumpApp(tester, _controller());
    expect(find.text('all-day'), findsOneWidget);
    expect(find.text('Family'), findsNothing);
    expect(find.text('All day'), findsNothing);
  });

  testWidgets('calendar name shows only when the opt-in setting is on',
      (tester) async {
    await _pumpApp(
      tester,
      _controller(),
      showCalendarName: true,
    );
    expect(find.text('Family'), findsOneWidget);
  });

  testWidgets('timed row shows date + time second line', (tester) async {
    final controller = _controller(timed: true);
    await _pumpApp(tester, controller);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final event = CalendarEvent(
      id: '1',
      calendarEntity: 'calendar.family',
      summary: 'Birthday celebration',
      start: DateTime(today.year, today.month, today.day, 15),
      end: DateTime(today.year, today.month, today.day, 16),
      allDay: false,
      location: '',
    );
    expect(find.text(formatEventDateTimeRange(event)), findsOneWidget);
  });
}
