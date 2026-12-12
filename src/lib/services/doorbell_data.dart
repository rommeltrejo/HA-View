/// One HA binary_sensor with device_class 'doorbell' or 'motion'.
/// Normalization is pure and unit-testable. No events are
/// synthesized: a sensor shows only what Home Assistant actually
/// reports. Camera entities are out of scope for this face's list.
class DoorbellSensor {
  const DoorbellSensor({
    required this.entityId,
    required this.name,
    required this.isActive,
    required this.deviceClass,
    this.lastChanged,
  });

  final String entityId;
  final String name;

  /// True when the HA state is 'on' (ringing / motion detected).
  final bool isActive;
  final String deviceClass;
  final DateTime? lastChanged;

  /// Display state: ringing for a doorbell, motion detected for a
  /// motion sensor, clear when off.
  String get stateLabel {
    if (!isActive) return 'Clear';
    return deviceClass == 'motion' ? 'Motion detected' : 'Ringing';
  }
}

String _asString(dynamic value) => value is String ? value : '';

DateTime? _parseTime(dynamic value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}

/// Accepts only binary_sensor entities with device_class
/// 'doorbell' or 'motion' and state 'on' or 'off'. The name comes
/// from friendly_name, falling back to the entity id. lastChanged
/// comes from last_changed, falling back to last_updated.
DoorbellSensor? normalizeDoorbell(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^binary_sensor\.[a-z0-9_]+$').hasMatch(entityId) ||
      state is! String ||
      (state != 'on' && state != 'off')) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map ? attributes : const {};
  final deviceClass = _asString(attrs['device_class']);
  if (deviceClass != 'doorbell' && deviceClass != 'motion') {
    return null;
  }
  final friendlyName = _asString(attrs['friendly_name']);
  final lastChanged =
      _parseTime(entity['last_changed']) ?? _parseTime(entity['last_updated']);
  return DoorbellSensor(
    entityId: entityId,
    name: friendlyName.isNotEmpty ? friendlyName : entityId,
    isActive: state == 'on',
    deviceClass: deviceClass,
    lastChanged: lastChanged,
  );
}
