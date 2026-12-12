import 'package:flutter/material.dart';
import 'app_clock.dart';

import 'alarm_data.dart';
import 'alarm_schedule.dart';

/// Holds the Alarms face's alarms. Local to the kiosk; nothing
/// here calls HA services, plays sounds, or posts notifications.
///
/// Persistence is the parent's job: the parent loads the saved
/// list with setAlarms (and saved snoozes with setSnoozes) and
/// saves both whenever this notifies. The looping tone is the
/// parent's job too — this class only
/// answers which alarm, if any, is firing right now.
class AlarmController extends ChangeNotifier {
  AlarmController({this._clock = const SystemClock()});

  final AppClock _clock;
  List<Alarm> _alarms = [];
  int _nextId = 0;

  /// Dismissed alarm ids, keyed by the date string they were
  /// dismissed on ('2026-10-29'). A dismissal lasts only that
  /// day: the same alarm fires again the next day.
  final Map<String, String> _dismissedOn = {};

  /// Snoozed alarm ids, keyed by when the snooze fires. A
  /// snooze is set by snoozeActive and lasts until it fires
  /// (or the alarm is dismissed, which ends the chain).
  /// While a snooze is pending the alarm's regular minute is
  /// suppressed, so the alert goes away until the snooze
  /// fires. Snoozes are wall-clock times: they survive an app
  /// restart when the parent persists them.
  final Map<String, DateTime> _snoozedUntil = {};

  /// Alarms sorted by time of day. Unmodifiable.
  List<Alarm> get alarms {
    final sorted = List<Alarm>.of(_alarms)
    ..sort((a, b) => a.timeMinutes.compareTo(b.timeMinutes));
    return List.unmodifiable(sorted);
  }

  /// Replaces the list (sorted on read). Prunes dismissal
  /// records for alarms that no longer exist. Notifies only
  /// if the effective list changed.
  void setAlarms(List<Alarm> alarms) {
    final next = List<Alarm>.of(alarms)
    ..sort((a, b) => a.timeMinutes.compareTo(b.timeMinutes));
    _dismissedOn.removeWhere(
      (id, _) => !next.any((alarm) => alarm.id == id),
    );
    _snoozedUntil.removeWhere(
      (id, _) => !next.any((alarm) => alarm.id == id),
    );
    if (!_same(next)) {
      _alarms = next;
      notifyListeners();
    }
  }

  /// The live snoozes: alarm id to the time the snooze fires.
  /// Unmodifiable.
  Map<String, DateTime> get snoozes => Map.unmodifiable(_snoozedUntil);

  /// Replaces the snooze map, dropping snoozes for alarms that
  /// no longer exist and snoozes whose firing window already
  /// passed. Notifies only if the effective map changed.
  void setSnoozes(Map<String, DateTime> snoozes) {
    final now = _clock.now();
    final next = <String, DateTime>{};
    for (final entry in snoozes.entries) {
      if (!_alarms.any((alarm) => alarm.id == entry.key)) continue;
      if (entry.value.add(const Duration(seconds: 60)).isBefore(now)) {
        continue;
      }
      next[entry.key] = entry.value;
    }
    if (!_sameSnoozes(next)) {
      _snoozedUntil
      ..clear()
      ..addAll(next);
      notifyListeners();
    }
  }

  /// Adds an enabled alarm. Throws [RangeError] when
  /// [timeMinutes] is outside 0..1439 — the view validates
  /// input before calling this.
  Alarm addAlarm({required int timeMinutes, String label = ''}) {
    if (timeMinutes < 0 || timeMinutes > 1439) {
      throw RangeError.range(timeMinutes, 0, 1439, 'timeMinutes');
    }
    final alarm = Alarm(
      id: 'alarm_${_clock.now().millisecondsSinceEpoch}_${_nextId++}',
      timeMinutes: timeMinutes,
      label: label,
    );
    _alarms = [..._alarms, alarm];
    notifyListeners();
    return alarm;
  }

  /// Changes an alarm's time and/or label. Throws [RangeError]
  /// when [timeMinutes] is outside 0..1439 — the view validates
  /// input before calling this. A no-op (no notify) when the
  /// alarm is absent or nothing changes.
  void updateAlarm(String id, {int? timeMinutes, String? label}) {
    if (timeMinutes != null && (timeMinutes < 0 || timeMinutes > 1439)) {
      throw RangeError.range(timeMinutes, 0, 1439, 'timeMinutes');
    }
    final index = _alarms.indexWhere((alarm) => alarm.id == id);
    if (index < 0) return;
    final current = _alarms[index];
    final updated = current.copyWith(
      timeMinutes: timeMinutes ?? current.timeMinutes,
      label: label ?? current.label,
    );
    if (updated == current) return;
    _alarms = List<Alarm>.of(_alarms)..[index] = updated;
    if (timeMinutes != null && timeMinutes != current.timeMinutes) {
      // A new time is a new alarm: today's dismissal and any
      // pending snooze no longer apply.
      _dismissedOn.remove(id);
      _snoozedUntil.remove(id);
    }
    notifyListeners();
  }

  /// Removes an alarm. A no-op (no notify) when absent.
  void removeAlarm(String id) {
    if (!_alarms.any((alarm) => alarm.id == id)) return;
    _alarms = _alarms.where((alarm) => alarm.id != id).toList();
    _dismissedOn.remove(id);
    _snoozedUntil.remove(id);
    notifyListeners();
  }

  /// Flips an alarm on/off. A no-op (no notify) when absent
  /// or already in the requested state.
  void toggleAlarm(String id, bool enabled) {
    final index = _alarms.indexWhere((alarm) => alarm.id == id);
    if (index < 0 || _alarms[index].enabled == enabled) return;
    final updated = List<Alarm>.of(_alarms)
    ..[index] = _alarms[index].copyWith(enabled: enabled);
    _alarms = updated;
    notifyListeners();
  }

  /// The first enabled alarm firing at [now]'s minute that
  /// has not been dismissed today, or null. Alarms are
  /// sorted, so "first" is the earliest firing alarm.
  ///
  /// A snooze takes precedence over the alarm's regular
  /// minute: while a snooze is pending the alarm is silent,
  /// and when the snooze time arrives the alarm fires again
  /// for one minute. A dismiss ends the snooze chain.
  Alarm? activeAlarmAt(DateTime now) {
    final minute = now.hour * 60 + now.minute;
    final today = _dateString(now);
    for (final alarm in alarms) {
      if (!alarm.enabled) continue;
      final snoozedUntil = _snoozedUntil[alarm.id];
      if (snoozedUntil != null) {
        // Snooze firing window: one minute from the snooze
        // time. Dismissed-today still wins: a dismiss after a
        // snooze fired ends the chain for today.
        if (_dismissedOn[alarm.id] == today) continue;
        if (!now.isBefore(snoozedUntil) &&
            now.isBefore(snoozedUntil.add(const Duration(seconds: 60)))) {
          return alarm;
        }
        // Pending snooze: the regular minute stays silent.
        if (now.isBefore(snoozedUntil)) continue;
        // Window passed unfired: the snooze is spent.
        _snoozedUntil.remove(alarm.id);
      }
      if (alarm.timeMinutes != minute) continue;
      if (_dismissedOn[alarm.id] == today) continue;
      return alarm;
    }
    return null;
  }

  /// Snoozes every alarm active right now for
  /// [alarmSnoozeDuration] (9 minutes). The alert goes away
  /// until the snooze fires. A no-op when no alarm is active.
  /// The parent persists the snooze. [now] is injectable for
  /// tests; the face always passes the real current time.
  /// All active alarms snooze, not just the first: two alarms
  /// at the same minute must both go quiet on one tap, or the
  /// second keeps ringing and the button looks dead.
  void snoozeActive([DateTime? now]) {
    final at = now ?? _clock.now();
    var snoozedAny = false;
    Alarm? active;
    while ((active = activeAlarmAt(at)) != null) {
      _snoozedUntil[active!.id] = at.add(alarmSnoozeDuration);
      snoozedAny = true;
    }
    if (snoozedAny) notifyListeners();
  }

  /// Marks every alarm active right now dismissed for today, so
  /// none of them fires again today. Ends any snooze chain.
  /// A no-op when no alarm is active. The face's Dismiss
  /// button calls this. [now] is injectable for tests.
  /// All active alarms dismiss, not just the first: two alarms
  /// at the same minute must both stop on one tap, or the
  /// second keeps ringing and the button looks dead.
  void dismissActive([DateTime? now]) {
    final at = now ?? _clock.now();
    var dismissedAny = false;
    Alarm? active;
    while ((active = activeAlarmAt(at)) != null) {
      _dismissedOn[active!.id] = _dateString(at);
      _snoozedUntil.remove(active.id);
      dismissedAny = true;
    }
    if (dismissedAny) notifyListeners();
  }

  static String _dateString(DateTime now) =>
      '${now.year}-${now.month}-${now.day}';

  bool _same(List<Alarm> next) {
    if (next.length != _alarms.length) return false;
    final current = alarms;
    for (var i = 0; i < next.length; i++) {
      if (next[i] != current[i]) return false;
    }
    return true;
  }

  bool _sameSnoozes(Map<String, DateTime> next) {
    if (next.length != _snoozedUntil.length) return false;
    for (final entry in next.entries) {
      if (_snoozedUntil[entry.key] != entry.value) return false;
    }
    return true;
  }
}
