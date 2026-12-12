import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';
import 'package:ha_view/services/timer_seize.dart';
import 'fake_face_settings.dart';

CalendarEntity _cal(String id) =>
    CalendarEntity(entityId: id, name: id);

CalendarEvent _event(String cal, String summary) => CalendarEvent(
      id: '$cal-$summary',
      calendarEntity: cal,
      summary: summary,
      start: DateTime.utc(2026, 10, 29, 10),
      end: DateTime.utc(2026, 10, 29, 11),
      allDay: false,
      location: '',
    );

void main() {
  test('calendar: empty selection uses all, selection filters events', () {
    final controller = CalendarController();
    controller.setEntities([_cal('calendar.a'), _cal('calendar.b')]);
    controller.setEvents([_event('calendar.a', 'A'), _event('calendar.b', 'B')]);
    expect(controller.events.length, 2);
    controller.setSelectedCalendarIds({'calendar.b'});
    controller.setEvents([_event('calendar.a', 'A'), _event('calendar.b', 'B')]);
    expect(controller.events.map((e) => e.summary), ['B']);
    controller.setSelectedCalendarIds({});
    controller.setEvents([_event('calendar.a', 'A'), _event('calendar.b', 'B')]);
    expect(controller.events.length, 2);
  });

  test('calendar: empty selection caps at 8 readable calendars', () {
    final controller = CalendarController();
    controller.setEntities(
      List.generate(10, (i) => _cal('calendar.c$i')),
    );
    expect(controller.effectiveEntities.length, 8);
  });

  test('timer controller showOthers defaults false and toggles', () {
    final controller = TimerController();
    expect(controller.showOthers, isFalse);
    controller.setShowOthers(true);
    expect(controller.showOthers, isTrue);
  });

  test('timer seize does not arm when disabled', () async {
    final faces = FaceController(
      settings: FakeFaceSettings(),
      idleFaces: const [
        IdleFaceInfo(id: 'clock1', title: 'Clock'),
        IdleFaceInfo(id: 'timer', title: 'Timer'),
      ],
    );
    await faces.load();
    faces.goToHa();
    final timers = TimerController();
    final seize = TimerSeize(faces: faces, timers: timers);
    seize.enabled = false;
    seize.delay = const Duration(milliseconds: 10);
    timers.setTimers([
      TimerEntity(
        entityId: 'timer.eggs',
        name: 'Eggs',
        state: 'active',
        durationSeconds: 600,
        remainingSeconds: null,
        finishesAtMs: DateTime.now().millisecondsSinceEpoch + 600000,
      ),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(faces.currentId, 'ha');
    expect(seize.seized, isFalse);
    seize.dispose();
  });
}
