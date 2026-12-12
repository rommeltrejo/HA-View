import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/clock_format.dart';

class _Ripple {
  _Ripple({required this.offset, required this.at});

  final Offset offset;
  final DateTime at;
}

class FlowView extends StatefulWidget {
  const FlowView({super.key});

  @override
  State<FlowView> createState() => _FlowViewState();
}

class _FlowViewState extends State<FlowView> {
  late Timer _timer;
  DateTime _now = DateTime.now();
  final List<_Ripple> _ripples = [];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => setState(() {
        _now = DateTime.now();
        _ripples.removeWhere(
          (ripple) => _now.difference(ripple.at).inMilliseconds > 1500,
        );
      }),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Roadmap 6: the art is content (rule 5), so it is not
    // palette-flat — instead the painter gets a dark, night
    // version of the same pink/blue art in Dark mode (same
    // layout, same shapes, darkened colours), so the face is
    // fully dark with no light ground in Dark mode.
    final dark =
        AppPalette.ofContext(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    // Roadmap 2 correction: stacked, centred, panel-free.
    // Hour on top, minutes below, the SAME big size — half
    // the height each, so the pair fits the face the way one
    // line used to. No panel, no blur, no fill: the glyphs
    // themselves are translucent white, the frosted-glass
    // font colour. The period rides small beside the minutes
    // so the 12-hour reading stays unambiguous, and the date
    // stays small below — neither is a panel, and neither
    // changes the hour/minutes layout.
    final timeSize =
        math.min(size.width * 0.24, math.min(size.height * 0.30, 220.0));
    final dateSize = (timeSize * 0.14).clamp(16.0, 30.0);
    final hour = flowHourText(_now);
    final minutes = _now.minute.toString().padLeft(2, '0');
    // Roadmap 6 judgment (rule 3): the frosted-glass font
    // colour stays translucent white in BOTH modes — 0.92 for
    // hour/minutes, 0.70 for period/date. White was already
    // the approved readable colour on the light pink art, and
    // the dark art below is darkened precisely so white stays
    // readable on it too; swapping the glyphs to dark text
    // would lose them against the dark blue shapes.
    const glyph = Color(0xFFFFFFFF);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) {
        setState(() {
          _ripples.add(
            _Ripple(offset: details.localPosition, at: DateTime.now()),
          );
        });
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _FlowPainter(
                now: _now,
                ripples: List.of(_ripples),
                dark: dark,
              ),
              size: Size.infinite,
            ),
          ),
          Center(
            // FittedBox so the stacked clock scales down on
            // narrow screens instead of overflowing.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hour,
                    style: TextStyle(
                      color: glyph.withValues(alpha: 0.92),
                      fontSize: timeSize,
                      fontWeight: FontWeight.w200,
                      height: 1,
                      letterSpacing: -0.05 * timeSize,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        minutes,
                        style: TextStyle(
                          color: glyph.withValues(alpha: 0.92),
                          fontSize: timeSize,
                          fontWeight: FontWeight.w200,
                          height: 1,
                          letterSpacing: -0.05 * timeSize,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Padding(
                        padding: EdgeInsets.only(bottom: timeSize * 0.12),
                        child: Text(
                          formatPeriod(_now),
                          style: TextStyle(
                            color: glyph.withValues(alpha: 0.70),
                            fontSize: timeSize * 0.22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    formatDate(_now),
                    style: TextStyle(
                      color: glyph.withValues(alpha: 0.70),
                      fontSize: dateSize,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FlowPainter extends CustomPainter {
  _FlowPainter({
    required this.now,
    required this.ripples,
    required this.dark,
  });

  final DateTime now;
  final List<_Ripple> ripples;

  /// Dark mode: the same art, darkened — a night version of
  /// the pink ground and blue shapes (rule 5, like Weather's
  /// day sky / night sky), so the face is fully dark.
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = now.millisecondsSinceEpoch / 1000;
    // Roadmap 2 (straight-on photo): a pale pink ground with
    // a soft blue swirl behind the shapes, not the old
    // blue-to-pink diagonal. Roadmap 6: in Dark mode the
    // ground is the same pink family darkened to a deep plum,
    // so no light ground shows in Dark mode.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
      ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [
                  Color(0xFF3B2431),
                  Color(0xFF33202C),
                  Color(0xFF2A1A24),
                ]
              : const [
                  Color(0xFFF3C6D8),
                  Color(0xFFEFBFD4),
                  Color(0xFFF5A9C6),
                ],
        ).createShader(Offset.zero & size),
    );
    final minSize = math.min(size.width, size.height);
    // The photo's blue swirl: one large soft blue ellipse
    // behind the shapes, upper-middle. Dark mode: a darker
    // blue, dimmer, so it stays soft against the plum ground.
    final swirl = Paint()
    ..color = (dark
              ? const Color(0xFF2F4A8A)
              : const Color(0xFF5B8DEF))
        .withValues(alpha: dark ? 0.55 : 0.70)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, minSize * 0.08);
    canvas.save();
    canvas.translate(size.width * 0.42, size.height * 0.45);
    canvas.scale(1.25, 0.85);
    canvas.drawCircle(Offset.zero, minSize * 0.38, swirl);
    canvas.restore();

    void gloss(Offset center, double radius) {
      // Glossy highlight: a soft white oval near the top of
      // the shape, like light on the photo's glossy blobs.
      // Dark mode: dimmer, so the gloss does not glare
      // against the darkened shapes.
      final paint = Paint()
      ..color = Colors.white.withValues(alpha: dark ? 0.18 : 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, minSize * 0.03);
      canvas.save();
      canvas.translate(
        center.dx - radius * 0.30,
        center.dy - radius * 0.45,
      );
      canvas.scale(0.9, 0.45);
      canvas.drawCircle(Offset.zero, radius * 0.45, paint);
      canvas.restore();
    }

    Paint shapePaint(Rect bounds, Color top, Color bottom) {
      return Paint()
      ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(bounds);
    }

    Offset drift(double fx, double fy, double px, double py) {
      return Offset(
        size.width * (fx + 0.03 * math.sin(seconds / px)),
        size.height * (fy + 0.03 * math.cos(seconds / py)),
      );
    }

    // Roadmap 6: the shapes keep their pink/blue family in
    // both modes, darkened in Dark mode so the art reads as
    // the same picture at night, not a light picture on a
    // dark screen. Same positions, same layout — only colours.
    final pinkTop =
        dark ? const Color(0xFF8E5570) : const Color(0xFFF8A8C8);
    final pinkBottom =
        dark ? const Color(0xFF7E4462) : const Color(0xFFF472B6);
    final pinkSoftBottom =
        dark ? const Color(0xFF8E5570) : const Color(0xFFF9A8D4);
    final blueTop =
        dark ? const Color(0xFF46589E) : const Color(0xFF7C9CF8);
    final blueMid =
        dark ? const Color(0xFF4A5A9E) : const Color(0xFF93A5F8);
    final blueBottom =
        dark ? const Color(0xFF3F4E96) : const Color(0xFF818CF8);

    // Circles: x, y, radius fraction, top colour, bottom colour.
    void circle(
      double fx,
      double fy,
      double fr,
      Color top,
      Color bottom,
      double px,
      double py,
    ) {
      final center = drift(fx, fy, px, py);
      final radius = minSize * fr;
      final bounds = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(center, radius, shapePaint(bounds, top, bottom));
      gloss(center, radius);
    }

    // Vertical capsule: x, y, width fraction, height fraction.
    void capsule(
      double fx,
      double fy,
      double fw,
      double fh,
      Color top,
      Color bottom,
      double px,
      double py,
    ) {
      final center = drift(fx, fy, px, py);
      final rect = Rect.fromCenter(
        center: center,
        width: size.width * fw,
        height: size.height * fh,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(rect.width / 2)),
        shapePaint(rect, top, bottom),
      );
      gloss(center, rect.width / 2);
    }

    // Split half-disc pair, like the photo's centre-lower
    // shape: two semicircles with a small gap between them.
    void halfDiscPair(double fx, double fy, double fr) {
      final center = drift(fx, fy, 11.0, 9.0);
      final radius = minSize * fr;
      final gap = radius * 0.12;
      final top = blueTop;
      final bottom = blueMid;
      Path half(bool left) {
        final path = Path();
        if (left) {
          path.moveTo(center.dx - gap, center.dy - radius);
          path.arcTo(
            Rect.fromCircle(
              center: Offset(center.dx - gap, center.dy),
              radius: radius,
            ),
            -math.pi / 2,
            math.pi,
            false,
          );
        } else {
          path.moveTo(center.dx + gap, center.dy - radius);
          path.arcTo(
            Rect.fromCircle(
              center: Offset(center.dx + gap, center.dy),
              radius: radius,
            ),
            -math.pi / 2,
            -math.pi,
            false,
          );
        }
        path.close();
        return path;
      }

      for (final left in [true, false]) {
        final bounds = Rect.fromCircle(center: center, radius: radius);
        canvas.drawPath(half(left), shapePaint(bounds, top, bottom));
      }
      gloss(center, radius);
    }

    // The photo's shapes, in paint order: small pink circle,
    // vertical capsule, large blue circle, large pink-bottom
    // circle, half-disc pair, vertical capsule, small pink
    // circle. Colours stay in the photo's pink/blue family;
    // only the positions drift slowly.
    circle(0.30, 0.24, 0.09, pinkTop, pinkBottom, 9.0, 13.0);
    capsule(0.45, 0.28, 0.11, 0.30, blueTop, pinkBottom, 7.0, 11.0);
    circle(0.68, 0.30, 0.23, blueMid, blueBottom, 12.0, 8.0);
    circle(0.31, 0.70, 0.23, blueMid, pinkSoftBottom, 8.0, 15.0);
    halfDiscPair(0.58, 0.66, 0.13);
    capsule(0.73, 0.70, 0.11, 0.28, blueTop, pinkBottom, 10.0, 9.0);
    circle(0.58, 0.84, 0.08, pinkTop, pinkBottom, 14.0, 10.0);
    for (final ripple in ripples) {
      final age = now.difference(ripple.at).inMilliseconds;
      final progress = age / 1500;
      canvas.drawCircle(
        ripple.offset,
        progress * minSize * 0.3,
        Paint()
        ..color = HSLColor.fromAHSL(
            0.5 * (1 - progress),
            320,
            0.8,
            dark ? 0.55 : 0.75,
          ).toColor(),
      );
    }
  }

  @override
  bool shouldRepaint(_FlowPainter old) =>
      old.now != now || old.ripples.length != ripples.length ||
      old.dark != dark;
}
