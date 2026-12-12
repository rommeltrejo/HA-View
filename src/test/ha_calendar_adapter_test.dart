import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/ha_bridge.dart';
import 'package:ha_view/services/ha_calendar_adapter.dart';
import 'package:ha_view/services/ha_states_store.dart';

import 'fake_bridge_transport.dart';

void main() {
  late FakeBridgeTransport transport;
  late HaStatesStore store;
  late HaBridge bridge;
  CalendarRequest? request;

  setUp(() async {
    transport = FakeBridgeTransport();
    store = HaStatesStore();
    bridge = await testBridge(transport, store);
    request = null;
  });

  tearDown(() {
    bridge.detach();
    store.dispose();
  });

  HaCalendarAdapter makePoller() {
    return HaCalendarAdapter(
      store: store,
      bridge: bridge,
      requestProvider: () => request,
    );
  }

  test('entities come from the store; no answer emits nothing', () async {
    final adapter = makePoller();
    final emissions = <int>[];
    final sub = adapter.entitiesStream.listen((e) => emissions.add(e.length));
    adapter.start();
    // The API list fetch is pending; fail it so only states count.
    transport.failLast('callApi', 'not_connected');
    await pumpEventQueue();
    expect(emissions, isEmpty);

    transport.injectSnapshot([
      haState('calendar.family', 'off', {'friendly_name': 'Family'}),
    ]);
    await pumpEventQueue();
    expect(emissions, [1]);

    await sub.cancel();
    adapter.dispose();
  });

  test('API calendar list adds entities the states read missed', () async {
    final adapter = makePoller();
    final emissions = <List<String>>[];
    final sub = adapter.entitiesStream.listen(
      (e) => emissions.add(e.map((c) => c.entityId).toList()),
    );
    adapter.start();
    transport.injectSnapshot([
      haState('calendar.family', 'off', {'friendly_name': 'Family'}),
    ]);
    await pumpEventQueue();

    transport.respondLast('callApi', [
      {'entity_id': 'calendar.family', 'name': 'Family'},
      {'entity_id': 'calendar.work', 'name': 'Work'},
    ]);
    await pumpEventQueue();
    expect(emissions.last.toSet(), {'calendar.family', 'calendar.work'});

    await sub.cancel();
    adapter.dispose();
  });

  test('events fetch flattens and parses HA calendar events', () async {
    request = CalendarRequest(
      key: 'june',
      start: DateTime.utc(2030, 6, 1),
      end: DateTime.utc(2030, 7, 1),
    );
    final adapter = makePoller();
    final events = <List<CalendarEvent>>[];
    final sub = adapter.eventsStream.listen(events.add);
    adapter.start();
    transport.injectSnapshot([
      haState('calendar.family', 'off', {'friendly_name': 'Family'}),
    ]);
    await pumpEventQueue();
    // Calendar list call first.
    transport.respondLast('callApi', [
      {'entity_id': 'calendar.family', 'name': 'Family'},
    ]);
    await pumpEventQueue();

    final fetch = adapter.checkNow(force: true);
    await pumpEventQueue();
    // checkNow refetches the API list, then events.
    transport.respondLast('callApi', [
      {'entity_id': 'calendar.family', 'name': 'Family'},
    ]);
    await pumpEventQueue();
    transport.respondLast('callApi', [
      {
        'uid': 'evt-1',
        'summary': 'Dentist',
        'start': {'dateTime': '2030-06-05T10:00:00-04:00'},
        'end': {'dateTime': '2030-06-05T11:00:00-04:00'},
        'location': 'Clinic',
        'description': '',
      },
      {
        'uid': 'evt-2',
        'summary': 'Holiday',
        'start': {'date': '2030-06-10'},
        'end': {'date': '2030-06-11'},
        'location': '',
        'description': '',
      },
    ]);
    await fetch;
    await pumpEventQueue();

    expect(events.last.length, 2);
    expect(events.last.map((e) => e.summary), containsAll(['Dentist', 'Holiday']));
    expect(events.last.firstWhere((e) => e.summary == 'Holiday').allDay, isTrue);

    await sub.cancel();
    adapter.dispose();
  });

  test('partial event failure emits events plus an error', () async {
    request = CalendarRequest(
      key: 'june',
      start: DateTime.utc(2030, 6, 1),
      end: DateTime.utc(2030, 7, 1),
    );
    final adapter = makePoller();
    final events = <int>[];
    final errors = <String>[];
    final subE = adapter.eventsStream.listen((e) => events.add(e.length));
    final subErr = adapter.errorStream.listen(errors.add);
    adapter.start();
    transport.injectSnapshot([
      haState('calendar.family', 'off'),
      haState('calendar.work', 'off'),
    ]);
    await pumpEventQueue();
    transport.respondLast('callApi', const []);
    await pumpEventQueue();

    final fetch = adapter.checkNow(force: true);
    await pumpEventQueue();
    transport.respondLast('callApi', const []);
    await pumpEventQueue();
    // First calendar (family) succeeds, second (work) fails.
    transport.respondLast('callApi', [
      {
        'uid': 'evt-1',
        'summary': 'Dentist',
        'start': {'dateTime': '2030-06-05T10:00:00-04:00'},
        'end': {'dateTime': '2030-06-05T11:00:00-04:00'},
      },
    ]);
    await pumpEventQueue();
    transport.failLast('callApi', 'boom');
    await fetch;
    await pumpEventQueue();

    expect(events.last, 1);
    expect(errors, contains('Home Assistant calendar request failed.'));

    await subE.cancel();
    await subErr.cancel();
    adapter.dispose();
  });

  test('control create_event sends all-day fields and refetches', () async {
    request = CalendarRequest(
      key: 'june',
      start: DateTime.utc(2030, 6, 1),
      end: DateTime.utc(2030, 7, 1),
    );
    final adapter = makePoller();
    adapter.start();
    transport.injectSnapshot([haState('calendar.family', 'off')]);
    await pumpEventQueue();
    transport.respondLast('callApi', const []);
    await pumpEventQueue();

    final control = adapter.control(
      CalendarControl(
        service: 'create_event',
        entityId: 'calendar.family',
        event: CalendarEvent(
          id: '',
          calendarEntity: 'calendar.family',
          summary: 'Trip',
          start: DateTime(2030, 6, 10),
          end: DateTime(2030, 6, 11),
          allDay: true,
          location: '',
          description: '',
        ),
      ),
    );
    final script = transport.scriptContaining('callService');
    expect(script, contains('create_event'));
    expect(script, contains('start_date'));
    expect(script, contains('2030-06-10'));
    expect(script, isNot(contains('start_date_time')));
    transport.respondLast('callService', null);
    await pumpEventQueue();
    // Refetch after control.
    transport.respondLast('callApi', const []);
    await control;
    adapter.dispose();
  });
}
