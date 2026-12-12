import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/timer_data.dart';

TimerEntity _timer({
  String id = 'timer.eggs',
  String state = 'idle',
  double? duration = 600,
  double? remaining,
  int? finishesAt,
}) {
  return TimerEntity(
    entityId: id,
    name: id,
    state: state,
    durationSeconds: duration,
    remainingSeconds: remaining,
    finishesAtMs: finishesAt,
  );
}

void main() {
  test('parseDuration handles H:MM:SS, MM:SS, and seconds', () {
    expect(parseDuration('0:10:00'), 600);
    expect(parseDuration('10:00'), 600);
    expect(parseDuration(90), 90);
    expect(parseDuration('bogus'), isNull);
    expect(parseDuration(null), isNull);
  });

  test('normalizeTimer rejects non-timer entities', () {
    expect(
      normalizeTimer({'entity_id': 'light.kitchen', 'state': 'on'}),
      isNull,
    );
    expect(
      normalizeTimer({'entity_id': 'timer.eggs', 'state': 'idle'}),
      isNotNull,
    );
  });

  test('selectTimers orders active, then paused, then idle', () {
    final timers = selectTimers([
      _timer(id: 'timer.idle', state: 'idle'),
      _timer(id: 'timer.paused', state: 'paused', remaining: 120),
      _timer(id: 'timer.active', state: 'active', finishesAt: 1000),
    ]);
    expect(
      timers.map((timer) => timer.entityId).toList(),
      ['timer.active', 'timer.paused', 'timer.idle'],
    );
  });

  test('primary prefers active, then paused, then first', () {
    expect(
      primaryTimer([
        _timer(id: 'timer.idle', state: 'idle'),
        _timer(id: 'timer.paused', state: 'paused'),
      ])!
          .entityId,
      'timer.paused',
    );
    expect(primaryTimer([]), isNull);
  });

  test('remainingAt uses finishes_at while active, frozen while paused',
      () {
    final active = _timer(state: 'active', finishesAt: 100000);
    expect(remainingAt(active, 90000), 10);
    expect(remainingAt(active, 200000), 0);
    final paused = _timer(state: 'paused', remaining: 42);
    expect(remainingAt(paused, 200000), 42);
    final idle = _timer(state: 'idle', duration: 600);
    expect(remainingAt(idle, 200000), 600);
  });

  test('remainingFraction is remaining over duration, clamped', () {
    final timer = _timer(state: 'paused', duration: 600, remaining: 150);
    expect(remainingFraction(timer, 0), 0.25);
    expect(remainingFraction(null, 0), isNull);
    expect(
      remainingFraction(_timer(state: 'idle', duration: 0), 0),
      isNull,
    );
  });

  test('formatRemaining rounds minutes up, seconds under a minute', () {
    expect(formatRemaining(30), '30 SEC');
    expect(formatRemaining(61), '2 MIN');
    expect(formatRemaining(600), '10 MIN');
    expect(formatRemaining(null), '');
  });

  test('formatClock uses H:MM:SS over an hour, M:SS under', () {
    expect(formatClock(872), '14:32');
    expect(formatClock(3922), '1:05:22');
  });

  test('shouldArmSeize only on transitions to active or paused', () {
    expect(
      shouldArmSeize(
        prevActive: false,
        prevPaused: false,
        nextActive: true,
        nextPaused: false,
      ),
      isTrue,
    );
    expect(
      shouldArmSeize(
        prevActive: true,
        prevPaused: false,
        nextActive: true,
        nextPaused: false,
      ),
      isFalse,
    );
    expect(
      shouldArmSeize(
        prevActive: false,
        prevPaused: false,
        nextActive: false,
        nextPaused: false,
      ),
      isFalse,
    );
    expect(
      shouldArmSeize(
        prevActive: false,
        prevPaused: false,
        nextActive: false,
        nextPaused: true,
      ),
      isTrue,
    );
  });

  test('parseTimerStates handles JSON, non-JSON, and non-list', () {
    final parsed = parseTimerStates(
      '[{"entity_id":"timer.eggs","state":"idle","attributes":{"duration":"0:10:00"}}]',
    );
    expect(parsed.length, 1);
    expect(parsed.first.durationSeconds, 600);
    expect(parseTimerStates('not json'), isEmpty);
    expect(parseTimerStates(42), isEmpty);
  });
}
