/// One HA binary_sensor with device_class 'smoke', 'gas', or
/// 'carbon_monoxide'. Normalization is pure and unit-testable.
/// No alerts are synthesized: a sensor shows only what Home
/// Assistant actually reports.
class SafetySensor {
  const SafetySensor({
    required this.entityId,
    required this.name,
    required this.isAlert,
    required this.deviceClass,
    this.lastChanged,
  });

  final String entityId;
  final String name;

  /// True when the HA state is 'on' (smoke / gas / CO detected).
  final bool isAlert;
  final String deviceClass;
  final DateTime? lastChanged;

  /// Display state: ALERT when on, clear when off.
  String get stateLabel => isAlert ? 'ALERT' : 'Clear';
}

String _asString(dynamic value) => value is String ? value : '';

DateTime? _parseTime(dynamic value) {
  if (value is! String) return null;
  return DateTime.tryParse(value);
}

/// Accepts only binary_sensor entities with device_class 'smoke',
/// 'gas', or 'carbon_monoxide' and state 'on' or 'off'. The name
/// comes from friendly_name, falling back to the entity id.
/// lastChanged comes from last_changed, falling back to
/// last_updated.
SafetySensor? normalizeSafety(Map<String, dynamic> entity) {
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
  if (deviceClass != 'smoke' &&
      deviceClass != 'gas' &&
      deviceClass != 'carbon_monoxide') {
    return null;
  }
  final friendlyName = _asString(attrs['friendly_name']);
  final lastChanged =
      _parseTime(entity['last_changed']) ?? _parseTime(entity['last_updated']);
  return SafetySensor(
    entityId: entityId,
    name: friendlyName.isNotEmpty ? friendlyName : entityId,
    isAlert: state == 'on',
    deviceClass: deviceClass,
    lastChanged: lastChanged,
  );
}
