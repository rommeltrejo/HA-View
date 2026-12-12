part of 'calendar_app.dart';

/// The calendar event form dialog, split out of the Calendar app file.
class _EventFormDialog extends StatefulWidget {
  const _EventFormDialog({
    required this.initial,
    required this.calendars,
    required this.title,
    this.fixedCalendar = false,
  });

  final CalendarEventDraft initial;
  final List<CalendarEntity> calendars;
  final String title;
  final bool fixedCalendar;

  @override
  State<_EventFormDialog> createState() => _EventFormDialogState();
}

class _EventFormDialogState extends State<_EventFormDialog> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _description;
  late bool _allDay;
  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late String _calendarId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial.summary);
    _location = TextEditingController(text: initial.location);
    _description = TextEditingController(text: initial.description);
    _allDay = initial.allDay;
    if (initial.allDay) {
      _startDate = DateTime(
        initial.start.year,
        initial.start.month,
        initial.start.day,
      );
      // HA all-day end is exclusive: last day = end - 1 day.
      final exclusive = DateTime(
        initial.end.year,
        initial.end.month,
        initial.end.day,
      );
      _endDate = exclusive.isAfter(_startDate)
          ? exclusive.subtract(const Duration(days: 1))
          : _startDate;
    } else {
      final startLocal = initial.start.toLocal();
      final endLocal = initial.end.toLocal();
      _startDate = DateTime(
        startLocal.year,
        startLocal.month,
        startLocal.day,
      );
      _endDate = DateTime(endLocal.year, endLocal.month, endLocal.day);
      _startTime = TimeOfDay(hour: startLocal.hour, minute: startLocal.minute);
      _endTime = TimeOfDay(hour: endLocal.hour, minute: endLocal.minute);
    }
    _startTime = TimeOfDay(
      hour: initial.start.toLocal().hour,
      minute: initial.start.toLocal().minute,
    );
    _endTime = TimeOfDay(
      hour: initial.end.toLocal().hour,
      minute: initial.end.toLocal().minute,
    );
    _calendarId = widget.calendars.isEmpty
        ? ''
        : widget.calendars.first.entityId;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  String _dateLabel(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Apple-style pickers, not Material date/time dialogs:
  /// a Cupertino picker sheet with a Done button, following
  /// the ambient theme (Roadmap 6: systemBackground adapts).
  Future<void> _pickDate(bool isStart) async {
    final date = isStart ? _startDate : _endDate;
    final time = isStart ? _startTime : _endTime;
    var current = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => Container(
        height: 300,
        color: CupertinoColors.systemBackground,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                CupertinoButton(
                  child: const Text('Done'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.date,
                initialDateTime: current,
                minimumDate: DateTime(2000),
                maximumDate: DateTime(2100),
                onDateTimeChanged: (value) {
                  current = value;
                  setState(() {
                    if (isStart) {
                      _startDate = DateTime(
                        value.year,
                        value.month,
                        value.day,
                      );
                      if (_endDate.isBefore(_startDate)) {
                        _endDate = _startDate;
                      }
                    } else {
                      _endDate = DateTime(
                        value.year,
                        value.month,
                        value.day,
                      );
                    }
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTime(bool isStart) async {
    final date = isStart ? _startDate : _endDate;
    final time = isStart ? _startTime : _endTime;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => Container(
        height: 300,
        color: CupertinoColors.systemBackground,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                CupertinoButton(
                  child: const Text('Done'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                initialDateTime: DateTime(
                  date.year,
                  date.month,
                  date.day,
                  time.hour,
                  time.minute,
                ),
                onDateTimeChanged: (value) {
                  setState(() {
                    if (isStart) {
                      _startTime = TimeOfDay(
                        hour: value.hour,
                        minute: value.minute,
                      );
                    } else {
                      _endTime = TimeOfDay(
                        hour: value.hour,
                        minute: value.minute,
                      );
                    }
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCalendar() async {
    final picked = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Calendar'),
        actions: widget.calendars
          .map(
              (c) => CupertinoActionSheetAction(
                child: Text(c.name),
                onPressed: () => Navigator.of(context).pop(c.entityId),
              ),
            )
          .toList(),
        cancelButton: CupertinoActionSheetAction(
          child: const Text('Cancel'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
    );
    if (picked != null) setState(() => _calendarId = picked);
  }

  void _save() {
    final summary = _title.text.trim();
    if (summary.isEmpty) return;
    late final DateTime start;
    late final DateTime end;
    if (_allDay) {
      start = DateTime.utc(_startDate.year, _startDate.month, _startDate.day);
      final last = _endDate.isBefore(_startDate) ? _startDate : _endDate;
      end = DateTime.utc(last.year, last.month, last.day)
        .add(const Duration(days: 1));
    } else {
      start = DateTime(
        _startDate.year,
        _startDate.month,
        _startDate.day,
        _startTime.hour,
        _startTime.minute,
      );
      var endLocal = DateTime(
        _endDate.year,
        _endDate.month,
        _endDate.day,
        _endTime.hour,
        _endTime.minute,
      );
      if (!endLocal.isAfter(start)) {
        endLocal = start.add(const Duration(hours: 1));
      }
      end = endLocal;
    }
    Navigator.of(context).pop((
      CalendarEventDraft(
        summary: summary,
        start: start,
        end: end,
        allDay: _allDay,
        location: _location.text.trim(),
        description: _description.text,
      ),
      _calendarId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    // Apple-style sheet, not a Material dialog: palette
    // surface, rounded, Cancel top-left and Save top-right
    // in iOS blue, fields as iOS rows with dividers. This
    // is the iOS Calendar add/edit screen shape, not
    // Android. Roadmap 6: the sheet follows the ambient
    // theme — no forced-light wrapper — and iOS blue gets
    // the lighter dark-mode value Apple uses, so it stays
    // readable on the dark surface.
    final palette = AppPalette.ofContext(context);
    final iosBlue = calendarIosBlue(palette);
    Widget row(String label, String value, void Function() onTap) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 16, color: palette.text),
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(fontSize: 16, color: iosBlue),
              ),
            ],
          ),
        ),
      );
    }

    final calendarName = widget.calendars
      .where((c) => c.entityId == _calendarId)
      .map((c) => c.name)
      .firstOrNull;
    return Dialog(
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 24,
      ),
      child: Container(
        width: 480,
        constraints: const BoxConstraints(maxHeight: 720),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: iosBlue),
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: _save,
                  child: Text(
                    'Save',
                    style: TextStyle(
                      color: iosBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CupertinoTextField(
                      controller: _title,
                      placeholder: 'Title',
                      autofocus: true,
                      style: TextStyle(
                        fontSize: 20,
                        color: palette.text,
                      ),
                      decoration: const BoxDecoration(),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    const Divider(height: 1),
                    Row(
                      children: [
                        Text(
                          'All day',
                          style: TextStyle(
                            fontSize: 16,
                            color: palette.text,
                          ),
                        ),
                        const Spacer(),
                        CupertinoSwitch(
                          value: _allDay,
                          onChanged: (value) =>
                              setState(() => _allDay = value),
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    row(
                      'Starts',
                      _dateLabel(_startDate),
                      () => _pickDate(true),
                    ),
                    if (!_allDay) ...[
                      const Divider(height: 1),
                      row(
                        'Starts time',
                        _startTime.format(context),
                        () => _pickTime(true),
                      ),
                    ],
                    const Divider(height: 1),
                    row(
                      'Ends',
                      _dateLabel(_endDate),
                      () => _pickDate(false),
                    ),
                    if (!_allDay) ...[
                      const Divider(height: 1),
                      row(
                        'Ends time',
                        _endTime.format(context),
                        () => _pickTime(false),
                      ),
                    ],
                    if (!widget.fixedCalendar &&
                        widget.calendars.length > 1) ...[
                      const Divider(height: 1),
                      row(
                        'Calendar',
                        calendarName ?? '',
                        _pickCalendar,
                      ),
                    ],
                    const Divider(height: 1),
                    CupertinoTextField(
                      controller: _location,
                      placeholder: 'Location',
                      style: TextStyle(color: palette.text),
                      decoration: const BoxDecoration(),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    const Divider(height: 1),
                    CupertinoTextField(
                      controller: _description,
                      placeholder: 'Description',
                      maxLines: 3,
                      style: TextStyle(color: palette.text),
                      decoration: const BoxDecoration(),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

}
