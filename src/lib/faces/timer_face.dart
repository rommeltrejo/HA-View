import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/timer_controller.dart';
import '../services/timer_data.dart';
import '../widgets/app_back_gestures.dart';
import '../widgets/complication_tile.dart';

const _amber = Color(0xFFFF9F0A);

class TimerView extends StatefulWidget {
  const TimerView({
    super.key,
    required this.timerController,
    this.glance = false,
    this.onOpenApp,
    this.onBack,
  });

  final TimerController timerController;

  /// Glance: the face shows the single primary
  /// countdown only — the other-timers list is never shown,
  /// whatever showOthers says. False (the default) is the full
  /// Timer app view: primary + other timers + set/manage
  /// controls (Pause/Resume/Cancel on each timer's own row via
  /// the primary controls; timers themselves are created in HA).
  final bool glance;

  /// Working tap destination for the glance countdown tile (the
  /// Timer app). Null renders the glance without any tap
  /// affordance — never a dead tap. Ignored in the app view.
  final void Function()? onOpenApp;

  /// Back to the Apps Drawer, in the app view only. Null (and the glance)
  /// hides the back button.
  final VoidCallback? onBack;

  @override
  State<TimerView> createState() => _TimerViewState();
}

class _TimerViewState extends State<TimerView> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.timerController.addListener(_onChanged);
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    widget.timerController.removeListener(_onChanged);
    _timer.cancel();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  String _clock() {
    final hour = _now.hour % 12 == 0 ? 12 : _now.hour % 12;
    return '$hour:${_now.minute.toString().padLeft(2, '0')}';
  }

  /// The glance countdown is one tile tapping to the Timer app.
  /// Without a destination it renders plain — never a dead tap.
  /// The Pause/Cancel pills stay outside this tile, so they keep
  /// working as face controls in both modes.
  Widget _countdownTile(Widget child) {
    final onOpenApp = widget.onOpenApp;
    if (!widget.glance || onOpenApp == null) return child;
    return ComplicationTile(onTap: onOpenApp, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.timerController.primary;
    final finished = widget.timerController.finishedTimers;
    final finishedTimer = finished.isEmpty ? null : finished.first;
    // A finished timer takes the display: its name and "Done"
    // hold until dismissed, instead of the idle duration the
    // next poll would otherwise show.
    final display = finishedTimer ?? primary;
    final nowMs = _now.millisecondsSinceEpoch;
    final remaining = remainingAt(primary, nowMs);
    // A finished timer shows a spent ring (all ticks dim):
    // the ring follows the display, not the next timer.
    final fraction = finishedTimer != null
        ? 0.0
        : remainingFraction(primary, nowMs);
    final size = MediaQuery.sizeOf(context);
    final vmin = math.min(size.width, size.height);
    // Desktop: clock min(20vmin, 150px) weight 400, remaining
    // min(6vmin, 44px) weight 600 at centre + 13vmin, name
    // min(4vmin, 28px) at centre + 20vmin, others top-right,
    // controls bottom-centre as translucent pills.
    final clockSize = math.min(vmin * 0.20, 150.0);
    final remainingSize = math.min(vmin * 0.06, 44.0);
    final nameSize = math.min(vmin * 0.04, 28.0);
    final otherSize = math.min(vmin * 0.04, 28.0);
    final edge = math.min(vmin * 0.14, 112.0);
    final bottom = math.min(vmin * 0.08, 64.0);
    String remainingText;
    if (finishedTimer != null) {
      remainingText = 'Done';
    } else if (primary == null) {
      remainingText = 'No timer';
    } else if (primary.isActive && (remaining ?? 0) <= 0) {
      remainingText = 'Done';
    } else {
      remainingText = formatRemaining(remaining);
    }
    final palette = AppPalette.ofContext(context);
    Widget pillButton(String label, void Function() onPressed) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(110, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          side: BorderSide(
            color: palette.text.withValues(alpha: 0.25),
          ),
          backgroundColor: palette.text.withValues(alpha: 0.12),
          foregroundColor: palette.text,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 20),
        ),
        onPressed: onPressed,
        child: Text(label),
      );
    }

    return Container(
      color: palette.ground,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _TickRingPainter(fraction: fraction),
            ),
          ),
          Center(
            child: _countdownTile(Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _clock(),
                  style: TextStyle(
                    color: palette.text,
                    fontSize: clockSize,
                    fontWeight: FontWeight.w400,
                    height: 1,
                    letterSpacing: -0.02 * clockSize,
                  ),
                ),
                SizedBox(
                  height: math.max(
                    8,
                    math.min(vmin * 0.13, 100.0) - clockSize / 2,
                  ),
                ),
                Text(
                  remainingText,
                  style: TextStyle(
                    color: _amber,
                    fontSize: remainingSize,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.04 * remainingSize,
                  ),
                ),
                if (display != null) ...[
                  SizedBox(
                    height: math.max(
                      4,
                      math.min(vmin * 0.07, 50.0) - remainingSize / 2,
                    ),
                  ),
                  Text(
                    display.name,
                    style: TextStyle(
                      color: palette.secondary,
                      fontSize: nameSize,
                    ),
                  ),
                ],
              ],
            ),
          )),
          if (!widget.glance && widget.timerController.showOthers &&
              widget.timerController.timers.length > 1)
            Positioned(
              top: edge,
              right: edge,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final timer in widget.timerController.timers
                      // A finished timer already shows in the
                      // centre as Done; it does not also list
                      // here with its idle duration.
                    .where(
                        (t) =>
                            t != primary &&
                            !widget.timerController.finished.contains(
                              t.entityId,
                            ),
                      ))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            timer.name,
                            style: TextStyle(
                              color: palette.text,
                              fontSize: otherSize,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${timer.isPaused ? 'Paused ' : ''}'
                            '${formatClock(remainingAt(timer, nowMs))}',
                            style: TextStyle(
                              color: _amber,
                              fontSize: otherSize,
                            ),
                          ),
                          // App-only manage controls for the other
                          // timers: the glance never shows them at
                          // all, and the face's own pills manage
                          // only the primary timer.
                          if (timer.isActive || timer.isPaused) ...[
                            const SizedBox(width: 8),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor:
                                    palette.text.withValues(alpha: 0.7),
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 32),
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () =>
                                  widget.timerController.control(
                                timer.isPaused ? 'start' : 'pause',
                                timer.entityId,
                              ),
                              child: Text(
                                timer.isPaused ? 'Resume' : 'Pause',
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor:
                                    palette.text.withValues(alpha: 0.7),
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 32),
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () =>
                                  widget.timerController.control(
                                'cancel',
                                timer.entityId,
                              ),
                              child: const Text('Cancel'),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          // New timer (app only, never the glance): a timer is
          // created in HA on the first idle timer entity, so
          // the sheet says so when none is idle.
          if (!widget.glance && widget.onBack != null)
            Positioned(
              top: 16,
              left: 16,
              child: AppBackButton(
                onBack: widget.onBack!,
                color: palette.text,
              ),
            ),
          if (!widget.glance)
            Positioned(
              top: 16,
              right: 16,
              child: IconButton(
                key: const ValueKey('timer-new'),
                icon: const Icon(Icons.add),
                color: palette.text,
                tooltip: 'New timer',
                onPressed: () => _showCreateSheet(context),
              ),
            ),
          if (finishedTimer != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: bottom,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  pillButton(
                    'Dismiss',
                    () => widget.timerController.dismissFinished(
                      finishedTimer.entityId,
                    ),
                  ),
                ],
              ),
            )
          else if (primary != null &&
              (primary.isActive || primary.isPaused))
            Positioned(
              left: 0,
              right: 0,
              bottom: bottom,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  pillButton(
                    primary.isPaused ? 'Resume' : 'Pause',
                    () => widget.timerController.control(
                      primary.isPaused ? 'start' : 'pause',
                      primary.entityId,
                    ),
                  ),
                  const SizedBox(width: 16),
                  pillButton(
                    'Cancel',
                    () => widget.timerController.control(
                      'cancel',
                      primary.entityId,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The New timer sheet: a duration wheel plus Start. HA runs
  /// the timer on an existing timer entity, so the first idle
  /// one is used and named; with none idle the sheet says how
  /// to get one instead of offering a Start that cannot work.
  Future<void> _showCreateSheet(BuildContext context) async {
    final controller = widget.timerController;
    final idle = controller.timers.where((t) => t.state == 'idle').toList()
    ..sort((a, b) => a.entityId.compareTo(b.entityId));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.ofContext(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => _TimerCreateSheet(
        idleName: idle.isEmpty ? null : idle.first.name,
        onStart: idle.isEmpty
            ? null
            : (duration) => controller.startTimer(
                  idle.first.entityId,
                  duration.inSeconds,
                ),
      ),
    );
  }
}

/// New timer sheet: an Apple-style duration wheel (hours,
/// minutes, seconds) with Cancel and Start. With no idle timer
/// entity in HA, Start is gone and the sheet explains why.
class _TimerCreateSheet extends StatefulWidget {
  const _TimerCreateSheet({required this.idleName, required this.onStart});

  /// Name of the HA timer entity the new timer runs on, or
  /// null when HA has no idle timer entity to run it on.
  final String? idleName;

  /// Called with the picked duration on Start. Null when
  /// there is no idle entity, so Start is not offered.
  final void Function(Duration duration)? onStart;

  @override
  State<_TimerCreateSheet> createState() => _TimerCreateSheetState();
}

class _TimerCreateSheetState extends State<_TimerCreateSheet> {
  Duration _duration = const Duration(minutes: 5);

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final onStart = widget.onStart;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'New timer',
              style: TextStyle(
                color: palette.text,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 216,
              child: CupertinoTheme(
                data: CupertinoThemeData(brightness: palette.brightness),
                child: CupertinoTimerPicker(
                  mode: CupertinoTimerPickerMode.hms,
                  initialTimerDuration: _duration,
                  onTimerDurationChanged: (duration) {
                    setState(() => _duration = duration);
                  },
                ),
              ),
            ),
            if (widget.idleName != null)
              Text(
                'Starts ${widget.idleName}',
                style: TextStyle(color: palette.secondary, fontSize: 16),
              )
            else
              Text(
                'No timer is set up in Home Assistant yet. '
                'Add a Timer helper in Home Assistant first.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.secondary, fontSize: 16),
              ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel', style: TextStyle(fontSize: 18)),
                ),
                if (onStart != null)
                  FilledButton(
                    onPressed: _duration.inSeconds <= 0
                        ? null
                        : () {
                            onStart(_duration);
                            Navigator.of(context).pop();
                          },
                    child: const Text('Start', style: TextStyle(fontSize: 18)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Point on the desktop timer ring at path fraction [at], for a
/// view of [width] x [height]. The ring is a rounded rectangle
/// inset from the viewport, starting at 12 o'clock (the middle
/// of the top edge) and running clockwise. Returns the point and
/// the radial angle (radians) from the viewport centre to it, so
/// each tick points at the centre, as on the desktop ring.
/// Mirrors desktop faces/timer-renderer.js pointAt exactly.
({Offset point, double angle}) rectRingPointAt(
  double at,
  double width,
  double height,
) {
  final inset = math.min(width, height) * 0.04;
  final radius = math.min(width, height) * 0.14;
  final left = inset;
  final top = inset;
  final right = width - inset;
  final bottom = height - inset;
  final straightTop = right - left - 2 * radius;
  final straightSide = bottom - top - 2 * radius;
  final arc = math.pi * radius / 2;
  final total = 2 * straightTop + 2 * straightSide + 4 * arc;
  var along = (((at % 1) + 1) % 1 * total + straightTop / 2) % total;
  // Segments: top, top-right arc, right, bottom-right arc, bottom,
  // bottom-left arc, left, top-left arc. Each returns a point.
  final segments = <({double length, Offset Function(double) at})>[
    (length: straightTop, at: (d) => Offset(left + radius + d, top)),
    (
      length: arc,
      at: (d) {
        final a = -math.pi / 2 + d / radius;
        return Offset(
          right - radius + radius * math.cos(a),
          top + radius + radius * math.sin(a),
        );
      },
    ),
    (length: straightSide, at: (d) => Offset(right, top + radius + d)),
    (
      length: arc,
      at: (d) {
        final a = d / radius;
        return Offset(
          right - radius + radius * math.cos(a),
          bottom - radius + radius * math.sin(a),
        );
      },
    ),
    (length: straightTop, at: (d) => Offset(right - radius - d, bottom)),
    (
      length: arc,
      at: (d) {
        final a = math.pi / 2 + d / radius;
        return Offset(
          left + radius + radius * math.cos(a),
          bottom - radius + radius * math.sin(a),
        );
      },
    ),
    (length: straightSide, at: (d) => Offset(left, bottom - radius - d)),
    (
      length: arc,
      at: (d) {
        final a = math.pi + d / radius;
        return Offset(
          left + radius + radius * math.cos(a),
          top + radius + radius * math.sin(a),
        );
      },
    ),
  ];
  for (final segment in segments) {
    if (along <= segment.length) {
      final point = segment.at(along);
      final angle = math.atan2(
        point.dy - height / 2,
        point.dx - width / 2,
      );
      return (point: point, angle: angle);
    }
    along -= segment.length;
  }
  final point = segments.first.at(0);
  return (
    point: point,
    angle: math.atan2(point.dy - height / 2, point.dx - width / 2),
  );
}

/// 60 ticks around the desktop rounded-rectangle ring, starting
/// at 12 o'clock and going clockwise. Lit ticks (index fraction
/// <= remaining fraction) are full amber; spent ticks fade to
/// 0.38 opacity over the next 0.1 of the ring and stay visible,
/// as on desktop.
class _TickRingPainter extends CustomPainter {
  _TickRingPainter({required this.fraction});

  final double? fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final tickLength = math.min(size.width, size.height) * 0.028;
    final tickThickness = math.min(size.width, size.height) * 0.011;
    const tickCount = 60;
    for (var i = 0; i < tickCount; i++) {
      final at = i / tickCount;
      final (:point, :angle) = rectRingPointAt(at, size.width, size.height);
      double opacity;
      if (fraction == null) {
        opacity = 0.38;
      } else if (at <= fraction!) {
        opacity = 1;
      } else {
        opacity = math.max(0.38, 1 - (at - fraction!) / 0.1 * 0.62);
      }
      final dir = Offset(math.cos(angle), math.sin(angle));
      final paint = Paint()
      ..color = _amber.withValues(alpha: opacity)
      ..strokeWidth = tickThickness
      ..strokeCap = StrokeCap.butt;
      canvas.drawLine(
        point - dir * (tickLength / 2),
        point + dir * (tickLength / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TickRingPainter old) => old.fraction != fraction;
}
