import 'package:flutter/material.dart';
import 'app_clock.dart';

import 'calendar_data.dart';

/// The range the HA calendar adapter should fetch for. Calendar and
/// Upcoming share one controller but need different ranges, so the
/// range follows whichever face was shown last; opening a face sets
/// its range, and the adapter refetches on range change.
class CalendarRequest {
  const CalendarRequest({
    required this.key,
    required this.start,
    required this.end,
  });

  final String key;
  final DateTime start;
  final DateTime end;
}

/// Holds calendar entities and events from the HA face WebView.
/// Notifies listeners (Calendar/Upcoming faces and availability
/// gating) on every snapshot. No events are synthesized: until a
/// fetch delivers, the faces show a loading state.
class CalendarController extends ChangeNotifier {
  CalendarController({this._clock = const SystemClock()})
    : _selectedYear = _clock.now().year,
      _selectedMonth = _clock.now().month;

  final AppClock _clock;
  /// Called when the user adds, edits, or deletes an event.
  /// The HA face wires this to the WebView control channel,
  /// like TodoController.onControl.
  void Function(CalendarControl control)? onControl;

  /// Called after an add/edit/delete, so the HA face can
  /// re-fetch events immediately instead of waiting for the
  /// next poll. The local state is already updated optimistically,
  /// so a delayed or key-guarded refetch does not hide the change.
  void Function()? onRefreshRequest;

  List<CalendarEntity> _entities = [];
  List<CalendarEvent> _events = [];
  CalendarRequest? _request;
  bool _everLoaded = false;
  bool _entitiesLoaded = false;
  String? _error;

  /// True once the adapter has delivered an entity list at least
  /// once (even an empty one), so the faces can tell "no calendars
  /// found" apart from "still loading".
  bool get entitiesLoaded => _entitiesLoaded;

  List<CalendarEntity> get entities => List.unmodifiable(_entities);

  Set<String> _selectedCalendarIds = {};

  Set<String> get selectedCalendarIds => Set.unmodifiable(_selectedCalendarIds);

  /// Effective calendars for Calendar/Upcoming: the explicit
  /// selection when non-empty, otherwise all readable calendars
  /// up to 8 (old desktop rule).
  List<CalendarEntity> get effectiveEntities {
    if (_selectedCalendarIds.isEmpty) {
      return _entities.take(8).toList();
    }
    final selected = _entities
      .where((e) => _selectedCalendarIds.contains(e.entityId))
      .toList();
    // A saved selection that matches nothing — e.g. a calendar
    // renamed in HA since it was picked — used to silently empty
    // every event, even though calendars were found. Fall back to
    // all calendars in that case; Face Settings shows the stale
    // ids unchecked, so the user can re-pick.
    if (selected.isEmpty && _entities.isNotEmpty) {
      return _entities.take(8).toList();
    }
    return selected;
  }

  void setSelectedCalendarIds(Set<String> ids) {
    _selectedCalendarIds = Set.of(ids);
    if (_request != null) {
      if (_request!.key.startsWith('calendar|')) {
        _updateRequest();
      } else {
        setUpcomingRange();
      }
    }
    // Re-filter already-loaded events to the new selection.
    _events = _events
      .where(
          (e) => effectiveEntities.any((c) => c.entityId == e.calendarEntity),
        )
      .toList();
    notifyListeners();
  }

  List<CalendarEvent> get events => List.unmodifiable(_events);
  CalendarRequest? get request => _request;
  bool get everLoaded => _everLoaded;
  String? get error => _error;

  String? calendarName(String entityId) {
    for (final entity in _entities) {
      if (entity.entityId == entityId) return entity.name;
    }
    return null;
  }

  int _selectedYear;
  int _selectedMonth;
  // No day selected by default: the day list stays hidden until
  // the user taps a day. Tapping outside the list clears it.
  DateTime? _selectedDay;

  int get selectedYear => _selectedYear;
  int get selectedMonth => _selectedMonth;
  DateTime? get selectedDay => _selectedDay;

  List<CalendarEvent> eventsForSelectedDay() {
    final day = _selectedDay;
    if (day == null) return [];
    return eventsForDay(_events, day);
  }

  List<CalendarEvent> upcoming(DateTime now) => upcomingEvents(_events, now);

  /// Called by the Calendar face on show, and by month navigation.
  /// Changing the month closes the day list.
  void setMonth(int year, int month) {
    _selectedYear = year;
    _selectedMonth = month;
    // Navigating months closes the day list: the selected day
    // is no longer in the visible grid.
    _selectedDay = null;
    _updateRequest();
    notifyListeners();
  }

  void setSelectedDay(DateTime day) {
    _selectedDay = DateTime(day.year, day.month, day.day);
    if (_selectedDay!.year != _selectedYear ||
        _selectedDay!.month != _selectedMonth) {
      _selectedYear = _selectedDay!.year;
      _selectedMonth = _selectedDay!.month;
      _updateRequest();
    }
    notifyListeners();
  }

  /// Tap outside the day list: close it, back to the grid alone.
  void clearSelectedDay() {
    if (_selectedDay == null) return;
    _selectedDay = null;
    notifyListeners();
  }

  /// Called by the Upcoming face on show.
  void setUpcomingRange() {
    final now = _clock.now();
    final range = upcomingRange(now);
    final dayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _request = CalendarRequest(
      key: 'upcoming|$dayKey|${_entities.map((e) => e.entityId).join(',')}',
      start: range.start,
      end: range.end,
    );
    notifyListeners();
  }

  void _updateRequest() {
    final range = monthRange(_selectedYear, _selectedMonth);
    _request = CalendarRequest(
      key:
          'calendar|$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}|${effectiveEntities.map((e) => e.entityId).join(',')}',
      start: range.start,
      end: range.end,
    );
  }

  void setEntities(List<CalendarEntity> next) {
    _entities = List.of(next);
    _entitiesLoaded = true;
    // Entity list changes rebuild the request key (fetch is scoped
    // to the entity list), without changing the month/day selection.
    if (_request != null) {
      if (_request!.key.startsWith('calendar|')) {
        _updateRequest();
      } else {
        setUpcomingRange();
      }
    }
    notifyListeners();
  }

  /// True when [event] has a real HA uid that update/delete
  /// can address. Events fetched from HA carry uid as id; sample
  /// data and uid-less fetches get a synthetic id built from
  /// entity + start + summary, which HA cannot address. Such
  /// events can still be edited/deleted locally in the app,
  /// but the HA service call will not match a real HA event —
  /// the UI says so instead of silently pretending it worked.
  bool hasRealUid(CalendarEvent event) {
    return !event.id.startsWith('${event.calendarEntity}:');
  }

  /// Add an event, optimistically, then send create_event to HA.
  /// Returns false when no calendar is available. The local id
  /// is temporary: the next real HA fetch replaces it with HA's
  /// uid. [calendarEntity] defaults to the first effective
  /// calendar.
  bool addEvent(CalendarEventDraft draft, {String? calendarEntity}) {
    final entityId = calendarEntity ??
        (effectiveEntities.isEmpty
            ? null
            : effectiveEntities.first.entityId);
    if (entityId == null || draft.summary.trim().isEmpty) return false;
    final local = CalendarEvent(
      id: 'local:${_clock.now().millisecondsSinceEpoch}',
      calendarEntity: entityId,
      summary: draft.summary.trim(),
      start: draft.start,
      end: draft.end.isBefore(draft.start) ? draft.start : draft.end,
      allDay: draft.allDay,
      location: draft.location.trim(),
      description: draft.description,
    );
    _events = sortEvents([..._events, local]);
    notifyListeners();
    onControl?.call(
      CalendarControl(
        service: 'create_event',
        entityId: entityId,
        event: local,
      ),
    );
    onRefreshRequest?.call();
    return true;
  }

  /// Edit an event, optimistically, then send update_event to HA
  /// when it has a real uid. Local-only when it does not.
  bool updateEvent(CalendarEvent original, CalendarEventDraft draft) {
    if (draft.summary.trim().isEmpty) return false;
    final updated = CalendarEvent(
      id: original.id,
      calendarEntity: original.calendarEntity,
      summary: draft.summary.trim(),
      start: draft.start,
      end: draft.end.isBefore(draft.start) ? draft.start : draft.end,
      allDay: draft.allDay,
      location: draft.location.trim(),
      description: draft.description,
    );
    _events = sortEvents(
      _events.map((e) => e.id == original.id ? updated : e).toList(),
    );
    notifyListeners();
    if (hasRealUid(original)) {
      onControl?.call(
        CalendarControl(
          service: 'update_event',
          entityId: original.calendarEntity,
          uid: original.id,
          event: updated,
        ),
      );
      onRefreshRequest?.call();
    }
    return true;
  }

  /// Delete an event, optimistically, then send delete_event
  /// to HA when it has a real uid.
  void deleteEvent(CalendarEvent event) {
    _events = _events.where((e) => e.id != event.id).toList();
    notifyListeners();
    if (hasRealUid(event)) {
      onControl?.call(
        CalendarControl(
          service: 'delete_event',
          entityId: event.calendarEntity,
          uid: event.id,
        ),
      );
      onRefreshRequest?.call();
    }
  }

  /// Jump back to the current month, with today selected.
  void goToToday() {
    final now = _clock.now();
    setMonth(now.year, now.month);
    setSelectedDay(DateTime(now.year, now.month, now.day));
  }

  void setEvents(List<CalendarEvent> next, {String? error}) {
    final effective = effectiveEntities.map((e) => e.entityId).toSet();
    _events = sortEvents(
      next.where((e) => effective.contains(e.calendarEntity)).toList(),
    );
    _everLoaded = true;
    _error = error;
    notifyListeners();
  }

  void setError(String? error) {
    _error = error;
    notifyListeners();
  }
}
