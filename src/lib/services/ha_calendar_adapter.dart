import 'dart:async';
import 'dart:convert';

import 'app_log.dart';
import 'calendar_controller.dart';
import 'calendar_data.dart';
import 'ha_bridge.dart';
import 'ha_states_store.dart';

/// Calendar entities and events through the bridge. Entities
/// come from the shared states store, merged with the HA
/// calendars API list (a calendar readable via the API can
/// exist even when the states read misses it, and the chooser
/// hid Calendar entirely when the states list was empty).
/// Events come from the calendars API for the range the shown
/// calendar face requested. Until a fetch delivers, events
/// stay as they were and the faces show a loading state,
/// never invented events.
class HaCalendarAdapter {
  HaCalendarAdapter({
    required this.store,
    required this.bridge,
    required this.requestProvider,
    this.refreshInterval = const Duration(seconds: 60),
  });

  final HaStatesStore store;
  final HaBridge bridge;

  /// Current fetch range, or null when no calendar face needs
  /// events. Entities are still tracked when this is null
  /// (for gating).
  final CalendarRequest? Function() requestProvider;
  final Duration refreshInterval;

  final StreamController<List<CalendarEntity>> _entitiesController =
      StreamController<List<CalendarEntity>>.broadcast();
  final StreamController<List<CalendarEvent>> _eventsController =
      StreamController<List<CalendarEvent>>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  Stream<List<CalendarEntity>> get entitiesStream =>
      _entitiesController.stream;
  Stream<List<CalendarEvent>> get eventsStream => _eventsController.stream;

  /// Emitted when the HA calendar API fails for a fetch, so
  /// the faces can show it instead of a silent empty grid.
  Stream<String> get errorStream => _errorController.stream;

  StreamSubscription<void>? _storeSub;
  Timer? _refreshTimer;
  Timer? _debounce;
  List<CalendarEntity> _apiEntities = const [];
  List<CalendarEntity> _lastEntities = const [];
  String? _lastEntitiesEncoded;
  String? _lastFetchKey;
  bool _fetchInFlight = false;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _storeSub = store.changes.listen((_) {
      _emitEntities();
      // A calendar state change can mean new events; refetch
      // debounced so a burst collapses into one fetch.
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), () {
        unawaited(_fetchEvents());
      });
    });
    _refreshTimer = Timer.periodic(refreshInterval, (_) {
      unawaited(checkNow());
    });
    unawaited(_fetchApiEntities());
    _emitEntities();
  }

  Future<void> checkNow({bool force = false}) async {
    await _fetchApiEntities();
    _emitEntities(force: force);
    await _fetchEvents(force: force);
  }

  void _emitEntities({bool force = false}) {
    if (!store.hasAnswered) return;
    final entities = parseCalendarEntities(
      jsonEncode(store.statesWithPrefix('calendar.')),
    );
    // Merge the API list: states win on name; the API list
    // only adds entities the states read missed.
    final seen = entities.map((e) => e.entityId).toSet();
    for (final entity in _apiEntities) {
      if (!seen.contains(entity.entityId)) entities.add(entity);
    }
    final encoded = jsonEncode(
      entities.map((e) => '${e.entityId}|${e.name}').toList(),
    );
    if (!force && encoded == _lastEntitiesEncoded) return;
    _lastEntitiesEncoded = encoded;
    _lastEntities = entities;
    if (!_entitiesController.isClosed) _entitiesController.add(entities);
  }

  Future<void> _fetchApiEntities() async {
    try {
      final raw = await bridge.callApi('GET', 'calendars');
      if (raw is List) {
        _apiEntities = parseCalendarEntities(jsonEncode(raw));
        _emitEntities();
      }
    } on HaBridgeException catch (e) {
      AppLog.warn('calendar', 'calendar list fetch failed', e);
    }
  }

  Future<void> _fetchEvents({bool force = false}) async {
    final request = requestProvider();
    if (request == null || _lastEntities.isEmpty || _fetchInFlight) return;
    final ids = _lastEntities.map((e) => e.entityId).toList();
    final key =
        '${ids.join(',')}|${request.start.toIso8601String()}|'
        '${request.end.toIso8601String()}';
    if (!force && key == _lastFetchKey) return;
    _lastFetchKey = key;
    _fetchInFlight = true;
    try {
      final rows = <Map<String, dynamic>>[];
      var failures = 0;
      for (final id in ids) {
        try {
          final path =
              'calendars/${Uri.encodeComponent(id)}'
              '?start=${Uri.encodeComponent(request.start.toIso8601String())}'
              '&end=${Uri.encodeComponent(request.end.toIso8601String())}';
          final raw = await bridge.callApi('GET', path);
          if (raw is List) {
            for (final e in raw) {
              if (e is Map) rows.add(_flattenEvent(id, e));
            }
          }
        } on HaBridgeException catch (e) {
          failures++;
          AppLog.warn('calendar', 'events fetch failed for $id', e);
        }
      }
      if (failures == ids.length) {
        // Every calendar failed: emit empty so the face shows
        // its error state instead of loading forever.
        if (!_eventsController.isClosed) _eventsController.add([]);
      } else if (!_eventsController.isClosed) {
        _eventsController.add(parseCalendarEvents(jsonEncode(rows)));
      }
      if (failures > 0 && !_errorController.isClosed) {
        _errorController.add('Home Assistant calendar request failed.');
      }
    } finally {
      _fetchInFlight = false;
    }
  }

  Map<String, dynamic> _flattenEvent(String calendarId, Map<dynamic, dynamic> e) {
    String asString(Object? v) => v is String ? v : '';
    return {
      'calendar': calendarId,
      'uid': asString(e['uid']),
      'summary': asString(e['summary']),
      'start': e['start'],
      'end': e['end'],
      'location': asString(e['location']),
      'description': asString(e['description']),
    };
  }

  /// Calls a calendar service for one entity, then refetches
  /// events so the change shows immediately. HA service data:
  /// create_event/update_event carry summary plus
  /// start_date/start_date_time and end_date/end_date_time
  /// (all-day dates are YYYY-MM-DD, end exclusive; timed
  /// datetimes are local ISO without offset), location, and
  /// description; delete_event carries uid only.
  Future<void> control(CalendarControl control) async {
    final data = _controlData(control);
    try {
      await bridge.callService(
        'calendar',
        control.service,
        data: data,
        target: {'entity_id': control.entityId},
      );
      await _fetchEvents(force: true);
    } on HaBridgeException catch (e) {
      AppLog.warn('calendar', 'control ${control.service} failed', e);
      if (!_errorController.isClosed) {
        _errorController.add('Home Assistant calendar request failed.');
      }
    }
  }

  Map<String, dynamic> _controlData(CalendarControl control) {
    String dateKey(DateTime dt) =>
        '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
    String dateTimeLocal(DateTime dt) {
      final local = dt.toLocal();
      return '${dateKey(local)}T'
          '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}:00';
    }

    if (control.service == 'delete_event') {
      return {'uid': control.uid ?? ''};
    }
    final event = control.event;
    if (event == null) return const {};
    return {
      if (control.uid != null) 'uid': control.uid,
      'summary': event.summary,
      event.allDay ? 'start_date' : 'start_date_time': event.allDay
          ? dateKey(event.start)
          : dateTimeLocal(event.start),
      event.allDay ? 'end_date' : 'end_date_time': event.allDay
          ? dateKey(event.end)
          : dateTimeLocal(event.end),
      'location': event.location,
      'description': event.description,
    };
  }

  void dispose() {
    _started = false;
    _storeSub?.cancel();
    _storeSub = null;
    _refreshTimer?.cancel();
    _debounce?.cancel();
    _entitiesController.close();
    _eventsController.close();
    _errorController.close();
  }
}
