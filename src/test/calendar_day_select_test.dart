import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/calendar_face.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';

void main() {
  testWidgets('calendar face grid day list hidden by default, tap day opens, tap outside closes',
      (tester) async {
    final controller = CalendarController();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    controller.setEntities([
      const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
    ]);
    controller.setEvents([
      CalendarEvent(
        id: '1',
        calendarEntity: 'calendar.family',
        summary: 'Morning planning',
        start: DateTime(today.year, today.month, today.day, 9),
        end: DateTime(today.year, today.month, today.day, 10),
        allDay: false,
        location: '',
      ),
    ]);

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

    // Hidden by default: no day header, even though the grid
    // cell still shows the event bar.
    expect(controller.selectedDay, isNull);
    expect(find.text('Today'), findsNothing);

    // Tap today: opens the day list. Apple-style today is
    // a small dark-blue circle with a white number in the
    // grid cell (the huge red digit lives behind the grid,
    // non-interactive); other-month duplicates of the same
    // day number are pale grey, not white, so the white
    // number identifies today's tappable cell exactly.
    final todayCell = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.data == '${today.day}' &&
          widget.style?.color == Colors.white,
    );
    await tester.ensureVisible(todayCell);
    await tester.pumpAndSettle();
    await tester.tap(todayCell);
    await tester.pump();
    expect(controller.selectedDay, today);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Morning planning'), findsWidgets);

    // Tap outside the list (the month heading): closes it.
    await tester.tap(find.textContaining('20').first);
    await tester.pump();
    expect(controller.selectedDay, isNull);
    expect(find.text('Today'), findsNothing);
  });

  testWidgets(
      'calendar face Apple style: past dates dimmed, huge red digit behind grid, today circle white, header red and larger than dates',
      (tester) async {
    final controller = CalendarController();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    controller.setEntities([
      const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
    ]);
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

    // Past dates are dimmed pale grey, not dark blue.
    final pastTexts = tester.widgetList<Text>(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.data == '${yesterday.day}',
      ),
    );
    expect(pastTexts, isNotEmpty);
    for (final text in pastTexts) {
      // All yesterday duplicates (in-month past and any
      // other-month copy) are dimmed, never dark blue.
      expect(
        text.style?.color,
        Colors.black.withValues(alpha: 0.35),
      );
    }

    // Huge red digit behind the grid, much larger than a
    // normal date, and the white today number in its circle.
    // Full-page digit: it spans the full grid height, so in
    // this 800x600 viewport its font is ~565pt (6 rows x
    // ~99pt cells x 0.95), far above the old rows-below-today
    // size. It is at 0.38 opacity so grid dates over it stay
    // readable, while still clearly red.
    final bigToday = tester.widgetList<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.data == '${today.day}' &&
            widget.style?.color ==
                const Color(0xFFEF6C60).withValues(alpha: 0.38) &&
            (widget.style?.fontSize ?? 0) > 300,
      ),
    );
    expect(bigToday, isNotEmpty);
    final circleToday = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.data == '${today.day}' &&
          widget.style?.color == Colors.white,
    );
    expect(circleToday, findsOneWidget);

    // Header: month title is red and larger than a normal
    // date (28pt floor in this viewport).
    final monthTitle = tester.widgetList<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.data ?? '').contains('${today.year}') &&
            widget.style?.color == const Color(0xFFEF6C60),
      ),
    );
    expect(monthTitle, isNotEmpty);
    expect(monthTitle.first.style!.fontSize!, greaterThan(28));
  });
}
