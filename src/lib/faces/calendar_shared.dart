import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/calendar_data.dart';

/// Calendar's dark-blue date colour (Roadmap 6): the photo's
/// 0xFF1E3A5F in light mode; a lighter steel-blue in dark mode,
/// where the photo blue is unreadable on the dark ground.
Color calendarDateBlue(AppPalette palette) =>
    palette.brightness == Brightness.dark
        ? const Color(0xFF8FB8D8)
        : const Color(0xFF1E3A5F);

/// Error red (Roadmap 6): the 0xFFC62828 the face uses in light
/// mode; a lighter red in dark mode, where it is unreadable.
Color calendarErrorRed(AppPalette palette) =>
    palette.brightness == Brightness.dark
        ? const Color(0xFFEF9A9A)
        : const Color(0xFFC62828);

/// iOS blue (Roadmap 6): Apple's 0xFF007AFF in light mode; the
/// lighter 0xFF0A84FF in dark mode, where the light blue is
/// unreadable on the dark surface.
Color calendarIosBlue(AppPalette palette) =>
    palette.brightness == Brightness.dark
        ? const Color(0xFF0A84FF)
        : const Color(0xFF007AFF);

/// Dimmed dates (Roadmap 6): black at 35% in light mode — the
/// exact value the photo look uses — the palette text at 35%
/// in dark mode, where black is invisible on the dark ground.
Color calendarDimmed(AppPalette palette) =>
    palette.brightness == Brightness.dark
        ? palette.text.withValues(alpha: 0.35)
        : Colors.black.withValues(alpha: 0.35);


class CalendarWeekdayLabel extends StatelessWidget {
  const CalendarWeekdayLabel(this.label, {super.key, required this.fontSize});

  final String label;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        label,
        style: TextStyle(
          // Enlarged photo: weekday letters are dark blue,
          // not red — red is the header only. Roadmap 6: the
          // lighter steel-blue in dark mode, as the dates.
          color: calendarDateBlue(AppPalette.ofContext(context)),
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class EventList extends StatelessWidget {
  const EventList({
    super.key,
    required this.events,
    required this.loading,
    required this.error,
    required this.calendarName,
  });

  final List<CalendarEvent> events;
  final bool loading;
  final String? error;
  final String? Function(String) calendarName;

  @override
  Widget build(BuildContext context) {
    // Roadmap 2: the face is light now, so these read dark;
    // Roadmap 6: the palette secondary reads on both grounds.
    final secondary = AppPalette.ofContext(context).secondary;
    if (loading) {
      return Center(child: Text('Loading calendar…', style: TextStyle(color: secondary)));
    }
    if (error != null && events.isEmpty) {
      return Center(child: Text("Couldn't load events", style: TextStyle(color: secondary)));
    }
    if (events.isEmpty) {
      return Center(child: Text('No events', style: TextStyle(color: secondary)));
    }
    return ListView.builder(
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        return EventRow(
          event: event,
          calendarName: calendarName(event.calendarEntity),
        );
      },
    );
  }
}

class EventRow extends StatelessWidget {
  const EventRow({
    super.key,
    required this.event,
    required this.calendarName,
    this.compact = false,
    this.showCalendarName = true,
    this.onEdit,
    this.onDelete,
  });

  final CalendarEvent event;
  final String? calendarName;

  /// Calendar app only: the slim HomeView row — 1 line for
  /// all-day, 2 lines for timed. Other views keep the old
  /// 3-line row unchanged.
  final bool compact;

  /// Calendar app only: opt-in calendar-name line, off by
  /// default. Other views always show the name, as before.
  final bool showCalendarName;

  /// Calendar app only: inline edit / delete, in the row
  /// itself — no detail modal. Null on face / Upcoming rows,
  /// which stay read-only.
  final void Function()? onEdit;
  final void Function()? onDelete;

  @override
  Widget build(BuildContext context) {
    // Roadmap 2 (HomeView Calendar app photo): a pale tinted
    // pill with dark text — cream for an all-day event (the
    // photo's birthday pills), light blue for a timed event
    // (the photo's celebration pill), with a coloured accent
    // bar at the left and the time range below the title.
    // Roadmap 6: a pale pill would be a mixed state in dark
    // mode, so dark pills are dark tints of the same hues
    // with light text on them; the accent bar and the white
    // icon on the orange all-day circle stay as-is.
    final palette = AppPalette.ofContext(context);
    final dark = palette.brightness == Brightness.dark;
    final allDay = event.allDay;
    final pill = dark
        ? (allDay
            ? const Color(0xFF40331A)
            : const Color(0xFF1A2C44))
        : (allDay
            ? const Color(0xFFFFF3D6)
            : const Color(0xFFDCEEFF));
    final accent = allDay
        ? const Color(0xFFF5A623)
        : const Color(0xFF2E7DE1);
    // Edit blue: iOS blue in light mode, Apple's lighter
    // dark-mode blue on the dark pill, so it stays readable.
    final editBlue = calendarIosBlue(palette);
    // Compact (Calendar app) extra line, only when it has
    // something to show: location, plus the calendar name
    // only when the opt-in setting is on.
    final extraParts = [
      if (event.location.isNotEmpty) event.location,
      if (showCalendarName && calendarName != null) calendarName!,
    ];
    final titleStyle = TextStyle(
      color: dark ? palette.text : const Color(0xFF1C1C1E),
      fontSize: 16,
      fontWeight: FontWeight.w600,
    );
    final subStyle = TextStyle(
      color: palette.secondary,
      fontSize: 14,
    );
    final row = Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: pill,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      // IntrinsicHeight: the accent bar stretches to the
      // content's height. A bare stretch Row inside a
      // ListView item lays out against an unbounded height
      // and throws; IntrinsicHeight gives it a real height.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Compact all-day rows have no bar — the photo
            // shows an orange calendar icon instead.
            if (!(compact && allDay)) Container(width: 6, color: accent),
            Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (compact)
                    Row(
                      children: [
                        if (allDay) ...[
                          Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: Color(0xFFF5A623),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.calendar_today,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(event.summary, style: titleStyle),
                        ),
                        if (allDay) ...[
                          const SizedBox(width: 10),
                          Text(
                            'all-day',
                            style: subStyle,
                          ),
                        ],
                      ],
                    )
                  else
                    Text(event.summary, style: titleStyle),
                  if (compact && !allDay) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 16,
                          color: palette.secondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            formatEventDateTimeRange(event),
                            style: subStyle,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (!compact) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          allDay
                              ? Icons.calendar_today
                              : Icons.access_time,
                          size: 16,
                          color: palette.secondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            formatEventTimeRange(event),
                            style: subStyle,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (compact && extraParts.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        extraParts.join(' · '),
                        style: subStyle,
                      ),
                    ),
                  if (!compact &&
                      (event.location.isNotEmpty || calendarName != null))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        [
                          if (event.location.isNotEmpty) event.location,
                          if (calendarName != null) calendarName,
                        ].join(' · '),
                        style: subStyle,
                      ),
                    ),
                ],
              ),
            ),
          ),
            // App rows only: edit and delete live in the row
            // itself, not behind a detail modal.
            if (onEdit != null || onDelete != null)
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onEdit != null)
                      IconButton(
                        icon: const Icon(CupertinoIcons.pencil, size: 20),
                        color: editBlue,
                        tooltip: 'Edit event',
                        onPressed: onEdit,
                      ),
                    if (onDelete != null)
                      IconButton(
                        icon: const Icon(CupertinoIcons.trash, size: 20),
                        color: const Color(0xFFFF3B30),
                        tooltip: 'Delete event',
                        onPressed: onDelete,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    return row;
  }
}
