import 'dart:async';

import 'package:flutter/material.dart';

import '../faces/live_activities_face.dart';
import '../services/alarm_controller.dart';
import '../services/alarm_data.dart';
import '../services/app_theme.dart';
import '../services/calendar_controller.dart';
import '../services/clock_format.dart';
import '../services/home_modular_controller.dart';
import '../services/media_controller.dart';
import '../services/timer_controller.dart';
import '../services/timer_data.dart';
import '../services/todo_controller.dart';
import '../services/weather_controller.dart';
import '../services/weather_data.dart';

/// the far view: distance-adaptive simplicity.
/// Near shows the current face in full detail; far shows the
/// SAME face reduced to a big clock, its title, and at most 2
/// essentials — nothing else. It is a presentation of the
/// current face, not a face switch: the face id underneath does
/// not change, and any activity returns to that face in full.
///
/// Essentials come only from the HA controllers the face
/// already uses — nothing is invented. A face with no short
/// essential (Clock, Flow, Photos, Cameras, Doorbell, Safety,
/// World Clock) shows just the clock and title, which still
/// satisfies "at most 2": the cap is a maximum, not a quota.
/// The function itself caps at 2, and the widget caps again
/// (defence in depth: a caller passing more still shows 2).
List<String> farEssentialsFor(
  String faceId, {
  required TimerController timers,
  required MediaController media,
  required CalendarController calendar,
  required WeatherController weather,
  required HomeModularController homeModular,
  required TodoController todos,
  required AlarmController alarms,
  required DateTime now,
}) {
  final essentials = <String>[];
  switch (faceId) {
    case 'timer':
      final timer = liveTimer(timers.timers);
      if (timer != null) {
        final remaining = formatClock(
          remainingAt(timer, now.millisecondsSinceEpoch),
        );
        essentials.add(
          remaining.isEmpty
              ? timer.name
              : '${timer.name} · $remaining',
        );
      }
    case 'media':
      final player = nowPlayingMedia(media.players);
      if (player != null) essentials.add(player.displayTitle);
    case 'calendar':
      final event = nextUpcomingEvent(calendar.events, now);
      if (event != null) essentials.add(event.summary);
    case 'weather':
      final current = weather.current;
      if (current != null) {
        essentials.add(
          '${_formatTemp(current.temperature, current.temperatureUnit)} '
          '${conditionLabel(current.condition)}',
        );
      }
    case 'home-modular':
      final climate = homeModular.climate;
      if (climate?.currentTemperature != null) {
        essentials.add(
          '${climate!.name} · '
          '${_formatTemp(climate.currentTemperature!, climate.temperatureUnit)}',
        );
      }
      final onAccessories = homeModular.accessories
        .where((a) => a.state == 'on')
        .toList();
      if (onAccessories.isNotEmpty) {
        essentials.add('${onAccessories.length} on');
      }
    case 'reminders':
      final open = todos.selectedItems
        .where((item) => !item.isCompleted)
        .length;
      if (open > 0) essentials.add('$open to do');
    case 'alarms':
      final next = _nextAlarm(alarms.alarms, now);
      if (next != null) {
        final hour = next.timeMinutes ~/ 60;
        final minute = next.timeMinutes % 60;
        final label = next.label.isEmpty ? 'Alarm' : next.label;
        essentials.add(
          '$label · ${formatTime12h(DateTime(now.year, now.month, now.day, hour, minute))}',
        );
      }
    default:
      break;
  }
  return essentials.take(2).toList();
}

String _formatTemp(double value, String unit) {
  final text = value == value.truncateToDouble()
      ? value.truncate().toString()
      : value.toStringAsFixed(1);
  return '$text$unit';
}

/// The next enabled alarm after [now] (today's remaining alarms
/// first, else tomorrow's earliest). Local kiosk alarms only —
/// the same list the Alarms face manages.
Alarm? _nextAlarm(List<Alarm> alarms, DateTime now) {
  final enabled = alarms.where((a) => a.enabled).toList();
  if (enabled.isEmpty) return null;
  final nowMinutes = now.hour * 60 + now.minute;
  enabled.sort((a, b) => a.timeMinutes.compareTo(b.timeMinutes));
  for (final alarm in enabled) {
    if (alarm.timeMinutes > nowMinutes) return alarm;
  }
  return enabled.first;
}

/// The far view itself: big clock, face title, at most 2
/// essentials. Full-screen and opaque, so a tap on it wakes
/// to the near view (via the shell's [onWake]) and cannot
/// press a control on the detailed face underneath — the
/// detailed face is not even built while far shows.
class FarFaceView extends StatefulWidget {
  const FarFaceView({
    super.key,
    required this.title,
    required this.essentials,
    required this.onWake,
  });

  /// The current face's title (e.g. "Weather").
  final String title;

  /// At most 2 are shown; extras are dropped, never wrapped
  /// onto a second row or a scrollable.
  final List<String> essentials;

  /// Called on any tap: the shell records activity, which
  /// returns the presentation to near (the same face).
  final void Function() onWake;

  @override
  State<FarFaceView> createState() => _FarFaceViewState();
}

class _FarFaceViewState extends State<FarFaceView> {
  late Timer _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Roadmap 6: the far view follows the palette — light ground
    // with dark text in Light mode, dark ground with light text
    // in Dark mode. It was black with white text in both modes.
    final palette = AppPalette.ofContext(context);
    final shown = widget.essentials.take(2).toList();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onWake,
      child: Container(
        color: palette.ground,
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatTime12h(_now),
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 96,
                    fontWeight: FontWeight.w200,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: palette.secondary,
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final essential in shown) ...[
                  const SizedBox(height: 12),
                  Text(
                    essential,
                    style: TextStyle(
                      color: palette.secondary,
                      fontSize: 22,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
