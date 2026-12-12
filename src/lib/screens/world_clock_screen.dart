import 'dart:async';

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/world_clock_controller.dart';
import '../services/world_clock_data.dart';
import '../services/clock_format.dart';
import '../widgets/app_back_gestures.dart';

/// World Clock app : the full zone list, not the
/// face's 3-zone glance. Every chosen zone shows its current
/// time plus a day/night indication (sun 06:00–17:59 local,
/// moon otherwise). Zones are added from the supported list,
/// removed, and reordered with up/down buttons — the same
/// worldClockZones list Settings > Advanced edits, so an edit
/// here and an edit there never diverge. The face stays a
/// 3-zone glance at the first three zones in this order.
class WorldClockAppView extends StatefulWidget {
  const WorldClockAppView({super.key, required this.controller, this.onBack});

  final WorldClockController controller;

  /// Back to the Apps Drawer. Null hides the header back button.
  final VoidCallback? onBack;

  @override
  State<WorldClockAppView> createState() => _WorldClockAppViewState();
}

class _WorldClockAppViewState extends State<WorldClockAppView> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _timer = Timer.periodic(
      const Duration(seconds: 30),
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
    final palette = AppPalette.ofContext(context);
    final zones = widget.controller.zones;
    final remaining = kWorldClockOffsetsMinutes.keys
      .where((zone) => !zones.contains(zone))
      .toList();
    final nowUtc = _now.toUtc();
    // Roadmap 6: ground, text, and rows follow the palette —
    // fully light in Light mode, fully dark in Dark mode.
    // The glass rows are replaced by a palette row with the
    // same padding and corner radius: HomeViewGlassRow's
    // white-12% fill is invisible on the light ground, so the
    // rows would lose all definition in Light mode. The
    // sun/moon day/night icon is content and stays as-is.
    return Container(
      color: palette.ground,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (widget.onBack != null)
                    AppBackButton(
                      onBack: widget.onBack!,
                      color: palette.text,
                    ),
                  Text(
                    'World Clock',
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'The face shows the first 3 zones in this order.',
                style: TextStyle(color: palette.secondary),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: zones.isEmpty
                    ? Center(
                        child: Text(
                          'No time zones added yet.',
                          style: TextStyle(color: palette.secondary),
                        ),
                      )
                    : ListView.builder(
                        itemCount: zones.length,
                        itemBuilder: (context, index) {
                          final zone = zones[index];
                          final supported = isSupportedZone(zone);
                          final daytime = isDaytimeInZone(nowUtc, zone);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _PaletteRow(
                              palette: palette,
                              child: Row(
                                children: [
                                  Icon(
                                    daytime
                                        ? Icons.wb_sunny
                                        : Icons.nights_stay,
                                    color: palette.secondary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          zoneLabel(zone),
                                          style: TextStyle(
                                            color: palette.text,
                                            fontSize: 20,
                                          ),
                                        ),
                                        Text(
                                          supported
                                              ? '$zone · ${daytime ? 'Day' : 'Night'}'
                                              : '$zone — shown as UTC, '
                                                  'offset not in the curated list',
                                          style: TextStyle(
                                            color: palette.secondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    formatTime(timeInZone(nowUtc, zone)),
                                    style: TextStyle(
                                      color: palette.text,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: Icon(
                                      Icons.arrow_upward,
                                      color: palette.secondary,
                                    ),
                                    tooltip: 'Move up',
                                    onPressed: index == 0
                                        ? null
                                        : () => widget.controller.moveZone(
                                              index,
                                              index - 1,
                                            ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.arrow_downward,
                                      color: palette.secondary,
                                    ),
                                    tooltip: 'Move down',
                                    onPressed: index == zones.length - 1
                                        ? null
                                        : () => widget.controller.moveZone(
                                              index,
                                              index + 1,
                                            ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: palette.secondary,
                                    ),
                                    tooltip: 'Remove',
                                    onPressed: () =>
                                        widget.controller.removeZone(zone),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (remaining.isNotEmpty) ...[
                const SizedBox(height: 8),
                _PaletteRow(
                  palette: palette,
                  child: DropdownButton<String>(
                    underline: const SizedBox.shrink(),
                    hint: Text(
                      'Add a time zone',
                      style: TextStyle(color: palette.secondary),
                    ),
                    dropdownColor: palette.surface,
                    style: TextStyle(color: palette.text, fontSize: 18),
                    items: remaining
                      .map(
                          (zone) => DropdownMenuItem(
                            value: zone,
                            child: Text('${zoneLabel(zone)} ($zone)'),
                          ),
                        )
                      .toList(),
                    onChanged: (zone) {
                      if (zone != null) widget.controller.addZone(zone);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Roadmap 6 palette row: the same shape as the old glass
/// row (16 padding, 24 corner radius) but filled with the
/// palette surface and a palette divider border, so the row
/// reads in both modes. The glass row's white-12% fill is
/// invisible on the light ground.
class _PaletteRow extends StatelessWidget {
  const _PaletteRow({required this.palette, required this.child});

  final AppPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.divider),
      ),
      child: child,
    );
  }
}
