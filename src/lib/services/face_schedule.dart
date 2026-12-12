import 'app_log.dart';

/// Face schedule: the idle-presentation policy, mirroring the old
/// desktop day-schedule.js.
///
/// Navigation-inert since the navigation rework and no longer
/// edited by any Settings UI. Kept for stored-data compatibility:
/// FaceController reuses the stored rotation-faces list as the
/// Home swipe order when it covers every current face, and the
/// pinned face still lives here. Rotation interval, daily rules,
/// and idle time in this object have no effect on navigation.
///
/// Old defaults: enabled, rotation strategy, idle 2 minutes,
/// rotation 5 minutes, rotation faces = all idle faces except
/// weather, in registry order, no pinned face.
///
/// Validation mirrors the old validate(): idle and rotation times
/// between 6000 and 86400000 ms (0.1 to 1440 minutes), rotation
/// faces unique, ordered, known faces (never the HA face), pinned
/// face null or a known face, time-of-day rules as HH:MM times with
/// a known face (or the HA face) as mode, no duplicate times, and
/// an enabled daily strategy needs at least one rule.
///
/// The old rule mode 'dashboard' is the HA face here, stored as
/// 'ha' (fromJson still accepts 'dashboard' and normalises it).
///
/// Pure logic, no widgets or storage, so it is unit-testable.
/// Storage lives in SettingsStore; the controller owns the live copy.
class FaceScheduleRule {
  const FaceScheduleRule({required this.time, required this.mode});

  /// Local start time, HH:MM (24-hour).
  final String time;

  /// Face shown from this time: an idle face id, or 'ha' for the
  /// Home Assistant dashboard.
  final String mode;

  Map<String, dynamic> toJson() => {'time': time, 'mode': mode};

  static FaceScheduleRule fromJson(Map<String, dynamic> json) {
    final time = json['time'];
    final mode = json['mode'];
    if (time is! String || mode is! String) {
      throw ArgumentError('Each rule needs HH:MM local time and a face.');
    }
    return FaceScheduleRule(time: time, mode: mode);
  }
}

enum ScheduleStrategy { rotation, daily }

class FaceSchedule {
  const FaceSchedule({
    required this.enabled,
    required this.strategy,
    required this.rules,
    required this.idleMs,
    required this.rotationMs,
    required this.rotationFaces,
    required this.pinnedFace,
  });

  static const minMs = 6000;
  static const maxMs = 86400000;
  static const maxRules = 1440;

  /// The HA face id. It is never a rotation face and never appears
  /// in rotationFaces, but it is a valid rule mode and pinned face
  /// is never 'ha' (pinning means an idle face; the dashboard is
  /// always reachable by double-tap).
  static const haFaceId = 'ha';

  final bool enabled;
  final ScheduleStrategy strategy;
  final List<FaceScheduleRule> rules;
  final int idleMs;
  final int rotationMs;
  final List<String> rotationFaces;
  final String? pinnedFace;

  /// Defaults for a face list, in that list's order: every face
  /// except weather rotates, mirroring the old default.
  static FaceSchedule defaults(List<String> knownFaceIds) {
    return FaceSchedule(
      enabled: true,
      strategy: ScheduleStrategy.rotation,
      rules: const [],
      idleMs: 120000,
      rotationMs: 300000,
      rotationFaces:
          knownFaceIds.where((id) => id != 'weather').toList(),
      pinnedFace: null,
    );
  }

  static final _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  /// Validates a schedule against the known idle face ids and
  /// returns a normalised copy (rules sorted by time). Throws
  /// ArgumentError with a plain message on any violation, mirroring
  /// the old validate() errors.
  static FaceSchedule validate(
    FaceSchedule schedule,
    List<String> knownFaceIds,
  ) {
    if (schedule.idleMs < minMs || schedule.idleMs > maxMs) {
      throw ArgumentError(
        'Inactivity timer must be between 0.1 and 1440 minutes.',
      );
    }
    if (schedule.rotationMs < minMs || schedule.rotationMs > maxMs) {
      throw ArgumentError(
        'Rotation interval must be between 0.1 and 1440 minutes.',
      );
    }
    final rotationFaces = schedule.rotationFaces;
    if (rotationFaces.isEmpty ||
        rotationFaces.length > knownFaceIds.length ||
        rotationFaces.toSet().length != rotationFaces.length ||
        rotationFaces.any((id) => !knownFaceIds.contains(id))) {
      throw ArgumentError(
        'Choose unique ordered rotation faces (not Home Assistant).',
      );
    }
    if (schedule.rules.length > maxRules) {
      throw ArgumentError('Too many time-of-day rules (maximum 1440).');
    }
    final seenTimes = <String>{};
    final rules = schedule.rules.map((rule) {
      if (!_timePattern.hasMatch(rule.time) ||
          (rule.mode != haFaceId && !knownFaceIds.contains(rule.mode))) {
        throw ArgumentError(
          'Each rule needs HH:MM local time and a supported idle face.',
        );
      }
      if (!seenTimes.add(rule.time)) {
        throw ArgumentError('Duplicate time: ${rule.time}');
      }
      return rule;
    }).toList()
    ..sort((a, b) => a.time.compareTo(b.time));
    if (schedule.enabled &&
        schedule.strategy == ScheduleStrategy.daily &&
        rules.isEmpty) {
      throw ArgumentError('An enabled schedule needs at least one rule.');
    }
    final pinnedFace = schedule.pinnedFace;
    if (pinnedFace != null && !knownFaceIds.contains(pinnedFace)) {
      throw ArgumentError('Pinned face must be a known face.');
    }
    return FaceSchedule(
      enabled: schedule.enabled,
      strategy: schedule.strategy,
      rules: rules,
      idleMs: schedule.idleMs,
      rotationMs: schedule.rotationMs,
      rotationFaces: List.of(rotationFaces),
      pinnedFace: pinnedFace,
    );
  }

  /// Parses stored JSON. Anything unparseable or invalid falls back
  /// to defaults (with a stored pinned face kept when it is still
  /// known), so a corrupt schedule never blocks startup.
  static FaceSchedule fromJson(
    dynamic json,
    List<String> knownFaceIds,
  ) {
    final fallback = defaults(knownFaceIds);
    try {
      if (json is! Map<String, dynamic>) return fallback;
      final strategyRaw = json['strategy'];
      final strategy = strategyRaw == 'daily'
          ? ScheduleStrategy.daily
          : ScheduleStrategy.rotation;
      final rulesRaw = json['rules'];
      final rules = <FaceScheduleRule>[];
      if (rulesRaw is List) {
        for (final raw in rulesRaw) {
          if (raw is Map<String, dynamic>) {
            var rule = FaceScheduleRule.fromJson(raw);
            // Old stored 'dashboard' is this app's HA face.
            if (rule.mode == 'dashboard') {
              rule = FaceScheduleRule(time: rule.time, mode: haFaceId);
            }
            rules.add(rule);
          }
        }
      }
      final rotationRaw = json['rotationFaces'];
      final rotationFaces = rotationRaw is List
          ? rotationRaw.whereType<String>().toList()
          : fallback.rotationFaces;
      final pinnedRaw = json['pinnedFace'];
      final pinnedFace = pinnedRaw is String ? pinnedRaw : null;
      final candidate = FaceSchedule(
        enabled: json['enabled'] is bool
            ? json['enabled'] as bool
            : fallback.enabled,
        strategy: strategy,
        rules: rules,
        idleMs: json['idleMs'] is int
            ? json['idleMs'] as int
            : fallback.idleMs,
        rotationMs: json['rotationMs'] is int
            ? json['rotationMs'] as int
            : fallback.rotationMs,
        rotationFaces: rotationFaces,
        pinnedFace: pinnedFace,
      );
      return validate(candidate, knownFaceIds);
    } catch (e) {
      AppLog.warn('settings', 'face schedule parse failed', e);
      return fallback;
    }
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'strategy': strategy.name,
        'rules': rules.map((rule) => rule.toJson()).toList(),
        'idleMs': idleMs,
        'rotationMs': rotationMs,
        'rotationFaces': rotationFaces,
        'pinnedFace': pinnedFace,
      };

  FaceSchedule copyWith({
    bool? enabled,
    ScheduleStrategy? strategy,
    List<FaceScheduleRule>? rules,
    int? idleMs,
    int? rotationMs,
    List<String>? rotationFaces,
    String? pinnedFace,
    bool clearPinnedFace = false,
  }) {
    return FaceSchedule(
      enabled: enabled ?? this.enabled,
      strategy: strategy ?? this.strategy,
      rules: rules ?? this.rules,
      idleMs: idleMs ?? this.idleMs,
      rotationMs: rotationMs ?? this.rotationMs,
      rotationFaces: rotationFaces ?? this.rotationFaces,
      pinnedFace: clearPinnedFace ? null : (pinnedFace ?? this.pinnedFace),
    );
  }

  static int _minutesOf(String time) {
    final parts = time.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  /// The face a daily strategy shows at [now]: the latest rule at
  /// or before now, wrapping to the previous day's last rule before
  /// the first rule of the day. Null for the rotation strategy or
  /// when disabled — the caller then uses rotation instead.
  /// Mirrors the old day-schedule period() lookup.
  String? faceAt(DateTime now) {
    if (!enabled || strategy != ScheduleStrategy.daily || rules.isEmpty) {
      return null;
    }
    final nowMinutes = now.hour * 60 + now.minute;
    FaceScheduleRule? current;
    for (final rule in rules) {
      if (_minutesOf(rule.time) <= nowMinutes) current = rule;
    }
    return (current ?? rules.last).mode;
  }

  /// The next time a daily rule starts after [now]: today's next
  /// rule, or tomorrow's first rule. Null unless the daily strategy
  /// is enabled with rules.
  DateTime? nextBoundary(DateTime now) {
    if (!enabled || strategy != ScheduleStrategy.daily || rules.isEmpty) {
      return null;
    }
    final nowMinutes = now.hour * 60 + now.minute;
    for (final rule in rules) {
      final minutes = _minutesOf(rule.time);
      if (minutes > nowMinutes) {
        return DateTime(now.year, now.month, now.day,
            minutes ~/ 60, minutes % 60);
      }
    }
    final first = _minutesOf(rules.first.time);
    final tomorrow = now.add(const Duration(days: 1));
    return DateTime(tomorrow.year, tomorrow.month, tomorrow.day,
        first ~/ 60, first % 60);
  }
}
