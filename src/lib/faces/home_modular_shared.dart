import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/home_modular_controller.dart';
import '../services/home_modular_data.dart';

class GlassTile extends StatelessWidget {
  const GlassTile({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppPalette.ofContext(context);
    final vmin = math.min(
      MediaQuery.sizeOf(context).width,
      MediaQuery.sizeOf(context).height,
    );
    final tile = Container(
      decoration: BoxDecoration(
        // Roadmap 2: the photo's tiles are green glass, not
        // neutral white glass — a green tint on dark, so the
        // tile reads green against the green ground.
        color: dark
            ? const Color(0xFF9FD8BE)
              .withValues(alpha: enabled ? 0.18 : 0.08)
            : Colors.white.withValues(alpha: enabled ? 0.55 : 0.3),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: palette.text.withValues(alpha: dark ? 0.25 : 0.08),
        ),
      ),
      padding: EdgeInsets.all(vmin * 0.03),
      child: child,
    );
    return tile;
  }
}

class ThermostatTile extends StatelessWidget {
  const ThermostatTile({super.key, required this.climate, required this.controller});

  final ClimateEntity? climate;
  final HomeModularController controller;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final fg = palette.text;
    final fgDim = palette.secondary;
    final vmin = math.min(
      MediaQuery.sizeOf(context).width,
      MediaQuery.sizeOf(context).height,
    );
    final entity = climate;
    if (entity == null) {
      return GlassTile(
        enabled: false,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '–',
              style: TextStyle(
                color: fgDim,
                fontSize: 64,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'No thermostat found',
              style: TextStyle(color: fgDim, fontSize: 16),
            ),
          ],
        ),
      );
    }
    final current = entity.currentTemperature;
    final target = entity.targetTemperature;
    // Roadmap 2: the photo's thermostat tile leads with a huge
    // light temperature (68°) and names the thermostat below
    // it — name/state/target move under the number, and the
    // chevrons stay at the tile bottom, flanking the name like
    // the photo. The target line is not in the photo, but the
    // steppers change it, so it stays, small.
    final tempSize = (vmin * 0.20).clamp(72.0, 200.0);
    final metaSize = (vmin * 0.024).clamp(14.0, 22.0);
    // temperature up/down buttons as big
    // as the camera icon's width — camera tile icon is
    // vmin * 0.12, so these use the same size (96 px at
    // 1280x800), touch target 16 px larger.
    final buttonIconSize = vmin * 0.12;
    return GlassTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            current == null
                ? '–'
                : '${current.round()}${entity.temperatureUnit}',
            style: TextStyle(
              color: fg,
              fontSize: tempSize,
              fontWeight: FontWeight.w300,
              height: 0.9,
              letterSpacing: -0.03 * tempSize,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Thermostat',
            style: TextStyle(
              color: fg,
              fontSize: metaSize,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            entity.name,
            style: TextStyle(color: fgDim, fontSize: metaSize),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            stateLabelFor(entity.state),
            style: TextStyle(color: fgDim, fontSize: metaSize),
          ),
          const SizedBox(height: 4),
          Text(
            target == null
                ? 'No target set'
                : 'Target ${target.toStringAsFixed(entity.temperatureUnit == '°F' ? 0 : 1)}${entity.temperatureUnit}',
            style: TextStyle(color: fgDim, fontSize: metaSize),
          ),
          const SizedBox(height: 24),
          // Desktop chevrons sit in a spaced row at the tile bottom.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                iconSize: buttonIconSize,
                style: IconButton.styleFrom(
                  minimumSize: Size(
                    buttonIconSize + 16,
                    buttonIconSize + 16,
                  ),
                ),
                tooltip: 'Lower target',
                onPressed: target == null
                    ? null
                    : () => controller.stepTarget(entity, up: false),
                icon: Icon(Icons.keyboard_arrow_down, color: fgDim),
              ),
              IconButton(
                iconSize: buttonIconSize,
                style: IconButton.styleFrom(
                  minimumSize: Size(
                    buttonIconSize + 16,
                    buttonIconSize + 16,
                  ),
                ),
                tooltip: 'Raise target',
                onPressed: target == null
                    ? null
                    : () => controller.stepTarget(entity, up: true),
                icon: Icon(Icons.keyboard_arrow_up, color: fgDim),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class CameraTile extends StatelessWidget {
  const CameraTile({super.key, required this.camera, required this.onTap});

  final CameraTileEntity? camera;
  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final vmin = math.min(
      MediaQuery.sizeOf(context).width,
      MediaQuery.sizeOf(context).height,
    );
    final labelSize = (vmin * 0.024).clamp(14.0, 22.0);
    final entity = camera;
    if (entity == null) {
      return GlassTile(
        enabled: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.videocam_off,
                color: palette.secondary,
                size: vmin * 0.12,
              ),
              const SizedBox(height: 8),
              Text(
                'No camera found',
                style: TextStyle(
                  color: palette.secondary,
                  fontSize: labelSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }
    // Desktop camera tile has no padding: the image (or fallback)
    // fills it, with the name overlaid at the bottom-left.
    // Roadmap 2: green glass, like the other tiles. The photo's
    // camera tile is a real photograph; with no camera image
    // in sample data this tile honestly stays an icon + name,
    // never a fake photo.
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: dark
              ? const Color(0xFF9FD8BE).withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: palette.text.withValues(alpha: dark ? 0.25 : 0.08),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.videocam,
                    color: palette.text,
                    size: vmin * 0.12,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    entity.name,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: labelSize,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              // Roadmap 6: not a saturated tile — white was
              // invisible on the pale light glass — so the
              // chevron follows the palette in both modes.
              child: Icon(Icons.chevron_right, color: palette.secondary),
            ),
          ],
        ),
      ),
    );
  }
}

class AccessoryTile extends StatelessWidget {
  const AccessoryTile({super.key, required this.accessory, required this.onTap});

  final AccessoryEntity accessory;
  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final isOn = accessory.state == 'on';
    final isLocked = accessory.state == 'locked';
    final icon = switch (accessory.domain) {
      'fan' => Icons.air,
      'lock' => isLocked ? Icons.lock : Icons.lock_open,
      _ => Icons.lightbulb,
    };
    final iconColor = switch (accessory.domain) {
      // Roadmap 6: amber stays (on-state accent, readable on
      // both glass tints); white/white70 was invisible on the
      // pale light glass, so off/locked states follow the
      // palette instead — text in light, near-white in dark.
      'lock' => isLocked ? palette.text : palette.secondary,
      _ => isOn ? Colors.amber : palette.secondary,
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = palette.text;
    final fgDim = palette.secondary;
    final vmin = math.min(
      MediaQuery.sizeOf(context).width,
      MediaQuery.sizeOf(context).height,
    );
    final nameSize = (vmin * 0.024).clamp(14.0, 22.0);
    final stateSize = (vmin * 0.02).clamp(12.0, 18.0);
    return Container(
      decoration: BoxDecoration(
        // Roadmap 2: green glass like the photo's Fan / Door
        // Lock / Lights tiles, same tint as GlassTile.
        color: dark
            ? const Color(0xFF9FD8BE).withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: palette.text.withValues(alpha: dark ? 0.25 : 0.08),
        ),
      ),
      padding: EdgeInsets.all(vmin * 0.025),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: vmin * 0.06),
            const SizedBox(height: 16),
            Text(
              accessory.name,
              style: TextStyle(
                color: fg,
                fontSize: nameSize,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              accessory.stateLabel,
              style: TextStyle(color: fgDim, fontSize: stateSize),
            ),
          ],
        ),
      ),
    );
  }
}

/// Twelve uniform bold ticks and hour/minute hands, matching the
/// old modular clock tile (no date line).
class MiniDialPainter extends CustomPainter {
  MiniDialPainter({required this.now, required this.dark});

  final DateTime now;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    // Roadmap 6: dial hands/ticks follow the palette text
    // (near-white in dark, dark slate in light).
    final fg = AppPalette.of(
      dark ? Brightness.dark : Brightness.light,
    ).text;
    // Desktop dial ring, hour 7 / minute 5 / second 1.5.
    canvas.drawCircle(
      center,
      radius,
      Paint()
      ..color = fg.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1,
    );
    final tickPaint = Paint()
    ..color = fg
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final angle = (i / 12) * 2 * math.pi;
      canvas.drawLine(
        center + Offset(math.sin(angle) * (radius - 10), -math.cos(angle) * (radius - 10)),
        center + Offset(math.sin(angle) * radius, -math.cos(angle) * radius),
        tickPaint,
      );
    }
    void hand(double angle, double length, double width, [Color? color]) {
      final paint = Paint()
      ..color = color ?? fg
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        center,
        center + Offset(math.sin(angle) * length, -math.cos(angle) * length),
        paint,
      );
    }

    hand(((now.hour % 12) + now.minute / 60) / 12 * 2 * math.pi,
        radius * 0.5, 7);
    hand((now.minute + now.second / 60) / 60 * 2 * math.pi,
        radius * 0.75, 5);
    hand(now.second / 60 * 2 * math.pi, radius * 0.85, 1.5,
        fg.withValues(alpha: 0.6));
    canvas.drawCircle(center, 4, Paint()..color = fg);
  }

  @override
  bool shouldRepaint(MiniDialPainter old) => old.now != now;
}


class SceneRow extends StatelessWidget {
  const SceneRow({
    super.key,
    required this.scenes,
    required this.controller,
    required this.wide,
    required this.gap,
  });

  final List<SceneEntity> scenes;
  final HomeModularController controller;
  final bool wide;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final fg = palette.text;
    final fgDim = palette.secondary;
    final tiles = scenes
      .map(
          (scene) => GlassTile(
            child: InkWell(
              onTap: () => controller.activateScene(scene),
              borderRadius: BorderRadius.circular(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome, color: fgDim),
                  const SizedBox(height: 8),
                  Text(
                    scene.name,
                    style: TextStyle(
                      color: fg,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Tap to activate',
                    style: TextStyle(color: fgDim, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        )
      .toList();
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            tiles[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}

class CoverRow extends StatelessWidget {
  const CoverRow({
    super.key,
    required this.covers,
    required this.controller,
    required this.wide,
    required this.gap,
  });

  final List<CoverEntity> covers;
  final HomeModularController controller;
  final bool wide;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final fg = palette.text;
    final fgDim = palette.secondary;
    final tiles = covers.map((cover) {
      final icon = switch (cover.deviceClass) {
        'garage' => Icons.garage,
        'door' => Icons.door_front_door,
        'window' => Icons.window,
        'blind' || 'shade' || 'curtain' => Icons.blinds,
        _ => Icons.blinds_closed,
      };
      final subtitle = cover.currentPosition == null
          ? stateLabelFor(cover.state)
          : '${stateLabelFor(cover.state)} · ${cover.currentPosition!.round()}%';
      return GlassTile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: fgDim),
            const SizedBox(height: 8),
            Text(
              cover.name,
              style: TextStyle(
                color: fg,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              subtitle,
              style: TextStyle(color: fgDim, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: () => controller.coverAction(cover, 'open_cover'),
                  child: const Text('Open'),
                ),
                TextButton(
                  onPressed: () => controller.coverAction(cover, 'close_cover'),
                  child: const Text('Close'),
                ),
                if (cover.isMoving)
                  TextButton(
                    onPressed: () =>
                        controller.coverAction(cover, 'stop_cover'),
                    child: const Text('Stop'),
                  ),
              ],
            ),
          ],
        ),
      );
    }).toList();
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            tiles[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}
