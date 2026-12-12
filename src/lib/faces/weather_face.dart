import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/clock_format.dart';
import '../services/weather_controller.dart';
import '../services/weather_data.dart';
import '../widgets/complication_tile.dart';
import 'weather_shared.dart';

class WeatherView extends StatefulWidget {
  const WeatherView({
    super.key,
    required this.weatherController,
    this.onOpenHaApp,
    this.onOpenApp,
  });

  final WeatherController weatherController;

  /// Working tap destination for the glance tile (the HA app).
  /// Null renders the glance without any tap affordance.
  final void Function()? onOpenHaApp;

  /// Destination: the Weather app. Wins over
  /// [onOpenHaApp] when both are set.
  final void Function()? onOpenApp;

  @override
  State<WeatherView> createState() => _WeatherViewState();
}

class _WeatherViewState extends State<WeatherView> {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.weatherController.addListener(_onChanged);
    // 30 seconds: the photo's top-right clock stays current
    // without a per-second rebuild.
    _clockTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    widget.weatherController.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final weather = widget.weatherController.current;
    if (weather == null) {
      // Roadmap 6: the empty state follows the palette —
      // ground + palette text, not the old fixed dark blue.
      final palette = AppPalette.ofContext(context);
      return Container(
        color: palette.ground,
        child: Center(
          child: Text(
            'No weather found',
            style: TextStyle(color: palette.text, fontSize: 20),
          ),
        ),
      );
    }
    final now = _now;
    final size = MediaQuery.sizeOf(context);
    // Roadmap 2 (HomeView photo): a sky, not a dark glass tile.
    // Painted gradient + cloud blobs — a real sky photograph
    // cannot be bundled (it would be Apple's photo), and the
    // gradient the HomeView restyle removed is back in the
    // photo's shape: pale cloudy top, deeper blue below. The
    // place name is gone from the face, like the photo; the
    // Weather app header still names the place, and the entity
    // picker there still identifies it when there is more than
    // one. Sunset and AQI are NOT shown: HA's weather entity
    // carries neither, and inventing them would be fake data.
    // Wind and Humidity are shown when HA reports them.
    // Second Roadmap 2 pass (2026-10-30): the colour
    // fix shrank everything and the face looked almost empty
    // with the same data as Apple's — Apple's things are
    // bigger. Scale back UP, keeping the muted colours.
    // Larger reference (93214, same Apple face, clearer):
    // the 54° is about 60% of the screen width, top text
    // and the bottom row are substantial, and clouds fill
    // the top third. The first size pass only reached
    // about 40% temp width, so scale further here.
    final pad = (size.width * 0.05).clamp(24.0, 80.0);
    final subSize = (size.width * 0.038).clamp(26.0, 52.0);
    // H/L range: desktop shows today's daily high/low, even when
    // the grid is hourly — it subscribes to the daily forecast too
    // when the entity supports both, and the range comes from that
    // daily record, never hourly extrema. Photo format: H57° L49°.
    String? range;
    final rangeRows = widget.weatherController.forecastType == 'daily'
        ? widget.weatherController.forecast
        : widget.weatherController.dailyForecast;
    for (final row in rangeRows) {
      if (row.datetime.year == now.year &&
          row.datetime.month == now.month &&
          row.datetime.day == now.day) {
        final parts = <String>['H${row.temperature.round()}°'];
        if (row.low != null) parts.add('L${row.low!.round()}°');
        range = parts.join('  ');
        break;
      }
    }
    // Photo temperature: translucent pale, weight 200,
    // left-aligned, and LARGE and prominent — Apple's temp
    // fills its square frame, it does not sit small in the
    // middle of an empty sky. The previous colour fix
    // shrank it to a quarter of the height; that was the
    // wrong direction. Alpha 0.65 stays, so it still blends
    // into the sky the way Apple's frosted temp does, but
    // the size is back to the first Roadmap 2 scale, then
    // further: the larger Apple reference puts the temp
    // at about 60% of the screen width, which the 300px
    // cap did not reach in landscape.
    final tempSize = math.min(
      math.max(size.width * 0.36, 200.0),
      math.min(size.height * 0.52, 420.0),
    );
    final stats = <Widget>[];
    if (weather.windSpeed != null) {
      stats.add(
        _WeatherStat(
          icon: Icons.air,
          value:
              '${weather.windSpeed!.round()} ${weather.windUnit}'.trim(),
          label: 'Wind',
        ),
      );
    }
    if (weather.humidity != null) {
      stats.add(
        _WeatherStat(
          icon: Icons.water_drop,
          value: '${weather.humidity!.round()}%',
          label: 'Humidity',
        ),
      );
    }
    final content = Stack(
      children: [
        Positioned.fill(
          child: SkyBackground(
            sky: skyFor(
              condition: weather.condition,
              isDaytime: isDaytimeFor(condition: weather.condition, now: now),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      conditionIconData(weather.condition),
                      color: Colors.white,
                      size: subSize + 4,
                      shadows: const [
                        Shadow(
                          color: Color(0x59000000),
                          blurRadius: 10,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        conditionLabel(weather.condition),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: subSize,
                          fontWeight: FontWeight.w500,
                          shadows: const [
                            Shadow(
                              color: Color(0x59000000),
                              blurRadius: 10,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      formatTime12h(now),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: subSize,
                        fontWeight: FontWeight.w600,
                        shadows: const [
                          Shadow(
                            color: Color(0x59000000),
                            blurRadius: 10,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (range != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    range,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: subSize * 0.85,
                      shadows: const [
                        Shadow(
                          color: Color(0x59000000),
                          blurRadius: 10,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ],
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${weather.temperature.round()}°',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: tempSize,
                        fontWeight: FontWeight.w200,
                        height: 1.0,
                        letterSpacing: -0.05 * tempSize,
                        // Legibility pass (2026-10-30):
                        // clouds drift behind the top of the
                        // temperature, so the translucent temp
                        // gets a subtle shadow. Size and muted
                        // colour are unchanged.
                        shadows: const [
                          Shadow(
                            color: Color(0x4D1B3A5E),
                            blurRadius: 16,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (stats.isNotEmpty)
                  // Apple's bottom row spreads its items to
                  // the edges, not as a centred pair, so with
                  // only Wind and Humidity (Sunset/AQI are
                  // not in HA data) they sit left and right.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: stats,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    final onTap = widget.onOpenApp ?? widget.onOpenHaApp;
    return onTap == null
        ? content
        : ComplicationTile(onTap: onTap, child: content);
  }
}

/// One bottom-row stat from the HomeView photo: value on top,
/// label below, small icon above the value.
class _WeatherStat extends StatelessWidget {
  const _WeatherStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    // Second Roadmap 2 pass: Apple's bottom row is
    // substantial, not a tiny pair in the corners. Scale
    // the icons, values, and labels up with the screen.
    final width = MediaQuery.sizeOf(context).width;
    final iconSize = (width * 0.04).clamp(36.0, 56.0);
    final valueSize = (width * 0.03).clamp(26.0, 42.0);
    final labelSize = (width * 0.022).clamp(20.0, 30.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white, size: iconSize),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: valueSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: labelSize,
          ),
        ),
      ],
    );
  }
}

/// Painted sky for the Weather face (and the Weather app's
/// current-conditions card): a vertical gradient with soft
/// cloud blobs, in the day / night / storm palette the old
/// sky helpers already describe. No photograph is bundled.
///
/// Legibility pass (2026-10-30): Apple's clouds move,
/// HA View's were static, and the large white blobs sat behind
/// the header row and the top of the temperature, washing the
/// white text out. So the cloud band now starts below the
/// header row, and the clouds drift slowly and horizontally,
/// looping, staying inside that band — they never move up
/// over the header text. The gradient and stars do not move.
