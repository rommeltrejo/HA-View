import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/doorbell_controller.dart';
import 'package:ha_view/services/doorbell_data.dart';
import 'package:ha_view/services/safety_controller.dart';
import 'package:ha_view/services/safety_data.dart';

Map<String, dynamic> _doorbell({
  String id = 'binary_sensor.front_doorbell',
  String state = 'on',
  String deviceClass = 'doorbell',
  String? lastChanged,
  String? lastUpdated,
}) {
  return {
    'entity_id': id,
    'state': state,
    'attributes': {
      'friendly_name': 'Front Doorbell',
      'device_class': deviceClass,
    },
    'last_changed': lastChanged,
    'last_updated': lastUpdated,
  };
}

Map<String, dynamic> _safety({
  String id = 'binary_sensor.kitchen_smoke',
  String state = 'on',
  String deviceClass = 'smoke',
  String? lastChanged,
  String? lastUpdated,
}) {
  return {
    'entity_id': id,
    'state': state,
    'attributes': {
      'friendly_name': 'Kitchen Smoke',
      'device_class': deviceClass,
    },
    'last_changed': lastChanged,
    'last_updated': lastUpdated,
  };
}

void main() {
  group('normalizeDoorbell', () {
    test('valid doorbell on is active, motion off is clear', () {
      final ringing = normalizeDoorbell(_doorbell())!;
      expect(ringing.entityId, 'binary_sensor.front_doorbell');
      expect(ringing.name, 'Front Doorbell');
      expect(ringing.isActive, isTrue);
      expect(ringing.deviceClass, 'doorbell');
      expect(ringing.stateLabel, 'Ringing');

      final motion = normalizeDoorbell(
        _doorbell(
          id: 'binary_sensor.hall_motion',
          state: 'off',
          deviceClass: 'motion',
        ),
      )!;
      expect(motion.isActive, isFalse);
      expect(motion.stateLabel, 'Clear');
      expect(
        normalizeDoorbell(
          _doorbell(state: 'on', deviceClass: 'motion'),
        )!.stateLabel,
        'Motion detected',
      );
    });

    test('name falls back to entity id', () {
      final sensor = normalizeDoorbell({
        'entity_id': 'binary_sensor.porch',
        'state': 'off',
        'attributes': {'device_class': 'doorbell'},
      })!;
      expect(sensor.name, 'binary_sensor.porch');
    });

    test('wrong device_class rejected', () {
      expect(
        normalizeDoorbell(_doorbell(deviceClass: 'smoke')),
        isNull,
      );
      expect(
        normalizeDoorbell(_doorbell(deviceClass: 'occupancy')),
        isNull,
      );
      expect(normalizeDoorbell(_doorbell(id: 'sensor.front_doorbell')), isNull);
      expect(
        normalizeDoorbell(_doorbell(id: 'binary_sensor.front-doorbell')),
        isNull,
      );
    });

    test('bad state rejected', () {
      expect(normalizeDoorbell(_doorbell(state: 'unavailable')), isNull);
      expect(normalizeDoorbell(_doorbell(state: 'unknown')), isNull);
      expect(normalizeDoorbell(_doorbell(state: '')), isNull);
    });

    test('lastChanged prefers last_changed, falls back to last_updated',
        () {
      expect(
        normalizeDoorbell(
          _doorbell(
            lastChanged: '2026-10-29T10:00:00Z',
            lastUpdated: '2026-10-29T11:00:00Z',
          ),
        )!.lastChanged,
        DateTime.parse('2026-10-29T10:00:00Z'),
      );
      expect(
        normalizeDoorbell(
          _doorbell(lastUpdated: '2026-10-29T11:30:00Z'),
        )!.lastChanged,
        DateTime.parse('2026-10-29T11:30:00Z'),
      );
      expect(normalizeDoorbell(_doorbell())!.lastChanged, isNull);
      // An unparseable last_changed falls back to last_updated.
      expect(
        normalizeDoorbell(
          _doorbell(
            lastChanged: 'not-a-date',
            lastUpdated: '2026-10-29T12:00:00Z',
          ),
        )!.lastChanged,
        DateTime.parse('2026-10-29T12:00:00Z'),
      );
    });
  });

  group('normalizeSafety', () {
    test('valid smoke on is an alert, gas off is clear', () {
      final smoke = normalizeSafety(_safety())!;
      expect(smoke.entityId, 'binary_sensor.kitchen_smoke');
      expect(smoke.name, 'Kitchen Smoke');
      expect(smoke.isAlert, isTrue);
      expect(smoke.deviceClass, 'smoke');
      expect(smoke.stateLabel, 'ALERT');

      final gas = normalizeSafety(
        _safety(
          id: 'binary_sensor.basement_gas',
          state: 'off',
          deviceClass: 'gas',
        ),
      )!;
      expect(gas.isAlert, isFalse);
      expect(gas.stateLabel, 'Clear');

      expect(
        normalizeSafety(
          _safety(deviceClass: 'carbon_monoxide'),
        )!.isAlert,
        isTrue,
      );
    });

    test('name falls back to entity id', () {
      final sensor = normalizeSafety({
        'entity_id': 'binary_sensor.hall_co',
        'state': 'off',
        'attributes': {'device_class': 'carbon_monoxide'},
      })!;
      expect(sensor.name, 'binary_sensor.hall_co');
    });

    test('wrong device_class rejected', () {
      expect(normalizeSafety(_safety(deviceClass: 'doorbell')), isNull);
      expect(normalizeSafety(_safety(deviceClass: 'motion')), isNull);
      expect(normalizeSafety(_safety(id: 'sensor.kitchen_smoke')), isNull);
    });

    test('bad state rejected', () {
      expect(normalizeSafety(_safety(state: 'unavailable')), isNull);
      expect(normalizeSafety(_safety(state: 'unknown')), isNull);
    });

    test('lastChanged prefers last_changed, falls back to last_updated',
        () {
      expect(
        normalizeSafety(
          _safety(
            lastChanged: '2026-10-29T10:00:00Z',
            lastUpdated: '2026-10-29T11:00:00Z',
          ),
        )!.lastChanged,
        DateTime.parse('2026-10-29T10:00:00Z'),
      );
      expect(
        normalizeSafety(_safety(lastUpdated: '2026-10-29T11:30:00Z'))!
            .lastChanged,
        DateTime.parse('2026-10-29T11:30:00Z'),
      );
      expect(normalizeSafety(_safety())!.lastChanged, isNull);
    });
  });

  group('DoorbellController', () {
    test('setStates normalizes, sorts by name, and reports flags', () {
      final controller = DoorbellController();
      expect(controller.available, isFalse);
      expect(controller.hasActive, isFalse);

      var notified = 0;
      controller.addListener(() => notified++);
      controller.setStates([
        _doorbell(
          id: 'binary_sensor.z_motion',
          state: 'off',
          deviceClass: 'motion',
        ),
        // Rejected: wrong device_class.
        _doorbell(deviceClass: 'smoke'),
        // Rejected: bad state.
        _doorbell(state: 'unavailable'),
        _doorbell(),
      ]);
      // Friendly names are both 'Front Doorbell' in the helper, so
      // override by using distinct entities below; here the sort
      // is stable by name then entity id.
      expect(controller.available, isTrue);
      expect(controller.hasActive, isTrue);
      expect(notified, 1);
      expect(controller.sensors.length, 2);

      controller.setStates([
        {
          'entity_id': 'binary_sensor.zebra',
          'state': 'off',
          'attributes': {
            'friendly_name': 'Zebra',
            'device_class': 'motion',
          },
        },
        {
          'entity_id': 'binary_sensor.apple',
          'state': 'off',
          'attributes': {
            'friendly_name': 'Apple',
            'device_class': 'doorbell',
          },
        },
      ]);
      expect(
        controller.sensors.map((s) => s.name).toList(),
        ['Apple', 'Zebra'],
      );
      expect(controller.hasActive, isFalse);
    });

    test('empty setStates clears availability', () {
      final controller = DoorbellController();
      controller.setStates([_doorbell()]);
      expect(controller.available, isTrue);
      controller.setStates([]);
      expect(controller.available, isFalse);
      expect(controller.sensors, isEmpty);
    });
  });

  group('SafetyController', () {
    test('setStates normalizes, sorts by name, and reports flags', () {
      final controller = SafetyController();
      expect(controller.available, isFalse);
      expect(controller.hasAlert, isFalse);

      var notified = 0;
      controller.addListener(() => notified++);
      controller.setStates([
        _safety(state: 'off'),
        // Rejected: wrong device_class.
        _safety(deviceClass: 'doorbell'),
        // Rejected: bad state.
        _safety(state: 'unknown'),
        {
          'entity_id': 'binary_sensor.basement_co',
          'state': 'on',
          'attributes': {
            'friendly_name': 'Basement CO',
            'device_class': 'carbon_monoxide',
          },
        },
      ]);
      expect(controller.available, isTrue);
      expect(controller.hasAlert, isTrue);
      expect(notified, 1);
      expect(
        controller.sensors.map((s) => s.name).toList(),
        ['Basement CO', 'Kitchen Smoke'],
      );
    });

    test('empty setStates clears availability', () {
      final controller = SafetyController();
      controller.setStates([_safety()]);
      expect(controller.available, isTrue);
      controller.setStates([]);
      expect(controller.available, isFalse);
      expect(controller.sensors, isEmpty);
    });
  });
}
