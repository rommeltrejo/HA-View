import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/calendar_controller.dart';
import '../services/calendar_data.dart';
import '../services/clock_format.dart';
import 'calendar_shared.dart';

/// Calendar face, HomeView split: the month grid ONLY, as on
/// HomeView — not today + next event, and not a grid plus a
/// full app. Roadmap 2, Apple-style: the face matches its
/// HomeView photo — a white background, month title and time
/// in red and larger than the dates, weekday letters and
/// in-month dates in dark blue, passed dates and other-month
/// dates dimmed pale grey, and today as a huge red digit
/// BEHIND the grid (non-interactive, so every day stays
/// tappable) with a small dark-blue circle containing the
/// white today number in today's grid cell, as in the photo's
/// April 2026 1st. Tapping a day selects it and shows that
/// day's events in a light pill list below the grid, so a tap
/// always leads to that day's events — never a dead tap.
/// Tapping outside the list (the header) closes it. The
/// chevrons are the one thing the photo does not show: the
/// photo is static, but the face must still move between
/// months, so they stay, in dark grey.
///
/// The full date-grouped event list lives in the Calendar app
/// ([CalendarAppView]), not on the face. With no
/// [onShowUpcoming] the face still shows the selected-day
/// list itself, so it never depends on a tap destination.
class CalendarView extends StatefulWidget {
  const CalendarView({
    super.key,
    required this.calendarController,
    this.preview = false,
    this.onShowUpcoming,
  });

  final CalendarController calendarController;

  /// Preview mode: do not set a fetch range.
  final bool preview;

  /// Kept for existing callers: the face now shows the
  /// selected-day list itself, so this callback is no longer
  /// the only route to a day's events. It is not called by
  /// the grid; a day tap selects the day.
  final void Function()? onShowUpcoming;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  @override
  void initState() {
    super.initState();
    widget.calendarController.addListener(_onChanged);
    if (widget.preview) return;
    // Opening the grid sets the month fetch range, so the
    // grid's event markers stay current.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.calendarController.setMonth(
        widget.calendarController.selectedYear,
        widget.calendarController.selectedMonth,
      );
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
    final controller = widget.calendarController;
    final year = controller.selectedMonth == 1
        ? controller.selectedYear - 1
        : controller.selectedYear;
    final month = controller.selectedMonth == 1
        ? 12
        : controller.selectedMonth - 1;
    controller.setMonth(year, month);
  }

  void _nextMonth() {
    final controller = widget.calendarController;
    final year = controller.selectedMonth == 12
        ? controller.selectedYear + 1
        : controller.selectedYear;
    final month = controller.selectedMonth == 12
        ? 1
        : controller.selectedMonth + 1;
    controller.setMonth(year, month);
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
    final size = MediaQuery.sizeOf(context);
    final vmin = size.width < size.height ? size.width : size.height;
    // Apple-style header: month/year and time are both
    // clearly larger than the grid dates, in the photo's red.
    // At 1280 wide the title is ~70pt and the time ~63pt,
    // against ~44pt dates.
    final headingSize = (vmin * 0.055).clamp(32.0, 72.0);
    final dateSize = (vmin * 0.034).clamp(28.0, 44.0);
    final pad = (vmin * 0.03).clamp(16.0, 40.0);
    final cellWidth = (size.width - pad * 2) / 7;
    final cellHeight = cellWidth / 1.1;
    final gridStart = sundayFirstGridStart(year, month);
    // Roadmap 2, Apple-style: palette ground, red header,
    // dark-blue weekdays and in-month dates, pale-grey passed
    // and other-month dates, huge red today digit behind the
    // grid, dark-blue today circle with a white number.
    // Roadmap 6: the photo blue is unreadable on the dark
    // ground, so dates use a lighter steel-blue there; the
    // red header and the white-on-blue today circle read on
    // both grounds and stay as-is.
    final palette = AppPalette.ofContext(context);
    const photoRed = Color(0xFFEF6C60);
    final photoBlue = calendarDateBlue(palette);
    final dimmed = calendarDimmed(palette);
    // Today's position in the 42-cell grid, by calendar day
    // (UTC dates, so DST cannot shift it — see gridDate).
    // -1 when today is not in the displayed month's grid,
    // in which case there is no background digit or circle.
    final todayIndex = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(gridStart.year, gridStart.month, gridStart.day)).inDays;
    final todayInGrid = todayIndex >= 0 && todayIndex < 42;
    final todayCol = todayInGrid ? todayIndex % 7 : 0;
    // Full-page today digit, as in the Apple photo: it spans
    // the FULL grid height (first row to last row), not just
    // the rows below today. Apple's huge "1" spans almost
    // the full grid height in its column; "30" must do the
    // same, with its width scaled proportionally to that
    // height so the number stays readable, not stretched.
    // Width estimate: a digit is ~0.62x the font size wide.
    // The digit is centred on today's column, then clamped
    // so it stays fully inside the grid: for a two-digit
    // today near the right edge (e.g. Oct 30, column 5),
    // centring it exactly would clip the second digit off
    // the right edge, so it shifts left just enough to fit
    // while still covering today's column.
    final fullGridHeight = 6 * cellHeight;
    // Glyph height is ~0.72x the font size, so a 0.95x font
    // only spans the middle rows. 1.12x is the largest font
    // whose two-digit width still fits inside the grid
    // (see the clamp below); its glyph spans almost the
    // full grid height without clipping either digit.
    final bigTodaySize = fullGridHeight * 1.12;
    final bigTodayText = '${today.day}';
    final bigTodayWidth =
        bigTodaySize * 0.62 * bigTodayText.length;
    final gridWidth = 7 * cellWidth;
    final todayCenterX = (todayCol + 0.5) * cellWidth;
    final bigTodayLeft =
        (todayCenterX - bigTodayWidth / 2)
          .clamp(0.0, (gridWidth - bigTodayWidth).clamp(0.0, gridWidth))
          .toDouble();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: controller.clearSelectedDay,
      child: Container(
        color: palette.ground,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          iconSize: 26,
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
                            color: photoRed,
                            fontSize: headingSize,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          iconSize: 26,
                          icon: Icon(
                            Icons.chevron_right,
                            color: palette.secondary,
                          ),
                          tooltip: 'Next month',
                          onPressed: _nextMonth,
                        ),
                      ],
                    ),
                    Text(
                      formatTime12h(now),
                      style: TextStyle(
                        // Enlarged photo's time is red, like
                        // the month title, and larger than
                        // the grid dates.
                        color: photoRed,
                        fontSize: headingSize * 0.9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (!controller.entitiesLoaded)
                  Text(
                    'Loading calendar…',
                    style: TextStyle(color: palette.secondary),
                  )
                else if (controller.error != null)
                  Text(
                    controller.error!,
                    style: TextStyle(color: calendarErrorRed(palette)),
                  )
                else if (controller.entities.isEmpty)
                  Text(
                    'No calendars found.',
                    style: TextStyle(color: palette.secondary),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: CalendarWeekdayLabel(
                        'S',
                        fontSize: dateSize * 0.55,
                      ),
                    ),
                    Expanded(
                      child: CalendarWeekdayLabel(
                        'M',
                        fontSize: dateSize * 0.55,
                      ),
                    ),
                    Expanded(
                      child: CalendarWeekdayLabel(
                        'T',
                        fontSize: dateSize * 0.55,
                      ),
                    ),
                    Expanded(
                      child: CalendarWeekdayLabel(
                        'W',
                        fontSize: dateSize * 0.55,
                      ),
                    ),
                    Expanded(
                      child: CalendarWeekdayLabel(
                        'T',
                        fontSize: dateSize * 0.55,
                      ),
                    ),
                    Expanded(
                      child: CalendarWeekdayLabel(
                        'F',
                        fontSize: dateSize * 0.55,
                      ),
                    ),
                    Expanded(
                      child: CalendarWeekdayLabel(
                        'S',
                        fontSize: dateSize * 0.55,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: Stack(
                    children: [
                      // Apple-style big date BEHIND the grid:
                      // a FULL-PAGE number, non-interactive,
                      // spanning the full grid height from
                      // the first row to the last, centred
                      // on today's column (clamped to stay
                      // fully inside the grid, see above),
                      // without hiding or blocking any day's
                      // tap. The grid itself stays on top,
                      // fully tappable. The digit is at
                      // reduced opacity so grid dates over
                      // it stay readable: clearly red, but
                      // light enough that dark-blue grid
                      // numbers on top of it still read.
                      if (todayInGrid)
                        Positioned(
                          left: bigTodayLeft,
                          top: 0,
                          width: bigTodayWidth,
                          height: fullGridHeight,
                          child: IgnorePointer(
                            child: Center(
                              child: Text(
                                bigTodayText,
                                softWrap: false,
                                style: TextStyle(
                                  height: 1.0,
                                  color: photoRed.withValues(alpha: 0.38),
                                  fontSize: bigTodaySize,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              childAspectRatio: 1.1,
                            ),
                        itemCount: 42,
                        itemBuilder: (context, index) {
                          // DST-safe: calendar arithmetic, not
                          // a 24-hour Duration (see gridDate).
                          final date = gridDate(gridStart, index);
                          final isOtherMonth = date.month != month;
                          final isToday = date == today;
                          // Dimmed past dates, as in the
                          // photo: any date before today,
                          // in-month or other-month. UTC
                          // calendar dates, so DST cannot
                          // shift the comparison.
                          final isPast = DateTime.utc(
                            date.year,
                            date.month,
                            date.day,
                          ).isBefore(DateTime.utc(today.year, today.month, today.day));
                          final isSelected =
                              date == controller.selectedDay;
                          final dayEvents = eventsForDay(events, date);
                          return GestureDetector(
                            onTap: () =>
                                controller.setSelectedDay(date),
                            child: Container(
                              margin: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                border: isSelected && !isToday
                                    ? Border.all(
                                        color: palette.secondary,
                                      )
                                    : null,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  Center(
                                    // Today in the grid is
                                    // the photo's small
                                    // dark-blue circle with
                                    // a white number — the
                                    // huge red digit lives
                                    // behind the grid, above.
                                    child: isToday
                                        ? Container(
                                            width: dateSize * 1.4,
                                            height: dateSize * 1.4,
                                            decoration: BoxDecoration(
                                              color: photoBlue,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Center(
                                              child: Text(
                                                '${date.day}',
                                                softWrap: false,
                                                style: TextStyle(
                                                  height: 1.0,
                                                  color: Colors.white,
                                                  fontSize:
                                                      dateSize * 0.8,
                                                  fontWeight:
                                                      FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          )
                                        : Text(
                                            '${date.day}',
                                            softWrap: false,
                                            style: TextStyle(
                                              height: 1.0,
                                              color:
                                                  isOtherMonth || isPast
                                                  ? dimmed
                                                  : photoBlue,
                                              fontSize: dateSize,
                                            ),
                                          ),
                                  ),
                              if (dayEvents.isNotEmpty)
                                Center(
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    margin: const EdgeInsets.only(top: 2),
                                    decoration: BoxDecoration(
                                      color: palette.secondary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                      ),
                    ],
                  ),
                ),
                if (selectedDay != null) ...[
                  const Divider(height: 24, color: Colors.transparent),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          dayHeader(selectedDay, now),
                          style: TextStyle(
                            color: palette.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 180,
                          child: EventList(
                            events: selectedEvents,
                            loading: !controller.everLoaded,
                            error: controller.error,
                            calendarName: controller.calendarName,
                          ),
                        ),
                      ],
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
