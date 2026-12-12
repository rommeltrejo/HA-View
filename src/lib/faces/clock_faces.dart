import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/clock_format.dart';

class Clock1View extends StatefulWidget {
  const Clock1View({super.key});

  @override
  State<Clock1View> createState() => _Clock1ViewState();
}

class _Clock1ViewState extends State<Clock1View> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Roadmap 6: palette swap only — the one brightness check
    // this face already had now reads the shared palette
    // instead of hardcoded warm tones, so the ground, time,
    // period (secondary) and date are fully the palette in
    // both modes, with no mixed states.
    final palette = AppPalette.ofContext(context);
    final size = MediaQuery.sizeOf(context);
    final fontSize =
        math.min(size.width * 0.28, math.min(size.height * 0.43, 360.0));
    final pad = (size.width * 0.04).clamp(24.0, 56.0);
    final portrait = size.height > size.width;
    final periodSize = (size.width * 0.015).clamp(12.0, 19.0);
    final dateSize = (math.min(size.width * 0.0225, size.height * 0.038))
      .clamp(16.0, 28.0);
    final time = Text(
      formatTime12h(_now),
      style: TextStyle(
        color: palette.text,
        fontSize: fontSize,
        fontWeight: FontWeight.w200,
        height: 1,
        letterSpacing: -0.065 * fontSize,
      ),
    );
    final period = Text(
      formatPeriod(_now),
      style: TextStyle(
        color: palette.secondary,
        fontSize: periodSize,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.09 * periodSize,
      ),
    );
    return Container(
      color: palette.ground,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (portrait)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      time,
                      const SizedBox(height: 12),
                      period,
                    ],
                  )
                else
                  // FittedBox so the time scales down instead of
                  // overflowing on wide-but-short screens or
                  // with wider-than-device test fonts.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        time,
                        const SizedBox(width: 18),
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: fontSize * 0.16,
                          ),
                          child: period,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
                Text(
                  formatDate(_now),
                  style: TextStyle(
                    color: palette.text,
                    fontSize: dateSize,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.01 * dateSize,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Clock2View extends StatefulWidget {
  const Clock2View({super.key});

  @override
  State<Clock2View> createState() => _Clock2ViewState();
}

class _Clock2ViewState extends State<Clock2View> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Light mode: the photo pink, 0xFFF9E6E1 exactly, with
    // dark-brown hands and numerals, as designed.
    // Dark mode: the dark variant (2026-11-10) — a
    // deep warm plum-brown ground, hands and numeral
    // outlines in the light pink itself, emboss flipped
    // dark so the numerals still read carved, bright-pink
    // second hand and centre dot kept. Same shapes, tones
    // inverted. Full-bleed ground: the container covers
    // the whole screen and the painter area is a square
    // filling the shorter side, with no dial circle, no
    // ticks, and no date.
    final palette = AppPalette.ofContext(context);
    final isDark = palette.brightness == Brightness.dark;
    final bg = isDark
        ? const Color(0xFF2A1A1C)
        : const Color(0xFFF9E6E1);
    final fg = isDark
        ? const Color(0xFFF9E6E1)
        : const Color(0xFF5C2E28);
    final emboss = isDark
        ? Colors.black.withValues(alpha: 0.45)
        : Colors.white.withValues(alpha: 0.45);
    final size = MediaQuery.sizeOf(context);
    final vmin = math.min(size.width, size.height);
    return Container(
      color: bg,
      child: Center(
        child: SizedBox(
          width: vmin,
          height: vmin,
          child: CustomPaint(
            painter: _AnalogDialPainter(now: _now, fg: fg, emboss: emboss),
          ),
        ),
      ),
    );
  }
}

/// Pure analog geometry, so hand angles are unit-testable
/// without widgets: degrees, 12 at the top, clockwise.
double analogHourAngle(DateTime now) =>
    ((_nowHour(now) + now.minute / 60) * 30) - 90;
double analogMinuteAngle(DateTime now) =>
    ((now.minute + now.second / 60) * 6) - 90;
double analogSecondAngle(DateTime now) => (now.second * 6) - 90;
int _nowHour(DateTime now) => now.hour % 12;

class _AnalogDialPainter extends CustomPainter {
  _AnalogDialPainter({
    required this.now,
    required this.fg,
    required this.emboss,
  });

  final DateTime now;
  final Color fg;
  final Color emboss;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final unit = size.width / 100;
    final paint = Paint()..strokeCap = StrokeCap.round;

    // Apple-style rebuild: no dial circle, no ticks at all.
    // The pink square is the whole face.

    // Only 12, 1, 2, 3, 4 — as in the original, per the reference
    // clear correction. 5-11 do NOT appear at all: not faint,
    // not slim, removed entirely. The five numerals are
    // OUTLINED, not solid, as in the photo: a thin
    // dark-brown stroke, fill transparent (so the inside of
    // each glyph is the background pink), with a light
    // emboss stroke painted slightly offset underneath, so
    // they read as carved into the pink. The serif italic
    // is still the honest stand-in for the photo's
    // handwritten numerals; no handwriting font is bundled,
    // so the glyph shapes are not Apple's, but the
    // rendering — outline, not solid fill — is.
    //
    // 12 is largest with the heaviest stroke; 1-4 are large
    // with a clear stroke, all prominent.
    for (final hour in const [12, 1, 2, 3, 4]) {
      final angle = (hour * 30 - 90) * math.pi / 180;
      final pos = center +
          Offset(
            math.cos(angle) * radius * 0.82,
            math.sin(angle) * radius * 0.82,
          );
      final fontSize = hour == 12 ? radius * 0.30 : radius * 0.26;
      final strokeWidth = hour == 12
          ? fontSize * 0.070
          : fontSize * 0.060;
      final alpha = hour == 12 ? 0.95 : 0.85;
      TextPainter makePainter(Color strokeColor) {
        return TextPainter(
          text: TextSpan(
            text: '$hour',
            style: TextStyle(
              fontSize: fontSize,
              fontFamily: 'serif',
              fontStyle: FontStyle.italic,
              foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = strokeColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      }

      // Emboss: a light stroke offset down-right first in
      // Light mode (white on pink), a dark stroke in Dark
      // mode (black on plum-brown), then the outline on top
      // of it — so the numerals read carved in both modes.
      final emboss = makePainter(this.emboss);
      final main = makePainter(fg.withValues(alpha: alpha));
      final topLeft =
          pos - Offset(main.width / 2, main.height / 2);
      emboss.paint(canvas, topLeft + Offset(1.5 * unit, 1.5 * unit));
      main.paint(canvas, topLeft);
    }

    // Ceiling-fan hands, as corrected: slim for a
    // little bit, then full SAME width until the end — not
    // a gradually widening drop/teardrop. Each hand is a
    // short slim stem at the pivot, then a step out to a
    // constant-width rectangular blade with a ROUNDED tip:
    // a semicircle cap whose radius is exactly the blade
    // half-width, so the cap is the same width as the
    // blade, not wider and not bulbous. Hour is clearly
    // shorter than minute.
    void fanBladeHand(
      double angleDeg,
      double length,
      double width,
      Color color,
    ) {
      final angle = angleDeg * math.pi / 180;
      final dir = Offset(math.cos(angle), math.sin(angle));
      final perp = Offset(-dir.dy, dir.dx);
      // Stem: slim, for a little bit (18% of hand length).
      // Blade: full width, constant from the step-out to
      // the tip. width is the blade half-width parameter
      // used by the old tapered hand, so the blade keeps
      // the same visual width as before (0.60 * width).
      final stemHalf = width * 0.12;
      final bladeHalf = width * 0.60;
      final stemEnd = center + dir * (length * 0.18);
      final tip = center + dir * length;
      final path = Path()
        // Stem, pivot side.
      ..moveTo(center.dx + perp.dx * stemHalf,
            center.dy + perp.dy * stemHalf)
      ..lineTo(stemEnd.dx + perp.dx * stemHalf,
            stemEnd.dy + perp.dy * stemHalf)
        // Step out to full blade width.
      ..lineTo(stemEnd.dx + perp.dx * bladeHalf,
            stemEnd.dy + perp.dy * bladeHalf)
        // Constant width to the tip, then a rounded cap:
        // a circle at the tip with radius exactly the
        // blade half-width, so the cap is the same width
        // as the blade. The flat tip edge of the path is
        // inside that circle and invisible; the visible
        // shape is blade + semicircle cap, not a drop.
      ..lineTo(tip.dx + perp.dx * bladeHalf,
            tip.dy + perp.dy * bladeHalf)
      ..lineTo(tip.dx - perp.dx * bladeHalf,
            tip.dy - perp.dy * bladeHalf)
      ..lineTo(stemEnd.dx - perp.dx * bladeHalf,
            stemEnd.dy - perp.dy * bladeHalf)
      ..lineTo(stemEnd.dx - perp.dx * stemHalf,
            stemEnd.dy - perp.dy * stemHalf)
      ..lineTo(center.dx - perp.dx * stemHalf,
            center.dy - perp.dy * stemHalf)
      ..close();
      final paint = Paint()..color = color;
      canvas.drawPath(path, paint);
      canvas.drawCircle(tip, bladeHalf, paint);
    }

    void hand(double angleDeg, double length, double width, Color color) {
      // Kept for the second hand only: a thin uniform line.
      final angle = angleDeg * math.pi / 180;
      paint
      ..color = color
      ..strokeWidth = width;
      canvas.drawLine(
        center,
        center +
            Offset(math.cos(angle) * length, math.sin(angle) * length),
        paint,
      );
    }

    // Thick dark-brown ceiling-fan hour and minute hands,
    // like the photo — the hands, not the numerals, carry
    // the face. Thin bright pink second hand, long, like
    // the photo's down-pointing second hand. Small pink
    // centre dot with a dark ring, like the photo's pink dot.
    fanBladeHand(analogHourAngle(now), radius * 0.48, 5.0 * unit, fg);
    fanBladeHand(analogMinuteAngle(now), radius * 0.78, 4.2 * unit, fg);
    hand(
      analogSecondAngle(now),
      radius * 0.85,
      1.0 * unit,
      const Color(0xFFF48FB1),
    );
    // Center dot: pink fill, dark ring.
    canvas.drawCircle(
      center,
      2.5 * unit,
      Paint()..color = const Color(0xFFF48FB1),
    );
    canvas.drawCircle(
      center,
      2.5 * unit,
      Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6 * unit
      ..color = fg,
    );
  }

  @override
  bool shouldRepaint(_AnalogDialPainter old) => old.now != now;
}
