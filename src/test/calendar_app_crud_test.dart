import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/calendar_app.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/ha_calendar_adapter.dart';
import 'package:ha_view/services/ha_states_store.dart';

import 'fake_bridge_transport.dart';

CalendarController _controller() {
  final controller = CalendarController();
  controller.setEntities([
    const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
  ]);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  controller.setEvents([
    CalendarEvent(
      id: 'real-uid-1',
      calendarEntity: 'calendar.family',
      summary: 'Today event',
      start: DateTime(today.year, today.month, today.day, 10),
      end: DateTime(today.year, today.month, today.day, 11),
      allDay: false,
      location: 'Home',
      description: 'Notes here',
    ),
  ]);
  return controller;
}

void main() {
  test('add event inserts it optimistically and sends create_event', () {
    final controller = _controller();
    CalendarControl? sent;
    controller.onControl = (c) => sent = c;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final ok = controller.addEvent(
      CalendarEventDraft(
        summary: 'New event',
        start: DateTime(day.year, day.month, day.day, 9),
        end: DateTime(day.year, day.month, day.day, 10),
        allDay: false,
        location: '',
        description: '',
      ),
    );
    expect(ok, isTrue);
    expect(
      controller.events.any((e) => e.summary == 'New event'),
      isTrue,
    );
    expect(sent?.service, 'create_event');
    expect(sent?.entityId, 'calendar.family');
  });

  test('update event replaces it and sends update_event with uid', () {
    final controller = _controller();
    CalendarControl? sent;
    controller.onControl = (c) => sent = c;
    final original = controller.events.first;
    final ok = controller.updateEvent(
      original,
      draftFromEvent(original).copyWith(summary: 'Renamed'),
    );
    expect(ok, isTrue);
    expect(controller.events.first.summary, 'Renamed');
    expect(sent?.service, 'update_event');
    expect(sent?.uid, 'real-uid-1');
  });

  test('delete event removes it and sends delete_event with uid', () {
    final controller = _controller();
    CalendarControl? sent;
    controller.onControl = (c) => sent = c;
    controller.deleteEvent(controller.events.first);
    expect(controller.events, isEmpty);
    expect(sent?.service, 'delete_event');
    expect(sent?.uid, 'real-uid-1');
  });

  test('synthetic-id event has no real uid, so no HA service is sent', () {
    final controller = CalendarController();
    controller.setEntities([
      const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
    ]);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    controller.setEvents([
      CalendarEvent(
        id: 'calendar.family:2026-01-01:Sample',
        calendarEntity: 'calendar.family',
        summary: 'Sample',
        start: today,
        end: today.add(const Duration(days: 1)),
        allDay: true,
        location: '',
      ),
    ]);
    var sent = false;
    controller.onControl = (_) => sent = true;
    controller.deleteEvent(controller.events.first);
    expect(controller.events, isEmpty);
    expect(sent, isFalse);
  });

  test('control encodes create_event fields as JSON', () async {
    final transport = FakeBridgeTransport();
    final store = HaStatesStore();
    final bridge = await testBridge(transport, store);
    final adapter = HaCalendarAdapter(
      store: store,
      bridge: bridge,
      requestProvider: () => null,
    );
    final control = adapter.control(
      CalendarControl(
        service: 'create_event',
        entityId: 'calendar.family',
        event: CalendarEvent(
          id: 'local:1',
          calendarEntity: 'calendar.family',
          summary: 'Quote "test"',
          start: DateTime(2026, 11, 2, 9),
          end: DateTime(2026, 11, 2, 10),
          allDay: false,
          location: 'Home',
          description: '',
        ),
      ),
    );
    final source = transport.scriptContaining('callService');
    expect(source, contains('create_event'));
    expect(source, contains('Quote'));
    expect(source, contains('2026-11-02T09:00:00'));
    transport.respondLast('callService', null);
    await control;
    adapter.dispose();
    bridge.detach();
    store.dispose();
  });

  test('control delete_event sends uid only', () async {
    final transport = FakeBridgeTransport();
    final store = HaStatesStore();
    final bridge = await testBridge(transport, store);
    final adapter = HaCalendarAdapter(
      store: store,
      bridge: bridge,
      requestProvider: () => null,
    );
    final control = adapter.control(
      const CalendarControl(
        service: 'delete_event',
        entityId: 'calendar.family',
        uid: 'real-uid-1',
      ),
    );
    final source = transport.scriptContaining('callService');
    expect(source, contains('delete_event'));
    expect(source, contains('real-uid-1'));
    expect(source, isNot(contains('summary')));
    transport.respondLast('callService', null);
    await control;
    adapter.dispose();
    bridge.detach();
    store.dispose();
  });

  test('goToToday selects today in the current month', () {
    final controller = _controller();
    controller.setMonth(2020, 1);
    controller.goToToday();
    final now = DateTime.now();
    expect(controller.selectedYear, now.year);
    expect(controller.selectedMonth, now.month);
    expect(
      controller.selectedDay,
      DateTime(now.year, now.month, now.day),
    );
  });

  testWidgets('calendar app shows grid, Today, Add, and no big digit',
      (tester) async {
    final controller = _controller();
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
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Add'), findsAtLeastNWidgets(1));
    expect(find.text('Today event'), findsOneWidget);
    // Big-digit check: no Text widget with a font size over 100.
    for (final element in find.byType(Text).evaluate()) {
      final widget = element.widget as Text;
      final size = widget.style?.fontSize;
      expect(size == null || size <= 100, isTrue);
    }
  });

  testWidgets('event row has inline edit and delete, no detail modal',
      (tester) async {
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1280,
            height: 800,
            child: CalendarAppView(calendarController: controller),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byTooltip('Edit event'), findsOneWidget);
    expect(find.byTooltip('Delete event'), findsOneWidget);
    // Tapping edit opens the Apple-style form, not a detail
    // modal: Cancel top-left, Save top-right, prefilled title.
    await tester.tap(find.byTooltip('Edit event'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Edit event'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Close'), findsNothing);
  });

  testWidgets('delete opens an Apple action sheet, Delete Event removes it',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1280,
            height: 800,
            child: CalendarAppView(calendarController: controller),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byTooltip('Delete event'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Event'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Delete Event'));
    await tester.pumpAndSettle();
    expect(controller.events, isEmpty);
  });

  testWidgets('tapping a day shows only that day, month arrows move months',
      (tester) async {
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1280,
            height: 800,
            child: CalendarAppView(calendarController: controller),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final now = DateTime.now();
    // Next month: the month title changes, today's event leaves.
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    final nextMonth = now.month == 12
        ? DateTime(now.year + 1, 1, 1)
        : DateTime(now.year, now.month + 1, 1);
    expect(controller.selectedMonth, nextMonth.month);
    expect(find.text('Today event'), findsNothing);
    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(controller.selectedMonth, now.month);
    expect(find.text('Today event'), findsOneWidget);
  });
}
