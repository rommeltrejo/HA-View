import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/world_clock_controller.dart';
import '../services/world_clock_data.dart';
import '../widgets/complication_tile.dart';
import 'clock_faces.dart';

class WorldClockView extends StatefulWidget {
  const WorldClockView({super.key, required this.controller, this.onOpenApp});

  final WorldClockController controller;
  final void Function()? onOpenApp;

  /// Face cap: at most this many dials, even when the
  /// controller holds more zones. The photo shows four.
  static const int maxClocks = 4;

  @override
  State<WorldClockView> createState() => _WorldClockViewState();
}

class _WorldClockViewState extends State<WorldClockView> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    // 1 second: the orange second hand on each dial moves.
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Roadmap 6: the face ground follows the palette (light
    // ground in Light mode, dark ground in Dark mode). The
    // dials themselves are content, not chrome — a day dial
    // stays white and a night dial stays near-black in both
    // modes, like the photo — so the painter is untouched.
    final palette = AppPalette.ofContext(context);
    final zones = widget.controller.zones.take(WorldClockView.maxClocks).toList();
    final nowUtc = _now.toUtc();
    final onOpenApp = widget.onOpenApp;
    final size = MediaQuery.sizeOf(context);
    // Dial size is FIXED by the four-dial layout, not by how
    // many zones are shown: one dial is the same size as
    // four, so the group never stretches or shrinks when a
    // zone is added or removed. The group itself is centred
    // (Row, mainAxisAlignment.center, fixed gap), so 1, 2,
    // 3 or 4 dials all sit in the middle of the screen,
    // never spread to the edges and never left-aligned.
    const dialGap = 24.0;
    final dialSize = math.min(
      (size.width - 32 - (WorldClockView.maxClocks - 1) * dialGap) /
          WorldClockView.maxClocks,
      size.height * 0.45,
    );
    final content = Container(
      color: palette.ground,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'World Clock',
                style: TextStyle(
                  color: palette.text,
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: zones.isEmpty
                    ? Center(
                        child: Text(
                          'No time zones added yet.',
                          style: TextStyle(color: palette.secondary),
                        ),
                      )
                    : Center(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < zones.length; i++) ...[
                              if (i > 0) const SizedBox(width: dialGap),
                              _DialColumn(
                                zone: zones[i],
                                zoneTime: timeInZone(nowUtc, zones[i]),
                                daytime: isDaytimeInZone(nowUtc, zones[i]),
                                supported: isSupportedZone(zones[i]),
                                now: _now,
                                dialSize: dialSize,
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    return onOpenApp == null
        ? content
        : ComplicationTile(onTap: onOpenApp, child: content);
  }
}

// One dial column: dial on top, city / day / offset below it.
class _DialColumn extends StatelessWidget {
  const _DialColumn({
    required this.zone,
    required this.zoneTime,
    required this.daytime,
    required this.supported,
    required this.now,
    required this.dialSize,
  });

  final String zone;
  final DateTime zoneTime;
  final bool daytime;
  final bool supported;
  final DateTime now;
  final double dialSize;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    return SizedBox(
      width: dialSize,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: dialSize,
            height: dialSize,
            child: CustomPaint(
              painter: _WorldClockDialPainter(
                now: zoneTime,
                daytime: daytime,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            zoneLabel(zone),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.text,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dayLabelVsLocal(now, zone),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.secondary,
              fontSize: 18,
            ),
          ),
          Text(
            supported ? offsetLabelVsLocal(now, zone) : 'UTC',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.secondary,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}

/// One analog dial, in the photo's style: a filled circle
/// (white by day, near-black by night), all 12 numerals,
/// thin hour and minute hands in the contrasting colour,
/// and a thin orange second hand. No ticks, no centre dot
/// clutter — the photo's dials are plain.
class _WorldClockDialPainter extends CustomPainter {
  _WorldClockDialPainter({required this.now, required this.daytime});

  final DateTime now;
  final bool daytime;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final fg = daytime ? Colors.black : Colors.white;
    final bg = daytime ? Colors.white : const Color(0xFF1C1C1E);

    canvas.drawCircle(center, radius, Paint()..color = bg);

    // Numerals 1-12, plain sans, in the contrasting colour.
    for (var hour = 1; hour <= 12; hour++) {
      final angle = (hour * 30 - 90) * math.pi / 180;
      final pos = center +
          Offset(
            math.cos(angle) * radius * 0.80,
            math.sin(angle) * radius * 0.80,
          );
      final painter = TextPainter(
        text: TextSpan(
          text: '$hour',
          style: TextStyle(
            color: fg,
            fontSize: radius * 0.20,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        pos - Offset(painter.width / 2, painter.height / 2),
      );
    }

    void hand(double angleDeg, double length, double width) {
      final angle = angleDeg * math.pi / 180;
      canvas.drawLine(
        center,
        center +
            Offset(math.cos(angle) * length, math.sin(angle) * length),
        Paint()
        ..color = fg
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
      );
    }

    // Thin hands, like the photo: hour shorter than minute.
    hand(analogHourAngle(now), radius * 0.48, radius * 0.045);
    hand(analogMinuteAngle(now), radius * 0.68, radius * 0.045);
    // Thin orange second hand, like the photo.
    final secondAngle = analogSecondAngle(now) * math.pi / 180;
    canvas.drawLine(
      center,
      center +
          Offset(
            math.cos(secondAngle) * radius * 0.78,
            math.sin(secondAngle) * radius * 0.78,
          ),
      Paint()
      ..color = const Color(0xFFFF9500)
      ..strokeWidth = radius * 0.02
      ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WorldClockDialPainter old) =>
      old.now != now || old.daytime != daytime;
}
