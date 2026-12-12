import 'dart:convert';
import 'app_log.dart';
import 'dart:math' as math;

/// Timer entities from Home Assistant, mirroring the old desktop
/// timer-data normalization. Pure functions, unit-testable.
///
/// HA timer states: 'idle', 'active', 'paused'. Attributes:
/// duration and remaining as "H:MM:SS" or "MM:SS" (or seconds),
/// finishes_at as an ISO timestamp for active timers.
class TimerEntity {
  const TimerEntity({
    required this.entityId,
    required this.name,
    required this.state,
    required this.durationSeconds,
    required this.remainingSeconds,
    required this.finishesAtMs,
  });

  final String entityId;
  final String name;
  final String state;
  final double? durationSeconds;
  final double? remainingSeconds;
  final int? finishesAtMs;

  bool get isActive => state == 'active';
  bool get isPaused => state == 'paused';
}

/// Parses an HA duration ("0:15:00", "15:00") or seconds into seconds.
double? parseDuration(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is! String) return null;
  final parts = value.split(':').map(double.tryParse).toList();
  if (parts.length == 3 && parts.every((part) => part != null)) {
    return parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
  }
  if (parts.length == 2 && parts.every((part) => part != null)) {
    return parts[0]! * 60 + parts[1]!;
  }
  return null;
}

TimerEntity? normalizeTimer(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^timer\.[a-z0-9_]+$').hasMatch(entityId) ||
      state is! String) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  int? finishesAtMs;
  final finishesAt = attrs['finishes_at'];
  if (finishesAt is String) {
    final parsed = DateTime.tryParse(finishesAt);
    if (parsed != null) finishesAtMs = parsed.millisecondsSinceEpoch;
  }
  final friendlyName = attrs['friendly_name'];
  return TimerEntity(
    entityId: entityId,
    name: friendlyName is String && friendlyName.isNotEmpty
        ? friendlyName
        : entityId,
    state: state,
    durationSeconds: parseDuration(attrs['duration']),
    remainingSeconds: parseDuration(attrs['remaining']),
    finishesAtMs: finishesAtMs,
  );
}

/// Parses the adapter's JSON string into timer entities. Non-JSON,
/// non-list, or unusable entries yield an empty list, never a throw.
List<TimerEntity> parseTimerStates(dynamic value) {
  if (value is! String) return [];
  try {
    final decoded = jsonDecode(value);
    if (decoded is! List) return [];
    return decoded
      .whereType<Map<String, dynamic>>()
      .map(normalizeTimer)
      .whereType<TimerEntity>()
      .toList();
  } catch (e) {
    AppLog.warn('timer', 'timer states parse failed', e);
    return [];
  }
}

/// Duration for HA's timer.start service: "H:MM:SS".
/// Seconds are rounded up to whole seconds; zero or negative
/// durations are not valid starts.
String formatServiceDuration(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final secs = total % 60;
  String pad(int value) => value.toString().padLeft(2, '0');
  return '$hours:${pad(minutes)}:${pad(secs)}';
}

/// All timers, soonest-ending first: active by finishes_at, then
/// paused by remaining, then idle by id.
List<TimerEntity> selectTimers(List<TimerEntity> timers) {
  int rank(TimerEntity timer) =>
      timer.isActive ? 0 : timer.isPaused ? 1 : 2;
  final sorted = List<TimerEntity>.of(timers);
  sorted.sort((a, b) {
    final rankDiff = rank(a) - rank(b);
    if (rankDiff != 0) return rankDiff;
    if (a.isActive) {
      return (a.finishesAtMs ?? 1 << 62) - (b.finishesAtMs ?? 1 << 62);
    }
    if (a.isPaused) {
      return (a.remainingSeconds ?? double.infinity)
        .compareTo(b.remainingSeconds ?? double.infinity);
    }
    return a.entityId.compareTo(b.entityId);
  });
  return sorted;
}

TimerEntity? primaryTimer(List<TimerEntity> timers) {
  final sorted = selectTimers(timers);
  final active = sorted.where((timer) => timer.isActive);
  if (active.isNotEmpty) return active.first;
  final paused = sorted.where((timer) => timer.isPaused);
  if (paused.isNotEmpty) return paused.first;
  return sorted.isEmpty ? null : sorted.first;
}

/// Seconds left at nowMs: live from finishes_at while active,
/// frozen while paused, duration while idle.
double? remainingAt(TimerEntity? timer, int nowMs) {
  if (timer == null) return null;
  if (timer.isActive && timer.finishesAtMs != null) {
    return math.max(0, (timer.finishesAtMs! - nowMs) / 1000);
  }
  if (timer.remainingSeconds != null) return timer.remainingSeconds;
  if (timer.durationSeconds != null) return timer.durationSeconds;
  return null;
}

/// Remaining fraction 0..1 for the ring, or null when unknown.
double? remainingFraction(TimerEntity? timer, int nowMs) {
  if (timer == null ||
      timer.durationSeconds == null ||
      timer.durationSeconds! <= 0) {
    return null;
  }
  final remaining = remainingAt(timer, nowMs);
  if (remaining == null) return null;
  return math.min(1, math.max(0, remaining / timer.durationSeconds!));
}

/// Apple's timer style: whole minutes rounded up, seconds under a minute.
String formatRemaining(double? seconds) {
  if (seconds == null || !seconds.isFinite) return '';
  if (seconds < 60) return '${seconds.ceil()} SEC';
  return '${(seconds / 60).ceil()} MIN';
}

/// Clock-style remaining for lists: 14:32, or 1:05:22 over an hour.
String formatClock(double? seconds) {
  if (seconds == null || !seconds.isFinite) return '';
  final total = math.max(0, seconds.floor());
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final secs = total % 60;
  String pad(int value) => value.toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:${pad(minutes)}:${pad(secs)}'
      : '$minutes:${pad(secs)}';
}

/// Whether a timer snapshot should arm the delayed seize: a timer
/// became active (started or resumed) or became paused. Steady states
/// do not re-arm; a snapshot with no live timer never arms.
bool shouldArmSeize({
  required bool prevActive,
  required bool prevPaused,
  required bool nextActive,
  required bool nextPaused,
}) {
  return (nextActive && !prevActive) || (nextPaused && !prevPaused);
}
