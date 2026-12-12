import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/doorbell_controller.dart';
import '../services/doorbell_data.dart';
import '../widgets/complication_tile.dart';

class DoorbellView extends StatefulWidget {
  const DoorbellView({
    super.key,
    required this.controller,
    this.glance = false,
    this.onOpenApp,
  });

  final DoorbellController controller;

  /// Glance: active (ringing / motion) sensors only.
  /// False (the default) is the full sensor list.
  final bool glance;

  /// Destination for an active alert tile: the Home
  /// Camera app, where the feeds live. Null renders alert tiles
  /// plain — never a dead tap. Ignored in the full view.
  final void Function()? onOpenApp;

  @override
  State<DoorbellView> createState() => _DoorbellViewState();
}

String _formatLastChanged(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}

class _DoorbellViewState extends State<DoorbellView> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final palette = AppPalette.ofContext(context);
    final sensors = widget.controller.sensors;
    if (widget.glance) {
      final active =
          sensors.where((sensor) => sensor.isActive).toList();
      if (active.isEmpty) {
        return Container(
          color: palette.ground,
          child: Center(
            child: Text(
              'No doorbell ring',
              style: TextStyle(color: colorScheme.onSurface, fontSize: 20),
            ),
          ),
        );
      }
      final onOpenApp = widget.onOpenApp;
      return Container(
        color: palette.ground,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: active
            .map(
                (sensor) => onOpenApp == null
                    ? _sensorTile(sensor)
                    : ComplicationTile(
                        onTap: onOpenApp,
                        child: _sensorTile(sensor),
                      ),
              )
            .toList(),
        ),
      );
    }
    if (sensors.isEmpty) {
      return Container(
        color: palette.ground,
        child: Center(
          child: Text(
            'No doorbell or motion sensors found',
            style: TextStyle(color: colorScheme.onSurface, fontSize: 20),
          ),
        ),
      );
    }
    return Container(
      color: palette.ground,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: sensors.map((sensor) => _sensorTile(sensor)).toList(),
      ),
    );
  }

  Widget _sensorTile(DoorbellSensor sensor) {
    final colorScheme = Theme.of(context).colorScheme;
    final active = sensor.isActive;
    return Card(
      color: active
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerHighest,
      child: ListTile(
        leading: Icon(
          sensor.deviceClass == 'motion'
              ? Icons.directions_run
              : Icons.doorbell_outlined,
          color: active ? colorScheme.onPrimaryContainer : colorScheme.onSurface,
        ),
        title: Text(
          sensor.name,
          // Active tile sits on the primary fill, so its text
          // must be the on-primary-container colour — the
          // surface text was unreadable on it in both modes
          // (dark on saturated blue in Light, white on pale
          // blue in Dark). Fixed 2026-11-10 from the reference
          // screenshot review.
          style: TextStyle(
            color: active
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurface,
          ),
        ),
        subtitle: sensor.lastChanged == null
            ? null
            : Text(
                'Last changed ${_formatLastChanged(sensor.lastChanged!)}',
                style: TextStyle(
                  color: active
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                ),
              ),
        trailing: Text(
          sensor.stateLabel,
          style: TextStyle(
            color: active
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurfaceVariant,
            fontWeight: active ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

/// Doorbell ring banner inside the Home Camera app (
/// 3): when a doorbell/motion sensor is active, the camera app
/// says so above the feeds, since there is no separate Doorbell
/// app. This is status text, not a tile — it taps nowhere, and
/// it renders nothing when nothing is ringing. The feeds
/// themselves are the camera grid below it.
class DoorbellAlertBanner extends StatelessWidget {
  const DoorbellAlertBanner({super.key, required this.controller});

  final DoorbellController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final active = controller.sensors
          .where((sensor) => sensor.isActive)
          .toList();
        if (active.isEmpty) return const SizedBox.shrink();
        final colorScheme = Theme.of(context).colorScheme;
        return Container(
          color: colorScheme.primaryContainer,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.doorbell_outlined,
                color: colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Doorbell: ${active.map((sensor) => sensor.name).join(', ')}',
                  style: TextStyle(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
