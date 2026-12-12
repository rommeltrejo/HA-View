// World Clock helpers. Pure functions, unit-testable. No HA data:
// these faces are local to the kiosk.
//
// TIMEZONE APPROACH — READ THIS BEFORE CHANGING IT:
// Dart's SDK has no IANA timezone database, and this project has
// no timezone package (adding one would be a new pub dependency,
// which is out of scope for this face). So zones outside the
// curated map below are NOT converted: timeInZone falls back to
// UTC for them, and isSupportedZone reports that honestly so the
// view can say so instead of showing a wrong time as fact.
//
// DST : the offsets in kWorldClockOffsetsMinutes are
// STANDARD-time offsets, but timeInZone no longer uses them raw.
// offsetMinutesAt adds one hour while daylight saving is in
// effect, using the real transition rules for each supported
// DST zone (US, EU, and Sydney rules below — not a hand-extended
// map). El Salvador, UTC, and Tokyo never shift. A future pass
// could still replace this with a real tz database, but the
// 10-zone rules here are tested at winter, summer, and both
// transitions, so they are not a silent approximation.

/// IANA zone ids this face can actually convert, with their
/// standard-time offset from UTC in minutes.
const Map<String, int> kWorldClockOffsetsMinutes = {
  'UTC': 0,
  'America/New_York': -300,
  'America/Chicago': -360,
  'America/Denver': -420,
  'America/Los_Angeles': -480,
  'America/El_Salvador': -360,
  'Europe/London': 0,
  'Europe/Paris': 60,
  'Asia/Tokyo': 540,
  'Australia/Sydney': 600,
};

/// True for 'UTC' or a string matching
/// ^[A-Za-z]+/[A-Za-z0-9_+\-]+$ — one region, one slash, one
/// city/area part. This is a shape check only: it does NOT prove
/// the zone exists in the IANA database, and it does NOT prove
/// the face can convert it (see isSupportedZone).
bool isValidZone(String id) {
  if (id == 'UTC') return true;
  return RegExp(r'^[A-Za-z]+/[A-Za-z0-9_+\-]+$').hasMatch(id);
}

/// True when timeInZone can convert this zone from the curated
/// offset map, rather than falling back to UTC.
bool isSupportedZone(String id) => kWorldClockOffsetsMinutes.containsKey(id);

/// The city part of a zone id, underscores turned into spaces:
/// 'America/New_York' -> 'New York', 'UTC' -> 'UTC'.
String zoneLabel(String id) {
  if (id == 'UTC') return 'UTC';
  final city = id.split('/').last;
  return city.replaceAll('_', ' ');
}

DateTime _nthSunday(int year, int month, int n) {
  final first = DateTime.utc(year, month, 1);
  // Dart weekday: Monday=1 .. Sunday=7.
  final toSunday = (7 - first.weekday) % 7;
  return DateTime.utc(year, month, 1 + toSunday + (n - 1) * 7);
}

DateTime _lastSunday(int year, int month) {
  final firstOfNext = month == 12
      ? DateTime.utc(year + 1, 1, 1)
      : DateTime.utc(year, month + 1, 1);
  final lastDay = firstOfNext.subtract(const Duration(days: 1));
  return lastDay.subtract(Duration(days: lastDay.weekday % 7));
}

/// True when daylight saving is in effect in [zoneId] at the
/// UTC instant [nowUtc]. Only supported DST zones ever return
/// true: US zones (2nd Sunday in March 02:00 standard time to
/// 1st Sunday in November 02:00 daylight time), London/Paris
/// (last Sunday in March 01:00 UTC to last Sunday in October
/// 01:00 UTC), and Sydney (1st Sunday in October 02:00 standard
/// time to 1st Sunday in April 03:00 daylight time, southern
/// hemisphere, so the season spans the year boundary).
bool isDaylightSavingAt(DateTime nowUtc, String zoneId) {
  final utc = nowUtc.toUtc();
  const usZones = {
    'America/New_York',
    'America/Chicago',
    'America/Denver',
    'America/Los_Angeles',
  };
  if (usZones.contains(zoneId)) {
    final standard = kWorldClockOffsetsMinutes[zoneId]!;
    // 02:00 local standard -> UTC; 02:00 local daylight -> UTC.
    final start = _nthSunday(utc.year, 3, 2).add(
      Duration(minutes: -standard + 120),
    );
    final end = _nthSunday(utc.year, 11, 1).add(
      Duration(minutes: -(standard + 60) + 120),
    );
    return !utc.isBefore(start) && utc.isBefore(end);
  }
  if (zoneId == 'Europe/London' || zoneId == 'Europe/Paris') {
    final start = _lastSunday(utc.year, 3).add(const Duration(hours: 1));
    final end = _lastSunday(utc.year, 10).add(const Duration(hours: 1));
    return !utc.isBefore(start) && utc.isBefore(end);
  }
  if (zoneId == 'Australia/Sydney') {
    // Check both seasons that could contain this instant.
    for (final seasonStartYear in [utc.year - 1, utc.year]) {
      // Both transitions land at 16:00 UTC on the Saturday
      // before the Sunday they are named for: 02:00 AEST
      // (+10) and 03:00 AEDT (+11) both convert to 16:00 UTC
      // the previous day, which is 8 hours before the Sunday
      // 00:00 UTC date returned by _nthSunday.
      final start = _nthSunday(seasonStartYear, 10, 1).subtract(
        const Duration(hours: 8),
      );
      final end = _nthSunday(seasonStartYear + 1, 4, 1).subtract(
        const Duration(hours: 8),
      );
      if (!utc.isBefore(start) && utc.isBefore(end)) return true;
    }
    return false;
  }
  return false;
}

/// Total offset from UTC in minutes for [zoneId] at [nowUtc]:
/// standard offset plus 60 while DST is in effect. Unsupported
/// zones fall back to 0 (see the header comment).
int offsetMinutesAt(DateTime nowUtc, String zoneId) {
  final standard = kWorldClockOffsetsMinutes[zoneId];
  if (standard == null) return 0;
  return standard + (isDaylightSavingAt(nowUtc, zoneId) ? 60 : 0);
}

/// Local time in [zoneId] for the UTC instant [nowUtc].
///
/// The result keeps its UTC flag: it is the wall-clock reading in
/// the zone, expressed as a UTC DateTime, so callers can format
/// its hour/minute fields directly. Zones outside the curated
/// map fall back to UTC (offset 0) — see the header comment and
/// isSupportedZone; callers that must not show a fallback as a
/// real local time should check isSupportedZone first.
DateTime timeInZone(DateTime nowUtc, String zoneId) {
  return nowUtc.toUtc().add(
    Duration(minutes: offsetMinutesAt(nowUtc, zoneId)),
  );
}

/// Day (06:00–17:59 local) or night in [zoneId] at [nowUtc],
/// for the day/night indication on the World Clock screen.
/// Uses the zone's own wall-clock hour, so DST is already
/// accounted for through timeInZone.
bool isDaytimeInZone(DateTime nowUtc, String zoneId) {
  final hour = timeInZone(nowUtc, zoneId).hour;
  return hour >= 6 && hour < 18;
}

/// Offset of [zoneId] relative to the device's local time at
/// [now], formatted like the World Clock face photo:
/// '+3:00', '-5:00', '+5:30'. DST is already in the zone
/// offset via offsetMinutesAt; the local offset comes from
/// the device clock, so the label is always relative to
/// where the kiosk sits, never to a fixed reference city.
String offsetLabelVsLocal(DateTime now, String zoneId) {
  final diff =
      offsetMinutesAt(now.toUtc(), zoneId) - now.timeZoneOffset.inMinutes;
  final sign = diff < 0 ? '-' : '+';
  final abs = diff.abs();
  return '$sign${abs ~/ 60}:${(abs % 60).toString().padLeft(2, '0')}';
}

/// Day label for [zoneId] relative to the device's local date:
/// 'Today', 'Tomorrow', or 'Yesterday', like the face photo.
/// The zone date comes from timeInZone, so DST is accounted
/// for; other differences (only possible with extreme zones
/// outside the curated map) fall back to the zone's date.
String dayLabelVsLocal(DateTime now, String zoneId) {
  final zoneDate = timeInZone(now.toUtc(), zoneId);
  final localDay = DateTime(now.year, now.month, now.day);
  final zoneDay = DateTime(zoneDate.year, zoneDate.month, zoneDate.day);
  final diff = zoneDay.difference(localDay).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  return '${zoneDate.month}/${zoneDate.day}';
}
