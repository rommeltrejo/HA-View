import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/app_theme.dart';

class SkyBackground extends StatefulWidget {
  const SkyBackground({super.key, required this.sky});

  final String sky;

  @override
  State<SkyBackground> createState() => _SkyBackgroundState();
}

class _SkyBackgroundState extends State<SkyBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift;

  @override
  void initState() {
    super.initState();
    // Slow, gentle drift: 90 seconds one way, then back.
    // Ping-pong (repeat reverse) loops without a jump, and
    // the ±6% width travel keeps clouds inside their band.
    _drift = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 90),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Roadmap 6: the painted sky is the background — day sky
    // in light mode, a darker night sky in dark mode, same
    // layout, same drift. A light day/storm sky in dark mode
    // would be a mixed state and wash the white text out, so
    // dark mode always paints the night sky.
    final dark =
        AppPalette.ofContext(context).brightness == Brightness.dark;
    final sky = dark ? 'night' : widget.sky;
    return AnimatedBuilder(
      animation: _drift,
      builder: (context, _) => CustomPaint(
        painter: SkyPainter(
          sky: sky,
          // -0.06 .. +0.06 of the width, horizontal only.
          drift: (_drift.value * 2 - 1) * 0.06,
        ),
      ),
    );
  }
}

class SkyPainter extends CustomPainter {
  SkyPainter({required this.sky, this.drift = 0});

  final String sky;

  /// Horizontal cloud drift as a fraction of the width,
  /// -0.06 .. +0.06. Vertical position never changes.
  final double drift;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = switch (sky) {
      'night' => const [
        Color(0xFF0B1E3A),
        Color(0xFF123A5F),
        Color(0xFF1B4A73),
      ],
      'storm' => const [
        Color(0xFF8A9BA8),
        Color(0xFF6E828F),
        Color(0xFF5A6E7A),
      ],
      // Apple-style pass (2026-10-31: pieces right,
      // look off): Apple's sky is vivid blue, not muted
      // grey-blue — pale blue at the top, saturated blue
      // below, with dense clouds filling the top third.
      // The muted stops above were the main 'off' factor.
      _ => const [
        Color(0xFF9CC3E8),
        Color(0xFF5A9AD6),
        Color(0xFF3A7BD5),
      ],
    };
    canvas.drawRect(
      Offset.zero & size,
      Paint()
      ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(Offset.zero & size),
    );
    final minSize = math.min(size.width, size.height);
    // Roadmap 2 colour fix: the first Roadmap 2 clouds were
    // huge single circles (radius 0.22-0.28) and heavily
    // blurred (0.05), so they merged into a white mass, and
    // even the smaller single circles still read as white
    // balls. Apple's photo has flat, puffy cumulus: each
    // cloud is now a horizontal cluster of three small
    // circles with light blur (0.01), so it reads as a
    // cloud, not a ball, and the band starts below the
    // header row, so the white header text still reads.
    final cloudAlpha = sky == 'night' ? 0.16 : sky == 'storm' ? 0.45 : 0.85;
    // Deterministic cloud clusters: a defined band below
    // the header, like the photo's cloudy top, plus two
    // small lower puffs.
    // Second Roadmap 2 pass: clouds scaled up with the
    // rest of the face (about 1.3x the colour-fix sizes),
    // still in the same band below the header row.
    // Larger-reference pass: two extra lower puffs so the
    // clouds fill the top third like Apple's photo, and
    // a higher day alpha so they read as sky, not specks.
    // Legibility pass: the old band started at y 0.10-0.14,
    // directly behind the header row (padding + condition
    // row + H/L range end at roughly y 0.20 of an 800px
    // frame). The new band must sit wholly below the
    // header — and a cloud's top is a full radius above
    // its centre (centre - r for the tallest circle), so
    // centres at y 0.24 still reached up into the header
    // in the first legibility shot. Centres are therefore
    // at y 0.40-0.51, so even the tallest cloud tops out
    // at or below y 0.20-0.25, clear of the header text.
    // The band still overlaps the large temperature — the
    // temperature fills the middle of the frame, so no
    // cloud band below the header can avoid it entirely
    // — which is why the temperature carries the shadow
    // above. The drift is horizontal only, so clouds
    // never rise over the header.
    // Apple-style: clouds fill the top third, overlapping,
    // like the photo — not isolated blobs in the middle.
    // Header text carries a shadow (see the app top) so it
    // still reads over the clouds, as Apple's does.
    const blobs = [
      [0.10, 0.10, 0.14],
      [0.30, 0.08, 0.16],
      [0.50, 0.12, 0.15],
      [0.70, 0.08, 0.16],
      [0.90, 0.11, 0.14],
      [0.20, 0.20, 0.12],
      [0.60, 0.21, 0.12],
      [0.85, 0.22, 0.10],
    ];
    canvas.save();
    canvas.translate(size.width * drift, 0);
    for (final blob in blobs) {
      final paint = Paint()
      ..color = Colors.white.withValues(alpha: cloudAlpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, minSize * 0.01);
      final cx = size.width * blob[0];
      final cy = size.height * blob[1];
      final r = minSize * blob[2];
      canvas.drawCircle(Offset(cx - r * 0.6, cy), r * 0.6, paint);
      canvas.drawCircle(Offset(cx, cy - r * 0.3), r * 0.7, paint);
      canvas.drawCircle(Offset(cx + r * 0.6, cy), r * 0.6, paint);
    }
    canvas.restore();
    if (sky == 'night') {
      // A few fixed stars; positions are fixed, never random,
      // so the face paints the same every frame.
      const stars = [
        [0.15, 0.08],
        [0.55, 0.05],
        [0.82, 0.18],
        [0.30, 0.22],
        [0.68, 0.28],
      ];
      final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.9);
      for (final star in stars) {
        canvas.drawCircle(
          Offset(size.width * star[0], size.height * star[1]),
          2.5,
          starPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.sky != sky || old.drift != drift;
}

/// Weather app : the forecast grid the glance
/// face dropped — hourly rows from the hourly forecast and daily
/// rows from the daily forecast, using the controller's existing
/// forecast data, plus the current conditions for context. The
/// face keeps only conditions / temperature / H-L; nothing here
/// is duplicated onto the face.

/// Glass for the Weather app panels: bright blue glass,
/// like Apple's Conditions panel — not the dark grey-blue
/// that made the app look off. Blue 0.55 over the sky
/// keeps the panel blue while the sky shows through.
