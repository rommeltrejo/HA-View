import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/face_schedule.dart';

const known = ['clock1', 'clock2', 'flow', 'timer', 'weather'];

FaceSchedule _schedule({
  bool enabled = true,
  ScheduleStrategy strategy = ScheduleStrategy.rotation,
  List<FaceScheduleRule> rules = const [],
  int idleMs = 120000,
  int rotationMs = 300000,
  List<String> rotationFaces = const ['clock1', 'clock2', 'flow', 'timer'],
  String? pinnedFace,
}) {
  return FaceSchedule(
    enabled: enabled,
    strategy: strategy,
    rules: rules,
    idleMs: idleMs,
    rotationMs: rotationMs,
    rotationFaces: rotationFaces,
    pinnedFace: pinnedFace,
  );
}

void main() {
  test('defaults mirror the old day-schedule', () {
    final defaults = FaceSchedule.defaults(known);
    expect(defaults.enabled, isTrue);
    expect(defaults.strategy, ScheduleStrategy.rotation);
    expect(defaults.idleMs, 120000);
    expect(defaults.rotationMs, 300000);
    expect(defaults.rotationFaces,
        ['clock1', 'clock2', 'flow', 'timer']);
    expect(defaults.pinnedFace, isNull);
    expect(defaults.rules, isEmpty);
  });

  test('idle and rotation times must be 0.1 to 1440 minutes', () {
    expect(
      () => FaceSchedule.validate(_schedule(idleMs: 5999), known),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(_schedule(idleMs: 86400001), known),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(_schedule(rotationMs: 5999), known),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(_schedule(rotationMs: 86400001), known),
      throwsArgumentError,
    );
    expect(
      FaceSchedule.validate(_schedule(idleMs: 6000), known).idleMs,
      6000,
    );
  });

  test('rotation faces must be unique, ordered, known, never HA', () {
    expect(
      () => FaceSchedule.validate(_schedule(rotationFaces: []), known),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(
        _schedule(rotationFaces: ['clock1', 'clock1']),
        known,
      ),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(
        _schedule(rotationFaces: ['clock1', 'nope']),
        known,
      ),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(
        _schedule(rotationFaces: ['clock1', 'ha']),
        known,
      ),
      throwsArgumentError,
    );
  });

  test('pinned face must be null or a known face', () {
    expect(
      FaceSchedule.validate(_schedule(pinnedFace: 'flow'), known)
          .pinnedFace,
      'flow',
    );
    expect(
      () => FaceSchedule.validate(_schedule(pinnedFace: 'nope'), known),
      throwsArgumentError,
    );
  });

  test('daily rules need HH:MM, a known face, no duplicate times',
      () {
    const daily = ScheduleStrategy.daily;
    expect(
      () => FaceSchedule.validate(
        _schedule(strategy: daily, rules: const []),
        known,
      ),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(
        _schedule(
          strategy: daily,
          rules: const [FaceScheduleRule(time: '9:00', mode: 'clock1')],
        ),
        known,
      ),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(
        _schedule(
          strategy: daily,
          rules: const [FaceScheduleRule(time: '09:00', mode: 'nope')],
        ),
        known,
      ),
      throwsArgumentError,
    );
    expect(
      () => FaceSchedule.validate(
        _schedule(
          strategy: daily,
          rules: const [
            FaceScheduleRule(time: '09:00', mode: 'clock1'),
            FaceScheduleRule(time: '09:00', mode: 'clock2'),
          ],
        ),
        known,
      ),
      throwsArgumentError,
    );
    final validated = FaceSchedule.validate(
      _schedule(
        strategy: daily,
        rules: const [
          FaceScheduleRule(time: '22:00', mode: 'flow'),
          FaceScheduleRule(time: '07:00', mode: 'clock1'),
        ],
      ),
      known,
    );
    expect(
      validated.rules.map((rule) => rule.time).toList(),
      ['07:00', '22:00'],
    );
  });

  test('faceAt picks the latest rule at or before now, wrapping days',
      () {
    final schedule = FaceSchedule.validate(
      _schedule(
        strategy: ScheduleStrategy.daily,
        rules: const [
          FaceScheduleRule(time: '07:00', mode: 'clock1'),
          FaceScheduleRule(time: '22:00', mode: 'flow'),
        ],
      ),
      known,
    );
    expect(schedule.faceAt(DateTime(2026, 10, 28, 12)), 'clock1');
    expect(schedule.faceAt(DateTime(2026, 10, 28, 23)), 'flow');
    // Before the first rule of the day, the previous day's last
    // rule applies.
    expect(schedule.faceAt(DateTime(2026, 10, 28, 3)), 'flow');
    // Rotation strategy and disabled schedules have no daily face.
    expect(_schedule().faceAt(DateTime(2026, 10, 28, 12)), isNull);
    expect(
      _schedule(enabled: false, strategy: ScheduleStrategy.daily)
          .faceAt(DateTime(2026, 10, 28, 12)),
      isNull,
    );
  });

  test('nextBoundary is today\'s next rule, else tomorrow\'s first',
      () {
    final schedule = FaceSchedule.validate(
      _schedule(
        strategy: ScheduleStrategy.daily,
        rules: const [
          FaceScheduleRule(time: '07:00', mode: 'clock1'),
          FaceScheduleRule(time: '22:00', mode: 'flow'),
        ],
      ),
      known,
    );
    expect(
      schedule.nextBoundary(DateTime(2026, 10, 28, 12)),
      DateTime(2026, 10, 28, 22),
    );
    expect(
      schedule.nextBoundary(DateTime(2026, 10, 28, 23)),
      DateTime(2026, 10, 29, 7),
    );
    expect(_schedule().nextBoundary(DateTime(2026, 10, 28, 12)), isNull);
  });

  test('fromJson accepts old dashboard mode and falls back on junk',
      () {
    final parsed = FaceSchedule.fromJson({
      'enabled': true,
      'strategy': 'daily',
      'rules': [
        {'time': '08:00', 'mode': 'dashboard'},
      ],
      'idleMs': 60000,
      'rotationMs': 120000,
      'rotationFaces': ['clock1'],
      'pinnedFace': null,
    }, known);
    expect(parsed.rules.single.mode, 'ha');
    expect(FaceSchedule.fromJson('junk', known).idleMs, 120000);
    expect(FaceSchedule.fromJson(null, known).rotationFaces,
        ['clock1', 'clock2', 'flow', 'timer']);
  });

  test('toJson round-trips through fromJson', () {
    final schedule = FaceSchedule.validate(
      _schedule(
        strategy: ScheduleStrategy.daily,
        rules: const [FaceScheduleRule(time: '07:00', mode: 'ha')],
        pinnedFace: 'flow',
      ),
      known,
    );
    final restored = FaceSchedule.fromJson(schedule.toJson(), known);
    expect(restored.strategy, ScheduleStrategy.daily);
    expect(restored.rules.single.mode, 'ha');
    expect(restored.pinnedFace, 'flow');
  });
}
