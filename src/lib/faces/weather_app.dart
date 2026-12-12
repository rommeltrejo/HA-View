import 'dart:async';
import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/weather_controller.dart';
import '../services/weather_data.dart';
import '../widgets/app_back_gestures.dart';
import '../widgets/homeview_glass.dart';
import 'weather_shared.dart';

part 'weather_cells.dart';

class _WeatherAppGlass extends StatelessWidget {
  const _WeatherAppGlass({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The glass stays blue glass (the approved
    // Apple look), but its lightness follows the mode —
    // bright blue over the day sky in light mode, deep navy
    // over the night sky in dark mode, so the panels are
    // never light on a dark ground. White text on the glass
    // reads in both modes, so the glass contents are
    // unchanged.
    final dark =
        AppPalette.ofContext(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (dark ? const Color(0xFF123A5F) : const Color(0xFF2E6FB8))
          .withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
        ),
      ),
      child: child,
    );
  }
}

class WeatherAppView extends StatefulWidget {
  const WeatherAppView({
    super.key,
    required this.weatherController,
    this.onBack,
    this.backController,
  });

  final WeatherController weatherController;

  /// Back to the Apps Drawer. Null hides the back button in
  /// the top row. With the locations menu open, back closes
  /// the menu first.
  final VoidCallback? onBack;

  /// Registers the menu-close back step with the shell, so
  /// back swipes close the menu before leaving.
  final AppBackController? backController;

  @override
  State<WeatherAppView> createState() => _WeatherAppViewState();
}

enum _ConditionsMetric { temperature, precipitation }

class _WeatherAppViewState extends State<WeatherAppView> {
  /// Conditions toggle: temperature (cloud) or precipitation
  /// (drop). Wind is shown but disabled — HA's hourly
  /// forecast has no hourly wind, so it is n/a, not hidden.
  _ConditionsMetric _metric = _ConditionsMetric.temperature;
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.weatherController.addListener(_onChanged);
    // Clock at the top right, like the Apple photo (10:09):
    // refresh every 30 seconds so it crosses a minute
    // boundary within half a minute.
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    widget.backController?.setHandler(null);
    _timer.cancel();
    widget.weatherController.removeListener(_onChanged);
    super.dispose();
  }

  /// Back steps inside the app first: an open locations
  /// menu closes; otherwise back leaves the app (the
  /// shell's drawer destination).
  void _handleBack() {
    if (_menuOpen) {
      setState(() => _menuOpen = false);
    } else {
      widget.onBack?.call();
    }
  }

  /// Device clock, like the Apple photo's top right:
  /// hour:minute, 12-hour, no AM/PM suffix, e.g. 10:09.
  String _clockLabel() {
    final hour = _now.hour % 12 == 0 ? 12 : _now.hour % 12;
    return '$hour:${_now.minute.toString().padLeft(2, '0')}';
  }

  /// Left menu overlay, open or closed. Replaces the old
  /// centred Locations popup (2026-10-31): the
  /// panel slides in from the left, covers 1/3 of the
  /// screen, and the app stays visible behind it.
  bool _menuOpen = false;

  void _onChanged() {
    if (mounted) setState(() {});
  }

  String _dayLabel(DateTime date) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${days[date.weekday - 1]} ${date.month}/${date.day}';
  }

  String _hourLabel(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final suffix = date.hour < 12 ? 'AM' : 'PM';
    return '$hour $suffix';
  }

  @override
  Widget build(BuildContext context) {
    widget.backController?.setHandler(_menuOpen ? _handleBack : null);
    // Everything around the sky follows the
    // palette — the no-data ground, the empty state, and
    // the locations menu below. Text on the sky itself
    // stays white in both modes (day sky in light, night
    // sky in dark — both dark enough for white).
    final palette = AppPalette.ofContext(context);
    final dark = palette.brightness == Brightness.dark;
    final controller = widget.weatherController;
    final current = controller.current;
    final hourlyRows =
        controller.forecastType == 'hourly' ? controller.forecast : const <ForecastRow>[];
    final dailyRows = controller.dailyForecast.isNotEmpty
        ? controller.dailyForecast
        : controller.forecastType == 'daily'
            ? controller.forecast
            : const <ForecastRow>[];
    final now = DateTime.now();
    String? highLow;
    for (final row in dailyRows) {
      if (row.datetime.year == now.year &&
          row.datetime.month == now.month &&
          row.datetime.day == now.day) {
        highLow = row.low == null
            ? 'H:${row.temperature.round()}°'
            : 'H:${row.temperature.round()}°  L:${row.low!.round()}°';
        break;
      }
    }
    final highlights = <Widget>[];
    if (highLow != null) {
      highlights.add(
        Text(
          highLow,
          style: const TextStyle(color: Colors.white70, fontSize: 20),
        ),
      );
    }
    if (current?.feelsLike != null) {
      highlights.add(
        Text(
          'Feels like ${current!.feelsLike!.round()}°',
          style: const TextStyle(color: Colors.white70, fontSize: 20),
        ),
      );
    }
    if (current?.humidity != null) {
      highlights.add(
        Text(
          'Humidity ${current!.humidity!.round()}%',
          style: const TextStyle(color: Colors.white70, fontSize: 20),
        ),
      );
    }
    if (current?.windSpeed != null) {
      highlights.add(
        Text(
          'Wind ${current!.windSpeed!.round()} ${current.windUnit}',
          style: const TextStyle(color: Colors.white70, fontSize: 20),
        ),
      );
    }
    // Rechecked against the true HomeView app
    // photo from apple.com): the app top is the Apple top —
    // city centred, huge temperature, condition, H/L — over
    // a full-bleed sky, not a small banner, and the hourly
    // forecast is a horizontal Conditions strip, not a
    // vertical list. The sky is the app's painted sky
    // (HA gives no photo); the values are all HA data.
    // No cloud/rain/wind tabs: HA's hourly forecast has
    // temperature and precipitation but no hourly wind, so
    // a wind tab would show nothing hourly — a dead tab
    // is not added. The strip shows temperature; the
    // precipitation values stay in the Daily rows.
    final sky = current == null
        ? null
        : skyFor(
            condition: current.condition,
            isDaytime: isDaytimeFor(
              condition: current.condition,
              now: now,
            ),
          );
    return Stack(
      children: [
        if (sky != null) Positioned.fill(child: SkyBackground(sky: sky)),
        if (sky == null) Container(color: palette.ground),
        SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top status row, like the Apple photo:
              // menu icon top left, device time top right.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    if (widget.onBack != null) ...[
                      AppBackButton(
                        scrim: true,
                        onBack: _handleBack,
                      ),
                      const SizedBox(width: 8),
                    ],
                    GestureDetector(
                      onTap: () => setState(() => _menuOpen = true),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.25),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.list,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _clockLabel(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (hourlyRows.isEmpty && dailyRows.isEmpty && current == null)
                Expanded(
                  child: Center(
                    child: Text(
                      'No forecast yet',
                      style: TextStyle(color: palette.secondary),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (current != null) ...[
                        // Apple top: city, huge temp, condition, H/L.
                        Text(
                          current.name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 42,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${current.temperature.round()}°',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.95),
                            fontSize: 120,
                            fontWeight: FontWeight.w200,
                            height: 1.0,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.30),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          conditionLabel(current.condition),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (highLow != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            highLow,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                            ),
                          ),
                        ],
                        const SizedBox(height: 36),
                      ],
                      if (hourlyRows.isNotEmpty) ...[
                        // Conditions toggle (2026-10-31
                        // correction): Apple has ONE strip with
                        // a toggle — cloud / drop / wind — not
                        // two stacked rows. Cloud = temperature
                        // strip, drop = precipitation strip,
                        // wind = shown disabled (n/a, HA has
                        // no hourly wind). Big cells, spread
                        // across the full panel width.
                        _WeatherAppGlass(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Conditions',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white
                                        .withValues(alpha: 0.15),
                                      borderRadius:
                                          BorderRadius.circular(24),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _toggleSegment(
                                          icon: Icons.cloud,
                                          selected: _metric ==
                                              _ConditionsMetric.temperature,
                                          enabled: true,
                                          onTap: () => setState(() => _metric =
                                              _ConditionsMetric.temperature),
                                        ),
                                        _toggleSegment(
                                          icon: Icons.water_drop,
                                          selected: _metric ==
                                              _ConditionsMetric.precipitation,
                                          enabled: true,
                                          onTap: () => setState(() => _metric =
                                              _ConditionsMetric.precipitation),
                                        ),
                                        _toggleSegment(
                                          icon: Icons.air,
                                          selected: false,
                                          enabled: false,
                                          onTap: null,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _metric == _ConditionsMetric.temperature
                                    ? 'Temperature (${current?.temperatureUnit ?? '°'})'
                                    : 'Precipitation',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 18,
                                ),
                              ),
                              const SizedBox(height: 16),
                              _conditionsStrip(
                                cells: _metric == _ConditionsMetric.temperature
                                    ? [
                                        if (current != null)
                                          _hourCell(
                                            label: 'Now',
                                            condition: current.condition,
                                            temperature: current.temperature,
                                          ),
                                        for (final row in hourlyRows)
                                          _hourCell(
                                            label:
                                                _hourLabelCompact(row.datetime),
                                            condition: row.condition,
                                            temperature: row.temperature,
                                          ),
                                      ]
                                    : [
                                        if (current != null)
                                          _precipCell(
                                            label: 'Now',
                                            value: null,
                                          ),
                                        for (final row in hourlyRows)
                                          _precipCell(
                                            label:
                                                _hourLabelCompact(row.datetime),
                                            value: row.precipitationProbability,
                                          ),
                                      ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (dailyRows.isNotEmpty) ...[
                        _WeatherAppGlass(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const HomeViewSectionLabel(label: 'Daily'),
                              const SizedBox(height: 4),
                              for (final row in dailyRows)
                                _row(row, daily: true),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (highlights.isNotEmpty)
                        _WeatherAppGlass(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const HomeViewSectionLabel(label: 'Highlights'),
                              const SizedBox(height: 8),
                              for (final line in highlights) ...[
                                line,
                                const SizedBox(height: 4),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // Left menu overlay (2026-10-31, iPhone
        // list style, not a popup): a dimmed barrier over
        // the app — the app stays visible on the right
        // two-thirds — plus a panel 1/3 of the screen wide
        // on the left, with one card per HA location.
        // No search bar and no per-city time: HA has no
        // city search and no timezone per weather entity,
        // so both would be faked. Cards show name,
        // condition and temperature, all real HA data;
        // H/L stays on the app top after a location is
        // picked, since HA fetches it per entity.
        if (_menuOpen) ...[
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _menuOpen = false),
              child: Container(
                color: Colors.black.withValues(alpha: 0.35),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: MediaQuery.sizeOf(context).width / 3,
              height: double.infinity,
              child: Container(
                // Roadmap 6: the menu panel follows the
                // palette — white in light mode, dark in
                // dark mode — never the fixed light grey.
                color: palette.surface,
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding:
                            const EdgeInsets.fromLTRB(16, 8, 8, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Weather',
                                style: TextStyle(
                                  color: palette.text,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _menuOpen = false),
                              icon: Icon(
                                Icons.close,
                                color: palette.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            for (final entity
                                in controller.entities)
                              Padding(
                                padding:
                                    const EdgeInsets.only(bottom: 4),
                                child: GestureDetector(
                                  onTap: () {
                                    // Tapping the already-selected
                                    // location must NOT clear the
                                    // forecast: selectEntity clears
                                    // it to wait for a new HA
                                    // subscription, so only call
                                    // it when the pick changes.
                                    if (entity.entityId !=
                                        current?.entityId) {
                                      controller.selectEntity(
                                          entity.entityId);
                                    }
                                    setState(
                                        () => _menuOpen = false);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      // macOS list style (
                                      // 2026-10-31): plain rows on
                                      // a light panel, not sky
                                      // cards. Selected row gets
                                      // a grey-blue highlight,
                                      // like My Location in the
                                      // macOS screenshot; other
                                      // rows stay transparent.
                                      // No per-city time and no
                                      // H/L here: HA entity state
                                      // gives neither — time
                                      // needs a timezone per
                                      // entity and H/L needs
                                      // that entity's forecast,
                                      // which loads after it is
                                      // picked. Rows show name,
                                      // condition and temp only.
                                      // Roadmap 6: the selected
                                      // row keeps its grey-blue
                                      // highlight in light mode;
                                      // in dark mode a light
                                      // highlight would be a
                                      // mixed state, so selection
                                      // is the palette primary
                                      // at low alpha instead
                                      // (primary is the palette's
                                      // selection colour).
                                      color: entity.entityId ==
                                              current?.entityId
                                          ? (dark
                                              ? palette.primary.withValues(
                                                  alpha: 0.25)
                                              : const Color(0xFFB8C2CC))
                                          : Colors.transparent,
                                      borderRadius:
                                          BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                entity.name,
                                                style: TextStyle(
                                                  color: palette.text,
                                                  fontSize: 22,
                                                  fontWeight:
                                                      FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Text(
                                              '${entity.temperature.round()}°',
                                              style: TextStyle(
                                                color: palette.text,
                                                fontSize: 40,
                                                fontWeight:
                                                    FontWeight.w300,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          conditionLabel(
                                              entity.condition),
                                          style: TextStyle(
                                            color: palette.secondary,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Container(
                                          height: 1,
                                          color: palette.divider,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],

      ],
    );
  }

  /// One cell of the Conditions hourly strip: hour on top,
  /// condition icon in the middle, temperature below —
  /// like the Apple strip: 20pt labels, 32pt icon (40pt
  /// was oversized and made the strip look off).
}
