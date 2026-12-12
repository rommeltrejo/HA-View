/// Find My normalization: HA person.* and device_tracker.* entities
/// only. Pure functions, unit-testable. No person is ever invented:
/// an entity that does not match the id pattern or has no usable
/// state is dropped, and battery / last-seen fields that are
/// missing or out of range become null instead of a guess.
library;

class FindMyPerson {
  const FindMyPerson({
    required this.entityId,
    required this.name,
    required this.state,
    required this.battery,
    required this.lastSeen,
  });

  final String entityId;
  final String name;
  final String state;

  /// Battery percentage, 0-100, or null when not reported.
  final double? battery;

  /// Last change (else last update) reported by HA, or null.
  final DateTime? lastSeen;
}

bool _isNumber(dynamic value) => value is num && value.isFinite;

double? _asDouble(dynamic value) =>
    _isNumber(value) ? (value as num).toDouble() : null;

String _asString(dynamic value) => value is String ? value : '';

/// Returns null for anything that is not a person.* or
/// device_tracker.* entity with a non-empty string state.
FindMyPerson? normalizeFindMy(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^(person|device_tracker)\.[a-z0-9_]+$')
        .hasMatch(entityId) ||
      state is! String ||
      state.isEmpty) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final friendlyName = _asString(attrs['friendly_name']);
  final batteryRaw = attrs.containsKey('battery_level')
      ? attrs['battery_level']
      : attrs['battery'];
  final battery = _asDouble(batteryRaw);
  DateTime? lastSeen;
  for (final key in const ['last_changed', 'last_updated']) {
    final raw = entity[key];
    if (raw is String) {
      lastSeen = DateTime.tryParse(raw);
      if (lastSeen != null) break;
    }
  }
  return FindMyPerson(
    entityId: entityId,
    name: friendlyName.isNotEmpty ? friendlyName : entityId,
    state: state,
    battery: battery != null && battery >= 0 && battery <= 100
        ? battery
        : null,
    lastSeen: lastSeen,
  );
}

/// Display label for a raw HA state: 'home' and 'not_home' get
/// plain-language labels; any other state (a zone name) is shown
/// as reported.
String findMyStateLabel(String state) {
  switch (state) {
    case 'home':
      return 'Home';
    case 'not_home':
      return 'Away';
    default:
      return state;
  }
}
