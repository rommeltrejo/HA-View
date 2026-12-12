import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/find_my_controller.dart';
import 'package:ha_view/services/find_my_data.dart';

Map<String, dynamic> _entity({
  String id = 'person.alex',
  String? state = 'home',
  Map<String, dynamic>? attributes,
  String? lastChanged,
  String? lastUpdated,
}) {
  return {
    'entity_id': id,
    'state': state,
    'attributes': attributes ?? {'friendly_name': 'Alex'},
    'last_changed': lastChanged,
    'last_updated': lastUpdated,
  };
}

void main() {
  test('normalize accepts a person entity', () {
    final person = normalizeFindMy(
      _entity(
        attributes: {'friendly_name': 'Alex', 'battery_level': 82},
        lastChanged: '2026-10-29T14:32:00+00:00',
      ),
    )!;
    expect(person.entityId, 'person.alex');
    expect(person.name, 'Alex');
    expect(person.state, 'home');
    expect(person.battery, 82);
    expect(person.lastSeen, isNotNull);
  });

  test('normalize accepts a device_tracker entity and zone states', () {
    final person = normalizeFindMy(
      _entity(
        id: 'device_tracker.phone',
        state: 'work',
        attributes: {'friendly_name': 'Phone', 'battery': 55.5},
      ),
    )!;
    expect(person.entityId, 'device_tracker.phone');
    expect(person.state, 'work');
    expect(person.battery, 55.5);
    expect(person.name, 'Phone');
  });

  test('normalize falls back to entity_id when no friendly_name', () {
    final person = normalizeFindMy(_entity(attributes: {}))!;
    expect(person.name, 'person.alex');
  });

  test('normalize rejects bad entity_ids and empty states', () {
    expect(normalizeFindMy(_entity(id: 'light.kitchen')), isNull);
    expect(normalizeFindMy(_entity(id: 'person.')), isNull);
    expect(normalizeFindMy(_entity(id: 'person.Alex')), isNull);
    expect(normalizeFindMy(_entity(id: 'Person.alex')), isNull);
    expect(normalizeFindMy(_entity(state: '')), isNull);
    expect(
      normalizeFindMy({'entity_id': 'person.alex', 'attributes': {}}),
      isNull,
    );
  });

  test('battery out of range or non-numeric becomes null', () {
    expect(
      normalizeFindMy(
        _entity(attributes: {'friendly_name': 'Alex', 'battery_level': 101}),
      )!
          .battery,
      isNull,
    );
    expect(
      normalizeFindMy(
        _entity(attributes: {'friendly_name': 'Alex', 'battery': -1}),
      )!
          .battery,
      isNull,
    );
    expect(
      normalizeFindMy(
        _entity(attributes: {'friendly_name': 'Alex', 'battery': 'high'}),
      )!
          .battery,
      isNull,
    );
    expect(
      normalizeFindMy(
        _entity(attributes: {'friendly_name': 'Alex', 'battery_level': 0}),
      )!
          .battery,
      0,
    );
    expect(
      normalizeFindMy(
        _entity(attributes: {'friendly_name': 'Alex', 'battery_level': 100}),
      )!
          .battery,
      100,
    );
  });

  test('lastSeen prefers last_changed, falls back to last_updated', () {
    final fromChanged = normalizeFindMy(
      _entity(
        lastChanged: '2026-10-29T14:32:00Z',
        lastUpdated: '2026-10-29T15:00:00Z',
      ),
    )!;
    expect(fromChanged.lastSeen!.hour, 14);
    final fromUpdated = normalizeFindMy(
      _entity(lastUpdated: '2026-10-29T15:00:00Z'),
    )!;
    expect(fromUpdated.lastSeen!.hour, 15);
    final unparseable = normalizeFindMy(
      _entity(lastChanged: 'not a date', lastUpdated: 'also not a date'),
    )!;
    expect(unparseable.lastSeen, isNull);
    final missing = normalizeFindMy(_entity())!;
    expect(missing.lastSeen, isNull);
  });

  test('state labels map home and not_home, pass zones through', () {
    expect(findMyStateLabel('home'), 'Home');
    expect(findMyStateLabel('not_home'), 'Away');
    expect(findMyStateLabel('work'), 'work');
  });

  test('controller setStates normalizes, sorts by name, reports available',
      () {
    final controller = FindMyController();
    expect(controller.available, isFalse);
    var notified = 0;
    controller.addListener(() => notified++);
    controller.setStates([
      _entity(id: 'person.zed', attributes: {'friendly_name': 'Zed'}),
      _entity(id: 'light.kitchen'),
      _entity(id: 'person.amy', attributes: {'friendly_name': 'Amy'}),
    ]);
    expect(notified, 1);
    expect(controller.available, isTrue);
    expect(
      controller.people.map((p) => p.name).toList(),
      ['Amy', 'Zed'],
    );
    controller.setStates([]);
    expect(controller.available, isFalse);
    expect(controller.people, isEmpty);
  });
}
