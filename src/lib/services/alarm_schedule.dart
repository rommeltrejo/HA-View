// Pure alarm scheduling math: when an alarm fires next.
// No platform code here, no plugin calls — unit-testable.
//
// Alarms and timers alert only while the app is open: there
// is no OS scheduling, so this file answers only "when" an
// alarm fires next (for the idle face) and how long a snooze
// lasts. Nothing here names an OS notification anymore.

/// How long a snooze lasts: 9 minutes, like Apple's alarms.
const Duration alarmSnoozeDuration = Duration(minutes: 9);

/// The next time an alarm at [timeMinutes] (minute of day,
/// 0..1439) fires after [now]: today at that time when it is
/// still ahead, otherwise tomorrow at that time. Out-of-range
/// input is clamped to 0..1439.
DateTime nextAlarmFireTime(int timeMinutes, DateTime now) {
  final clamped = timeMinutes.clamp(0, 1439);
  final today = DateTime(
    now.year,
    now.month,
    now.day,
    clamped ~/ 60,
    clamped % 60,
  );
  if (today.isAfter(now)) return today;
  return today.add(const Duration(days: 1));
}
