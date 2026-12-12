import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/calendar_controller.dart';
import '../services/calendar_data.dart';
import '../widgets/app_back_gestures.dart';
import 'calendar_shared.dart';

part 'calendar_event_form.dart';

/// Calendar app, HomeView split: a date-grouped event list
/// ONLY, as on HomeView — not a month grid, and not Month /
/// Agenda tabs. The month grid lives on the Calendar face;
/// the app lists upcoming events grouped by day, in order,
/// across all calendars, like the HomeView photo (April 1,
/// April 17, April 28, each with its events). Month navigation
/// stays on the face. Roadmap 2: the app matches its photo —
/// a white background, black day headings, and pale tinted
/// event pills (cream for all-day, light blue for timed), not
/// the Glass-on-black list.
/// Calendar app, 2026-10-31: NOT another upcoming list.
/// One screen, grid first, then that day:
/// - a month grid (past and future months, via prev/next —
//   changing the month fetches that month from HA, so the
///   grid is never limited to the upcoming 30 days),
/// - below it, only the selected day's events, full-height
///   and scrollable (not the face's capped 180 px strip),
/// - a Today button to jump back to the current month/day,
/// - tap an event for its detail, with Edit and Delete,
/// - + Add for the selected day.
/// The forward list lives in UpcomingView now, not here.
/// Add/edit/delete go to HA via CalendarController.onControl
/// (calendar.create_event / update_event / delete_event);
/// the list updates optimistically, and the next HA fetch
/// reconciles it. Events without a real HA uid (sample data,
/// uid-less fetches) can only be changed locally — the detail
/// view says so, instead of pretending HA was updated.
class CalendarAppView extends StatefulWidget {
  const CalendarAppView({
    super.key,
    required this.calendarController,
    this.showCalendarName = false,
    this.onBack,
  });

  final CalendarController calendarController;

  /// Back to the Apps Drawer. Null hides the header back button.
  final VoidCallback? onBack;

  /// Opt-in, off by default: event rows show their calendar
  /// name. Roadmap 2, 2026-10-31.
  final bool showCalendarName;

  @override
  State<CalendarAppView> createState() => _CalendarAppViewState();
}

class _CalendarAppViewState extends State<CalendarAppView> {
  @override
  void initState() {
    super.initState();
    widget.calendarController.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // App opens on today, with today's events visible,
      // and on the current month's fetch range — not the
      // upcoming-only range, so past months stay browsable.
      widget.calendarController.goToToday();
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

  void _prevMonth() {
    final c = widget.calendarController;
    final year = c.selectedMonth == 1 ? c.selectedYear - 1 : c.selectedYear;
    final month = c.selectedMonth == 1 ? 12 : c.selectedMonth - 1;
    c.setMonth(year, month);
  }

  void _nextMonth() {
    final c = widget.calendarController;
    final year = c.selectedMonth == 12 ? c.selectedYear + 1 : c.selectedYear;
    final month = c.selectedMonth == 12 ? 1 : c.selectedMonth + 1;
    c.setMonth(year, month);
  }

  Future<void> _openAdd() async {
    final controller = widget.calendarController;
    final day = controller.selectedDay ?? DateTime.now();
    final calendars = controller.effectiveEntities;
    if (calendars.isEmpty) return;
    final start = DateTime(day.year, day.month, day.day, 9);
    final result = await showDialog<(CalendarEventDraft, String)>(
      context: context,
      builder: (context) => _EventFormDialog(
        initial: CalendarEventDraft(
          summary: '',
          start: start,
          end: start.add(const Duration(hours: 1)),
          allDay: false,
          location: '',
          description: '',
        ),
        calendars: calendars,
        title: 'Add event',
      ),
    );
    if (result == null || !mounted) return;
    controller.addEvent(result.$1, calendarEntity: result.$2);
  }

  /// Edit, straight from the row — no detail modal in
  /// between. The form is the Apple-style sheet below.
  Future<void> _openEdit(CalendarEvent event) async {
    final controller = widget.calendarController;
    final result = await showDialog<(CalendarEventDraft, String)>(
      context: context,
      builder: (context) => _EventFormDialog(
        initial: draftFromEvent(event),
        calendars: controller.effectiveEntities,
        title: 'Edit event',
        fixedCalendar: true,
      ),
    );
    if (result != null && mounted) controller.updateEvent(event, result.$1);
  }

  /// Delete, straight from the row, with an Apple-style
  /// bottom action sheet — the iOS destructive-action
  /// pattern, not a centred alert. Roadmap 6: it follows
  /// the ambient theme, so it renders dark in dark mode.
  /// Events without a real HA id are local-only: the sheet
  /// says so, instead of pretending HA changed.
  Future<void> _confirmDelete(CalendarEvent event) async {
    final controller = widget.calendarController;
    final hasRealUid = controller.hasRealUid(event);
    final confirm = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: CupertinoActionSheet(
            title: const Text('Delete event?'),
            message: Text(
              hasRealUid
                  ? 'Delete "${event.summary}"?'
                  : 'Delete "${event.summary}"? This event has no '
                      'Home Assistant id, so it only disappears here.',
            ),
            actions: [
              CupertinoActionSheetAction(
                isDestructiveAction: true,
                child: const Text('Delete Event'),
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
            cancelButton: CupertinoActionSheetAction(
              child: const Text('Cancel'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ),
        ),
      ),
    );
    if (confirm == true) controller.deleteEvent(event);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.calendarController;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final year = controller.selectedYear;
    final month = controller.selectedMonth;
    final events = controller.events;
    final selectedDay = controller.selectedDay;
    final selectedEvents = controller.eventsForSelectedDay();
    final gridStart = sundayFirstGridStart(year, month);
    final palette = AppPalette.ofContext(context);
    final photoBlue = calendarDateBlue(palette);
    final dimmed = calendarDimmed(palette);
    // Selected cell: the pale blue tint in light mode; in dark
    // mode a pale panel would be a mixed state, so the tint is
    // the palette primary at low alpha over the dark ground.
    final selectedTint = palette.brightness == Brightness.dark
        ? palette.primary.withValues(alpha: 0.18)
        : const Color(0xFFDCEEFF);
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
                    'Calendar',
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: controller.goToToday,
                    child: const Text('Today'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed:
                        controller.effectiveEntities.isEmpty ? null : _openAdd,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.chevron_left,
                      color: palette.secondary,
                    ),
                    tooltip: 'Previous month',
                    onPressed: _prevMonth,
                  ),
                  Text(
                    monthTitle(year, month),
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.chevron_right,
                      color: palette.secondary,
                    ),
                    tooltip: 'Next month',
                    onPressed: _nextMonth,
                  ),
                ],
              ),
              Row(
                children: const [
                  Expanded(child: CalendarWeekdayLabel('S', fontSize: 14)),
                  Expanded(child: CalendarWeekdayLabel('M', fontSize: 14)),
                  Expanded(child: CalendarWeekdayLabel('T', fontSize: 14)),
                  Expanded(child: CalendarWeekdayLabel('W', fontSize: 14)),
                  Expanded(child: CalendarWeekdayLabel('T', fontSize: 14)),
                  Expanded(child: CalendarWeekdayLabel('F', fontSize: 14)),
                  Expanded(child: CalendarWeekdayLabel('S', fontSize: 14)),
                ],
              ),
              if (!controller.entitiesLoaded)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Text(
                      'Loading calendar…',
                      style: TextStyle(color: palette.secondary),
                    ),
                  ),
                )
              else if (controller.entities.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Text(
                      'No calendars found.',
                      style: TextStyle(color: palette.secondary),
                    ),
                  ),
                )
              else
                // App grid is short and wide (aspect 2.2), so
                // all six rows fit above the day list at any
                // normal height, with no scrolling grid hiding
                // the last week. App mode has NO big red today
                // digit (that is the face's HomeView look) —
                // today is only the small dark-blue circle.
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        childAspectRatio: 2.2,
                      ),
                  itemCount: 42,
                  itemBuilder: (context, index) {
                    final date = gridDate(gridStart, index);
                    final isOtherMonth = date.month != month;
                    final isToday = date == today;
                    final isSelected = date == selectedDay;
                    final isPast = DateTime.utc(
                      date.year,
                      date.month,
                      date.day,
                    ).isBefore(
                      DateTime.utc(today.year, today.month, today.day),
                    );
                    final dayEvents = eventsForDay(events, date);
                    return GestureDetector(
                      onTap: () => controller.setSelectedDay(date),
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? selectedTint
                              : null,
                          border: isSelected
                              ? Border.all(color: photoBlue)
                              : null,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Center(
                              child: isToday
                                  ? Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: photoBlue,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${date.day}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    )
                                  : Text(
                                      '${date.day}',
                                      style: TextStyle(
                                        color: isOtherMonth || isPast
                                            ? dimmed
                                            : photoBlue,
                                        fontSize: 16,
                                      ),
                                    ),
                            ),
                            if (dayEvents.isNotEmpty)
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(top: 2),
                                decoration: BoxDecoration(
                                  color: palette.secondary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 12),
              if (selectedDay != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        fullDayHeader(selectedDay),
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed:
                          controller.effectiveEntities.isEmpty
                              ? null
                              : _openAdd,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: selectedEvents.isEmpty
                      ? Center(
                          child: Text(
                            'No events this day',
                            style: TextStyle(color: palette.secondary),
                          ),
                        )
                      : Center(
                          child: FractionallySizedBox(
                            widthFactor: 0.8,
                            child: ListView.builder(
                              itemCount: selectedEvents.length,
                              itemBuilder: (context, index) {
                                final event = selectedEvents[index];
                                return EventRow(
                                  event: event,
                                  calendarName: controller.calendarName(
                                    event.calendarEntity,
                                  ),
                                  compact: true,
                                  showCalendarName:
                                      widget.showCalendarName,
                                  onEdit: () => _openEdit(event),
                                  onDelete: () => _confirmDelete(event),
                                );
                              },
                            ),
                          ),
                        ),
                ),
              ] else
                Expanded(
                  child: Center(
                    child: Text(
                      'Tap a day to see its events',
                      style: TextStyle(color: palette.secondary),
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

/// Add/edit form: title, all-day toggle, start/end dates
/// (and times when timed), location, description, and —
/// on add only — which calendar to put it in. All-day
/// dates are inclusive in the form; the draft converts
/// the end to HA's exclusive end date on save.
