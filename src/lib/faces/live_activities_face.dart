import 'dart:async';

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/calendar_controller.dart';
import '../services/calendar_data.dart';
import '../services/media_controller.dart';
import '../services/media_data.dart';
import '../services/timer_controller.dart';
import '../services/timer_data.dart';

/// The live timer, if any: an active timer first, else a paused
/// one. An idle timer is not a live activity, so a list of only
/// idle timers yields null. Ordering follows [selectTimers]
/// (soonest-ending active first, then soonest-ending paused).
TimerEntity? liveTimer(List<TimerEntity> timers) {
  for (final timer in selectTimers(timers)) {
    if (timer.isActive || timer.isPaused) return timer;
  }
  return null;
}

/// The now-playing media player, if any: only a player whose
/// state is 'playing' counts. Paused, idle, and off players are
/// not now playing.
MediaPlayerEntity? nowPlayingMedia(List<MediaPlayerEntity> players) {
  for (final player in players) {
    if (player.isPlaying) return player;
  }
  return null;
}

/// The next upcoming calendar event, if any: the earliest event
/// ending after [now] (see [upcomingEvents]).
CalendarEvent? nextUpcomingEvent(List<CalendarEvent> events, DateTime now) {
  final upcoming = upcomingEvents(events, now);
  return upcoming.isEmpty ? null : upcoming.first;
}

/// True when at least one Live Activities section has content.
bool hasLiveActivities({
  required TimerEntity? timer,
  required MediaPlayerEntity? player,
  required CalendarEvent? event,
}) {
  return timer != null || player != null || event != null;
}

class LiveActivitiesView extends StatefulWidget {
  const LiveActivitiesView({
    super.key,
    required this.timerController,
    required this.mediaController,
    required this.calendarController,
  });

  final TimerController timerController;
  final MediaController mediaController;
  final CalendarController calendarController;

  @override
  State<LiveActivitiesView> createState() => _LiveActivitiesViewState();
}

class _LiveActivitiesViewState extends State<LiveActivitiesView> {
  late Timer _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.timerController.addListener(_onChanged);
    widget.mediaController.addListener(_onChanged);
    widget.calendarController.addListener(_onChanged);
    // Tick so the timer countdown moves between HA polls.
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    widget.timerController.removeListener(_onChanged);
    widget.mediaController.removeListener(_onChanged);
    widget.calendarController.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final background = palette.ground;
    final headingColor = palette.secondary;
    final titleColor = palette.text;
    final subtitleColor = palette.secondary;
    final timer = liveTimer(widget.timerController.timers);
    final player = nowPlayingMedia(widget.mediaController.players);
    final event =
        nextUpcomingEvent(widget.calendarController.events, _now);
    if (!hasLiveActivities(timer: timer, player: player, event: event)) {
      return Container(
        color: background,
        child: Center(
          child: Text(
            'No live activities',
            style: TextStyle(color: subtitleColor, fontSize: 20),
          ),
        ),
      );
    }
    final nowMs = _now.millisecondsSinceEpoch;
    final timerRemaining = timer == null
        ? ''
        : formatClock(remainingAt(timer, nowMs));
    final timerRemainingText =
        timerRemaining.isEmpty ? (timer?.state ?? '') : timerRemaining;
    Widget section(String heading, List<Widget> children) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: TextStyle(
                color: headingColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
          ...children,
          ],
        ),
      );
    }

    return Container(
      color: background,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (timer != null)
            section('Timer', [
              Text(
                timer.name,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${timer.isPaused ? 'Paused · ' : ''}$timerRemainingText',
                style: TextStyle(color: subtitleColor, fontSize: 20),
              ),
            ]),
          if (player != null)
            section('Now Playing', [
              Text(
                player.displayTitle,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (player.displaySubtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  player.displaySubtitle,
                  style: TextStyle(color: subtitleColor, fontSize: 20),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                player.name,
                style: TextStyle(color: headingColor, fontSize: 16),
              ),
            ]),
          if (event != null)
            section('Next Event', [
              Text(
                event.summary,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatEventTimeRange(event),
                style: TextStyle(color: subtitleColor, fontSize: 20),
              ),
              Builder(
                builder: (context) {
                  final calendarName = widget.calendarController
                    .calendarName(event.calendarEntity);
                  if (calendarName == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      calendarName,
                      style:
                          TextStyle(color: headingColor, fontSize: 16),
                    ),
                  );
                },
              ),
            ]),
        ],
      ),
    );
  }
}
