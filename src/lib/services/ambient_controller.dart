import 'dart:async';
import 'app_clock.dart';

import 'package:flutter/material.dart';

/// Ambient: far/near and the dimmed Clock AOD.
///
/// Two states only, not continuous distance. "Far" and
/// "near" are derived from interaction: any touch, mouse, or
/// key activity (and HA dashboard activity, via the app
/// shell's dashboard callback) counts as near; after
/// [farAfter] with no interaction the presentation goes far;
/// after [aodAfter] it goes to the dimmed Clock AOD. The
/// device proximity sensor, when the hardware has one, also
/// holds near while someone is at the screen (see
/// [setProximityNear]). Nothing here is persisted: far/near/
/// AOD state is derived on every evaluation, and a restart
/// starts near.
///
/// Far and AOD are PRESENTATIONS, not face switches (
/// rule: Home stays on the picked face until the user swipes).
/// The far view shows the current face's title and essentials
/// only; the AOD shows the clock only. Waking (any activity)
/// returns to the last face in full detail — never to a
/// different face.
///
/// The AOD also dims the screen itself where the hardware
/// allows (BrightnessController: Android window brightness,
/// Windows WMI/DDC-CI), and its widget renders warm,
/// low-luminance text on black as the always-on fallback.
/// It never goes dark: HomeView's answer is 0.3 nits staying
/// visible as a face, and this AOD mirrors that — visible at
/// all times, dimmest and warmest during the night hours
/// (see [AodNightHours]).
enum AmbientMode {
  /// Full detail: the current face, as before.
  near,

  /// Simple: big clock/title plus at most 2 essentials.
  far,

  /// Dimmed Clock only, drifting a few percent every minute
  /// (pixel-shift against burn-in).
  aod,
}

/// Night hours for the dimmed Clock AOD: the hours when the AOD
/// renders at its warmest, lowest light. The clock itself stays
/// visible through the night — night hours never turn the
/// screen off, and the default AOD is the dimmed Clock, not
/// screen off.
///
/// Stored as ONE SharedPreferences key, `aodNightHours`, in
/// "start-end" 24-hour form (default "22-7": 22:00 to 07:00).
/// Start == end means an empty night window (no night hours),
/// never all-day night. Invalid stored values fall back to the
/// default instead of crashing startup.
class AodNightHours {
  const AodNightHours({required this.startHour, required this.endHour});

  /// Default night hours: 22:00–07:00.
  static const AodNightHours defaults = AodNightHours(
    startHour: 22,
    endHour: 7,
  );

  /// The single SharedPreferences key for this setting.
  static const String storageKey = 'aodNightHours';

  final int startHour;
  final int endHour;

  String toStorage() => '$startHour-$endHour';

  static AodNightHours fromStorage(String? stored) {
    if (stored == null) return defaults;
    final parts = stored.split('-');
    if (parts.length != 2) return defaults;
    final start = int.tryParse(parts[0]);
    final end = int.tryParse(parts[1]);
    if (start == null || end == null) return defaults;
    if (start < 0 || start > 23 || end < 0 || end > 23) {
      return defaults;
    }
    return AodNightHours(startHour: start, endHour: end);
  }

  /// True when [now] falls in the night window. Handles the
  /// overnight wrap (start > end: from start to midnight and
  /// midnight to end); a start == end window is empty.
  bool isNightAt(DateTime now) {
    if (startHour == endHour) return false;
    final hour = now.hour;
    if (startHour < endHour) {
      return hour >= startHour && hour < endHour;
    }
    return hour >= startHour || hour < endHour;
  }

  @override
  bool operator ==(Object other) =>
      other is AodNightHours &&
      other.startHour == startHour &&
      other.endHour == endHour;

  @override
  int get hashCode => Object.hash(startHour, endHour);
}

/// Pixel-shift offsets for the AOD clock, as fractions of the
/// screen size (0.02 = 2% — "a few percent"). The clock steps
/// to the next offset once a minute, cycling through 9
/// positions, so it never sits on the same pixels for long
/// (burn-in avoidance) and never drifts far from centre.
const List<Offset> aodDriftOffsets = [
  Offset(0, 0),
  Offset(0.01, 0),
  Offset(0.02, 0),
  Offset(0.02, 0.01),
  Offset(0.01, 0.02),
  Offset(0, 0.02),
  Offset(-0.01, 0.01),
  Offset(-0.02, 0),
  Offset(-0.01, -0.01),
];

/// The drift offset for [minutesSinceAod] whole minutes spent in
/// AOD. Pure, so the widget and tests agree exactly.
Offset aodDriftForMinutes(int minutesSinceAod) {
  if (minutesSinceAod < 0) return Offset.zero;
  return aodDriftOffsets[minutesSinceAod % aodDriftOffsets.length];
}

class AmbientController extends ChangeNotifier {
  AmbientController({
    this.farAfter = const Duration(minutes: 2),
    this.aodAfter = const Duration(minutes: 10),
    DateTime? initialActivity,
    this._clock = const SystemClock(),
  }) : _lastActivity = initialActivity ?? _clock.now();

  final AppClock _clock;

  /// No interaction for this long -> far view. Matches the old
  /// desktop idle default (2 minutes); not a user setting.
  final Duration farAfter;

  /// No interaction for this long -> dimmed Clock AOD. Longer
  /// than [farAfter] by design: far comes first, AOD second.
  final Duration aodAfter;

  DateTime _lastActivity;
  Timer? _timer;

  DateTime get lastActivity => _lastActivity;

  /// The mode at [now], derived from idle time only. Pure
  /// apart from reading [_lastActivity]: the shell calls
  /// this (or listens to [mode] after [tick]) to pick the
  /// presentation, and tests call it directly with fake
  /// times.
  /// Device proximity reading, set by the shell from the
  /// platform proximity sensor. Near holds the near
  /// presentation (someone is at the screen); far releases
  /// to idle timing. Devices without a sensor never set it.
  bool _proximityNear = false;

  bool get proximityNear => _proximityNear;

  /// Set the proximity reading. Near counts as activity;
  /// the flip to far restarts the idle clock so the fall to
  /// far/AOD starts from the flip, not from a stale idle
  /// time.
  void setProximityNear(bool near, [DateTime? now]) {
    if (_proximityNear == near) return;
    _proximityNear = near;
    final effectiveNow = now ?? _clock.now();
    _lastActivity = effectiveNow;
    final next = modeAt(effectiveNow);
    if (next != _mode) {
      _mode = next;
      notifyListeners();
    }
  }

  AmbientMode modeAt(DateTime now) {
    if (_proximityNear) return AmbientMode.near;
    final idle = now.difference(_lastActivity);
    if (idle >= aodAfter) return AmbientMode.aod;
    if (idle >= farAfter) return AmbientMode.far;
    return AmbientMode.near;
  }

  void _refreshMode() {
    final next = mode;
    if (next != _mode) {
      _mode = next;
      notifyListeners();
    }
  }

  /// The current mode, evaluated against the real clock.
  AmbientMode get mode => modeAt(_clock.now());

  /// When AOD started for the current idle stretch: the moment
  /// idle reached [aodAfter]. Null when not in AOD. Derived
  /// from [_lastActivity], not stored anywhere.
  DateTime? get aodSince {
    if (mode != AmbientMode.aod) return null;
    return _lastActivity.add(aodAfter);
  }

  /// The AOD clock drift at [now]: a few percent, stepping
  /// once a minute since AOD started. Zero when not in AOD.
  Offset driftAt(DateTime now) {
    final since = _lastActivity.add(aodAfter);
    if (now.isBefore(since)) return Offset.zero;
    return aodDriftForMinutes(now.difference(since).inMinutes);
  }

  /// Record touch/mouse/key/dashboard activity: back to near
  /// immediately, whatever the previous presentation was. The
  /// wake itself is just this call — the AOD/far widget that
  /// receives the tap is a full-screen cover, so the tap is
  /// consumed there and never also presses a face control
  /// underneath (see DimmedClockAod / FarFaceView).
  void recordActivity([DateTime? now]) {
    final effectiveNow = now ?? _clock.now();
    _lastActivity = effectiveNow;
    // Notify only when the presentation actually changes
    // (far/AOD -> near). Activity while already near only
    // moves the idle clock; rebuilding the shell for it
    // churned the widget tree under the HA WebView and
    // could pull keyboard focus out of a dashboard text
    // field on Windows.
    final next = modeAt(effectiveNow);
    if (next != _mode) {
      _mode = next;
      notifyListeners();
    }
  }

  /// Re-evaluate the mode against the real clock and notify
  /// only when it changed, so the shell rebuilds exactly at
  /// the far and AOD boundaries.
  void tick() {
    _refreshMode();
  }

  AmbientMode _mode = AmbientMode.near;

  /// Start the periodic re-evaluation (every 15 seconds: far
  /// and AOD boundaries are minutes apart, so this granularity
  /// is plenty, and the AOD clock itself ticks on its own).
  /// The shell calls this once; tests drive [modeAt]/[tick]
  /// directly and never need the timer.
  void start() {
    _timer?.cancel();
    _mode = mode;
    _timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => tick(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
