import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';

void main() {
  test('stale selection falls back to all calendars, not empty', () {
    final controller = CalendarController();
    controller.setEntities([
      const CalendarEntity(entityId: 'calendar.work', name: 'Work'),
    ]);
    controller.setSelectedCalendarIds({'calendar.renamed'});
    expect(controller.effectiveEntities.length, 1);
    expect(controller.effectiveEntities.first.entityId, 'calendar.work');
  });

  test('entitiesLoaded is false until first entity poll', () {
    final controller = CalendarController();
    expect(controller.entitiesLoaded, isFalse);
    controller.setEntities([]);
    expect(controller.entitiesLoaded, isTrue);
    expect(controller.entities, isEmpty);
  });
}
