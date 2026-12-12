import 'dart:async';

import 'package:flutter/material.dart';

import '../faces/live_activities_face.dart';
import '../services/app_theme.dart';
import '../services/calendar_controller.dart';
import '../services/media_controller.dart';
import '../services/timer_controller.dart';
import '../services/timer_data.dart';

/// Live Activities as chips, NOT a face.
///
/// The same three live activities the old Live Activities face
/// showed (active/paused HA timer, now-playing media, next
/// calendar event — same selectors, same controllers, no new
/// data), rendered as small chips on the current Home face.
/// No list face, no notifications section (HA exposes none
/// as state — nothing invented).
///
/// Tapping a chip opens its app: Timer -> the Timer app,
/// Media -> the Media app, Calendar -> the Calendar app.
/// When nothing is live, this renders nothing (an empty box),
/// so the face is untouched. Chips show only on the near
/// (full-detail) face — the far view and the AOD are simple
/// by design and carry no chips.
class LiveActivityChips extends StatefulWidget {
  const LiveActivityChips({
    super.key,
    required this.timerController,
    required this.mediaController,
    required this.calendarController,
    required this.onOpenApp,
  });

  final TimerController timerController;
  final MediaController mediaController;
  final CalendarController calendarController;

  /// Called with the app id to open ('timer', 'media', or
  /// 'calendar') when its chip is tapped.
  final void Function(String appId) onOpenApp;

  @override
  State<LiveActivityChips> createState() => _LiveActivityChipsState();
}

class _LiveActivityChipsState extends State<LiveActivityChips> {
  late Timer _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.timerController.addListener(_onChanged);
    widget.mediaController.addListener(_onChanged);
    widget.calendarController.addListener(_onChanged);
    // Tick so a timer chip's countdown moves between polls.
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
    final timer = liveTimer(widget.timerController.timers);
    final player = nowPlayingMedia(widget.mediaController.players);
    final event =
        nextUpcomingEvent(widget.calendarController.events, _now);
    if (!hasLiveActivities(timer: timer, player: player, event: event)) {
      return const SizedBox.shrink();
    }
    final chips = <Widget>[];
    if (timer != null) {
      final remaining = formatClock(
        remainingAt(timer, _now.millisecondsSinceEpoch),
      );
      chips.add(
        _chip(
          icon: Icons.timer,
          label: remaining.isEmpty
              ? timer.name
              : '${timer.name} · $remaining',
          onTap: () => widget.onOpenApp('timer'),
        ),
      );
    }
    if (player != null) {
      chips.add(
        _chip(
          icon: Icons.music_note,
          label: player.displayTitle,
          onTap: () => widget.onOpenApp('media'),
        ),
      );
    }
    if (event != null) {
      chips.add(
        _chip(
          icon: Icons.calendar_month,
          label: event.summary,
          onTap: () => widget.onOpenApp('calendar'),
        ),
      );
    }
    // Transparent Material, like the app shell's face wrapper:
    // ActionChip requires a Material ancestor, and faces are
    // plain Containers, so the chips bring their own rather
    // than assuming the caller wrapped them.
    // Roadmap 6 (sweep): the strip behind the chips follows
    // the palette ground in both modes (dark 0xFF121212,
    // light 0xFFFAFAFA), replacing the hardcoded black /
    // 0xFFF2F2F7. It blends with the face ground exactly as
    // before; the chips themselves follow the theme.
    return Material(
      color: Colors.transparent,
      child: Container(
        color: AppPalette.ofContext(context).ground,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: chips,
        ),
      ),
    );
  }

  Widget _chip({
    required IconData icon,
    required String label,
    required void Function() onTap,
  }) {
    return ActionChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      onPressed: onTap,
    );
  }
}
