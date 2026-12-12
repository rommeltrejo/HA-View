import 'dart:async';

import 'package:flutter/material.dart';

import '../services/ambient_controller.dart';
import '../services/clock_format.dart';

/// the dimmed Clock AOD (always-on display).
///
/// After longer idle, Home shows this instead of going dark:
/// HomeView's hardware answer is 0.3 nits staying visible as a
/// face, not going dark, and this mirrors that behaviour in
/// software — a warm, low-luminance clock on black, always
/// visible, never screen-off.
///
/// SOFTWARE-SIMULATED DIM, stated plainly: Flutter cannot
/// reliably set system brightness cross-platform, so this
/// widget dims by rendering (dark warm text at low opacity on
/// black) instead of claiming hardware brightness control.
/// During night hours ([isNight]) it renders at its warmest
/// and lowest light; outside night hours it is slightly
/// brighter — still dim, still clock only.
///
/// Clock ONLY: no date, no essentials, no chips, no buttons.
/// The clock drifts a few percent every minute ([drift], a
/// fraction of the screen size from [aodDriftForMinutes]) so
/// it never sits on the same pixels — pixel-shift against
/// burn-in.
///
/// Wake behaviour: this widget is a full-screen opaque cover
/// over the last face. A tap calls [onWake] and is consumed
/// here: the face underneath is not built while AOD shows,
/// and the opaque detector means the tap cannot also press a
/// control underneath. The shell's wake handler only records
/// activity (returning to the last face in full detail); it
/// never forwards the tap anywhere.
class DimmedClockAod extends StatefulWidget {
  const DimmedClockAod({
    super.key,
    required this.drift,
    required this.isNight,
    required this.onWake,
  });

  /// Drift as a fraction of screen size, from
  /// [aodDriftForMinutes] via the shell's AmbientController.
  final Offset drift;

  /// True during the AOD night hours (Settings, Always-on
  /// display): warmest, lowest light. Still visible, never off.
  final bool isNight;

  /// Called on any tap: the shell records activity, which
  /// wakes to the last face. The tap is consumed here.
  final void Function() onWake;

  @override
  State<DimmedClockAod> createState() => _DimmedClockAodState();
}

class _DimmedClockAodState extends State<DimmedClockAod> {
  late Timer _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Warm, low-luminance amber: dimmer at night, still
    // visible — opacity never reaches 0, and the screen
    // never goes dark.
    final color = widget.isNight
        ? const Color(0xFFB07A45).withValues(alpha: 0.35)
        : const Color(0xFFD9A066).withValues(alpha: 0.55);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onWake,
      child: Container(
        color: Colors.black,
        child: Center(
          child: Transform.translate(
            offset: Offset(
              widget.drift.dx * size.width,
              widget.drift.dy * size.height,
            ),
            child: Text(
              formatTime12h(_now),
              style: TextStyle(
                color: color,
                fontSize: 72,
                fontWeight: FontWeight.w200,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
