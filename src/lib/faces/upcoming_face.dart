import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/calendar_controller.dart';
import '../services/calendar_data.dart';
import 'calendar_shared.dart';

class UpcomingView extends StatefulWidget {
  const UpcomingView({
    super.key,
    required this.calendarController,
    this.preview = false,
  });

  final CalendarController calendarController;

  /// Preview (chooser) mode: see CalendarView.preview.
  final bool preview;

  @override
  State<UpcomingView> createState() => _UpcomingViewState();
}

class _UpcomingViewState extends State<UpcomingView> {
  @override
  void initState() {
    super.initState();
    widget.calendarController.addListener(_onChanged);
    if (widget.preview) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.calendarController.setUpcomingRange();
    });
  }

  @override
  void dispose() {
    widget.calendarController.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.calendarController;
    final now = DateTime.now();
    final upcoming = controller.upcoming(now);
    // Group by day, preserving chronological order.
    final groups = <String, List<CalendarEvent>>{};
    final groupDays = <DateTime>[];
    for (final event in upcoming) {
      final day = event.allDay
          ? DateTime.utc(event.start.year, event.start.month, event.start.day)
          : DateTime(
              event.start.toLocal().year,
              event.start.toLocal().month,
              event.start.toLocal().day,
            );
      final key = day.toIso8601String();
      if (!groups.containsKey(key)) {
        groups[key] = [];
        groupDays.add(day);
      }
      groups[key]!.add(event);
    }
    // Upcoming, 2026-10-31: the old black tall list is
    // dropped. Upcoming is now the slim list that used to be
    // the Calendar app: palette ground, palette-text full-date
    // headings, pale tinted slim pills, 80% width centred.
    // It is forward-only (setUpcomingRange), no grid, no
    // month navigation — that is what the Calendar app does.
    final palette = AppPalette.ofContext(context);
    return Container(
      color: palette.ground,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Upcoming',
                style: TextStyle(
                  color: palette.text,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: !controller.entitiesLoaded
                    ? Center(
                        child: Text(
                          'Loading calendar…',
                          style: TextStyle(color: palette.secondary),
                        ),
                      )
                    : controller.error != null
                    ? Center(
                        child: Text(
                          controller.error!,
                          style: TextStyle(color: calendarErrorRed(palette)),
                        ),
                      )
                    : controller.entities.isEmpty
                    ? Center(
                        child: Text(
                          'No calendars found.',
                          style: TextStyle(color: palette.secondary),
                        ),
                      )
                    : upcoming.isEmpty
                    ? Center(
                        child: Text(
                          'No upcoming events',
                          style: TextStyle(color: palette.secondary),
                        ),
                      )
                    : Center(
                        child: FractionallySizedBox(
                          widthFactor: 0.8,
                          child: ListView.builder(
                            itemCount: groupDays.length,
                            itemBuilder: (context, groupIndex) {
                              final day = groupDays[groupIndex];
                              final dayEvents =
                                  groups[day.toIso8601String()]!;
                              return Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: Text(
                                      fullDayHeader(day),
                                      style: TextStyle(
                                        color: palette.text,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  for (final event in dayEvents)
                                    EventRow(
                                      event: event,
                                      calendarName:
                                          controller.calendarName(
                                        event.calendarEntity,
                                      ),
                                      compact: true,
                                      showCalendarName: false,
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
