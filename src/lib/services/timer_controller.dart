import 'package:flutter/material.dart';
import 'app_clock.dart';

import 'timer_data.dart';

/// Holds the latest timer snapshot from the HA face WebView, and the
/// control callback the HA face wires to the WebView. Notifies
/// listeners (the Timer face and the seize logic) on every snapshot.
///
/// Control is user-initiated only (Pause/Resume/Cancel buttons on the
/// Timer face). Optimistic feedback: the local snapshot is updated
/// immediately, and the next poll reconciles it — mirroring the old
/// face's optimistic control handling.
///
/// A timer that finishes is latched in [finished] until dismissed:
/// the snapshot flips active to idle when HA reports the finish,
/// and the face holds "Done" on it instead of showing the idle
/// duration again. A cancel is not a finish: cancelling from the
/// app removes the timer from the snapshot first, so no transition
/// is seen, and a timer cancelled from HA itself still had minutes
/// left, which the finish check below rejects.
class TimerController extends ChangeNotifier {
  TimerController({this._clock = const SystemClock()});

  final AppClock _clock;
  /// Called when the user taps a timer control. The HA face implements
  /// it by evaluating the timer control JS in the WebView.
  void Function(String service, String entityId)? onControl;

  /// Called when the user starts a new timer from the app. The HA
  /// face implements it by evaluating the timer start JS (with a
  /// duration) in the WebView. Null until the HA face wires it.
  void Function(String entityId, int durationSeconds)? onStartTimer;

  List<TimerEntity> _timers = [];
  List<TimerEntity> get timers => List.unmodifiable(_timers);

  /// Entity ids of timers that finished and have not been
  /// dismissed yet. Latched on the active-to-idle transition;
  /// a timer that was cancelled, paused, or never started
  /// never lands here.
  final Set<String> _finished = {};
  Set<String> get finished => Set.unmodifiable(_finished);

  // Other timers are hidden unless the user turns them on:
  // off by default (the 2026-10-25 decision, and the old
  // desktop default). main.dart overwrites this from the
  // stored setting at startup.
  bool _showOthers = false;

  bool get showOthers => _showOthers;

  void setShowOthers(bool value) {
    if (_showOthers == value) return;
    _showOthers = value;
    notifyListeners();
  }

  TimerEntity? get primary => primaryTimer(_timers);

  bool get hasActive => _timers.any((timer) => timer.isActive);
  bool get hasPaused => _timers.any((timer) => timer.isPaused);
  bool get hasLive => hasActive || hasPaused;

  void setTimers(List<TimerEntity> next) {
    final nowMs = _clock.now().millisecondsSinceEpoch;
    final previous = {for (final t in _timers) t.entityId: t};
    // A finish is an active timer going idle whose end was due
    // within one poll interval plus margin: at the last sighting
    // it had at most ~10 seconds left. A cancel from HA itself
    // still had minutes left, so it never latches. A timer the
    // app cancelled is already gone from _timers, so the
    // transition is never seen for it either.
    for (final timer in next) {
      if (!timer.isActive && timer.state == 'idle') {
        final was = previous[timer.entityId];
        if (was != null && was.isActive) {
          final dueInMs = (was.finishesAtMs ?? 1 << 62) - nowMs;
          final remaining = remainingAt(was, nowMs);
          if (dueInMs <= 10000 ||
              (remaining != null && remaining <= 10)) {
            _finished.add(timer.entityId);
          }
        }
      }
    }
    // A finished timer that HA no longer reports is gone too.
    _finished.retainAll(next.map((t) => t.entityId));
    _timers = List.of(next);
    notifyListeners();
  }

  /// The finished timers, as entities, in the order they
  /// finished (the set keeps insertion order).
  List<TimerEntity> get finishedTimers {
    final byId = {for (final t in _timers) t.entityId: t};
    return _finished
      .map((id) => byId[id])
      .whereType<TimerEntity>()
      .toList();
  }

  /// Clears one finished timer. The tone stops when the last
  /// finished timer is dismissed (main owns the tone).
  void dismissFinished(String entityId) {
    if (_finished.remove(entityId)) notifyListeners();
  }

  /// Clears every finished timer.
  void dismissAllFinished() {
    if (_finished.isEmpty) return;
    _finished.clear();
    notifyListeners();
  }

  /// Starts a new timer on an idle entity, for the given
  /// duration. Optimistic: the entity shows active immediately
  /// with its new finish time, and the next poll reconciles it.
  /// A no-op when the entity is not idle (or is unknown).
  /// The HA face implements the real start through
  /// [onStartTimer]; without it, this is a local preview only.
  void startTimer(String entityId, int durationSeconds) {
    final nowMs = _clock.now().millisecondsSinceEpoch;
    final current = _timers.where((t) => t.entityId == entityId);
    if (current.isEmpty || current.first.state != 'idle') return;
    if (durationSeconds <= 0) return;
    _timers = _timers
      .map(
          (t) => t.entityId == entityId
              ? TimerEntity(
                  entityId: t.entityId,
                  name: t.name,
                  state: 'active',
                  durationSeconds: durationSeconds.toDouble(),
                  remainingSeconds: durationSeconds.toDouble(),
                  finishesAtMs: nowMs + durationSeconds * 1000,
                )
              : t,
        )
      .toList();
    _finished.remove(entityId);
    notifyListeners();
    onStartTimer?.call(entityId, durationSeconds);
  }

  void control(String service, String entityId) {
    final timer = _timers.where((t) => t.entityId == entityId);
    if (timer.isEmpty) return;
    final current = timer.first;
    final nowMs = _clock.now().millisecondsSinceEpoch;
    if (service == 'pause' && current.isActive) {
      _timers = _timers
        .map(
            (t) => t.entityId == entityId
                ? TimerEntity(
                    entityId: t.entityId,
                    name: t.name,
                    state: 'paused',
                    durationSeconds: t.durationSeconds,
                    remainingSeconds: remainingAt(t, nowMs),
                    finishesAtMs: null,
                  )
                : t,
          )
        .toList();
    } else if (service == 'start' && current.isPaused) {
      final remaining = current.remainingSeconds ?? 0;
      _timers = _timers
        .map(
            (t) => t.entityId == entityId
                ? TimerEntity(
                    entityId: t.entityId,
                    name: t.name,
                    state: 'active',
                    durationSeconds: t.durationSeconds,
                    remainingSeconds: t.remainingSeconds,
                    finishesAtMs:
                        nowMs + (remaining * 1000).round(),
                  )
                : t,
          )
        .toList();
    } else if (service == 'cancel') {
      _timers = _timers.where((t) => t.entityId != entityId).toList();
      _finished.remove(entityId);
    } else {
      return;
    }
    notifyListeners();
    onControl?.call(service, entityId);
  }
}
