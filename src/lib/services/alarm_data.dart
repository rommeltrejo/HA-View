// Local device alarms. The alarm lives on the kiosk; HA only
// gets a trigger later, wired by the parent — nothing here
// calls HA services. Pure data + formatting, unit-testable.
// No sounds, no notifications: this file only models alarms.

/// One alarm: a minute of day, an optional label, on/off.
class Alarm {
  const Alarm({
    required this.id,
    required this.timeMinutes,
    this.label = '',
    this.enabled = true,
  });

  /// Unique id, opaque to the face. The controller generates it.
  final String id;

  /// Minute of day, 0..1439 (0 = 12:00 AM, 720 = 12:00 PM).
  final int timeMinutes;

  final String label;
  final bool enabled;

  Alarm copyWith({int? timeMinutes, String? label, bool? enabled}) =>
      Alarm(
        id: id,
        timeMinutes: timeMinutes ?? this.timeMinutes,
        label: label ?? this.label,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'timeMinutes': timeMinutes,
        'label': label,
        'enabled': enabled,
      };

  /// Strict parse: throws [ArgumentError] on an invalid map.
  /// Use tryFromJson / parseAlarmList when invalid entries
  /// must be dropped instead of throwing.
  factory Alarm.fromJson(Map<String, dynamic> json) {
    final alarm = Alarm.tryFromJson(json);
    if (alarm == null) {
      throw ArgumentError('Invalid alarm JSON: $json');
    }
    return alarm;
  }

  /// Tolerant parse: returns null for anything that is not a
  /// well-formed alarm map, never throws.
  ///
  /// Accepted: id a non-empty string; timeMinutes an int in
  /// 0..1439; label a string (missing/null means ''); enabled
  /// a bool (missing/null means true). Anything else -> null.
  static Alarm? tryFromJson(dynamic value) {
    if (value is! Map) return null;
    final id = value['id'];
    if (id is! String || id.isEmpty) return null;
    final timeMinutes = value['timeMinutes'];
    if (timeMinutes is! int || timeMinutes < 0 || timeMinutes > 1439) {
      return null;
    }
    final label = value['label'];
    if (label != null && label is! String) return null;
    final enabled = value['enabled'];
    if (enabled != null && enabled is! bool) return null;
    return Alarm(
      id: id,
      timeMinutes: timeMinutes,
      label: label as String? ?? '',
      enabled: enabled as bool? ?? true,
    );
  }

  /// Parses a JSON-decoded list, dropping invalid entries.
  /// Non-list input yields an empty list, never a throw.
  static List<Alarm> parseAlarmList(dynamic value) {
    if (value is! List) return [];
    return value.map(Alarm.tryFromJson).whereType<Alarm>().toList();
  }

  @override
  bool operator ==(Object other) =>
      other is Alarm &&
      other.id == id &&
      other.timeMinutes == timeMinutes &&
      other.label == label &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, timeMinutes, label, enabled);
}

/// "H:MM AM/PM" 12-hour time: 0 -> "12:00 AM",
/// 720 -> "12:00 PM", 780 -> "1:00 PM", 1439 -> "11:59 PM".
/// Out-of-range input is clamped to 0..1439.
String formatAlarmTime(int minutes) {
  final clamped = minutes.clamp(0, 1439);
  final hour24 = clamped ~/ 60;
  final minute = clamped % 60;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final period = hour24 < 12 ? 'AM' : 'PM';
  return '$hour12:${minute.toString().padLeft(2, '0')} $period';
}
