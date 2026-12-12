import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/safety_controller.dart';
import '../services/safety_data.dart';
import '../widgets/complication_tile.dart';

class SafetyView extends StatefulWidget {
  const SafetyView({super.key, required this.controller, this.onOpenHaApp});

  final SafetyController controller;

  /// Working tap destination for an alert tile (the HA app).
  /// Null renders alert tiles without any tap affordance.
  final void Function()? onOpenHaApp;

  @override
  State<SafetyView> createState() => _SafetyViewState();
}

String _formatLastChanged(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}

class _SafetyViewState extends State<SafetyView> {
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
    // Alert only: clear sensors are not face tiles.
    final alerts =
        widget.controller.sensors.where((sensor) => sensor.isAlert).toList();
    if (alerts.isEmpty) {
      return Container(
        color: palette.ground,
        child: Center(
          child: Text(
            widget.controller.sensors.isEmpty
                ? 'No smoke or CO sensors found'
                : 'No active safety alerts',
            style: TextStyle(color: colorScheme.onSurface, fontSize: 20),
          ),
        ),
      );
    }
    return Container(
      color: palette.ground,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: alerts.map((sensor) => _sensorTile(sensor)).toList(),
      ),
    );
  }

  Widget _sensorTile(SafetySensor sensor) {
    final colorScheme = Theme.of(context).colorScheme;
    final tile = Card(
      color: colorScheme.errorContainer,
      child: ListTile(
        leading: Icon(
          Icons.warning_amber,
          color: colorScheme.onErrorContainer,
        ),
        title: Text(
          sensor.name,
          style: TextStyle(
            color: colorScheme.onErrorContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: sensor.lastChanged == null
            ? null
            : Text(
                'Last changed ${_formatLastChanged(sensor.lastChanged!)}',
                style: TextStyle(color: colorScheme.onErrorContainer),
              ),
        trailing: Text(
          'ALERT',
          style: TextStyle(
            color: colorScheme.error,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
    final onOpenHaApp = widget.onOpenHaApp;
    if (onOpenHaApp == null) return tile;
    return ComplicationTile(onTap: onOpenHaApp, child: tile);
  }
}
