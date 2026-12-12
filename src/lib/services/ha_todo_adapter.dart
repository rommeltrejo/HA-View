import 'dart:async';
import 'dart:convert';

import 'app_log.dart';
import 'ha_bridge.dart';
import 'ha_states_store.dart';
import 'store_slice_emitter.dart';
import 'todo_data.dart';

/// Todo lists from the shared states store; items through the
/// bridge (they do not live in states). Fetch route:
/// `todo/item/list` over the WebSocket first; if that fails,
/// `todo.get_items` with its response flattened the same way,
/// so parsing never depends on which route HA used. A failed
/// fetch keeps the last good items; only a delivered fetch
/// replaces them.
class HaTodoAdapter {
  HaTodoAdapter({
    required HaStatesStore store,
    required this.bridge,
    this.refreshInterval = const Duration(seconds: 30),
  }) : _listsEmitter = SliceEmitter<List<TodoListEntity>>(
         store: store,
         rawSlice: () => store.statesWithPrefix('todo.'),
         parse: (raw) => parseTodoLists(jsonEncode(raw)),
       );

  final HaBridge bridge;
  final Duration refreshInterval;
  final SliceEmitter<List<TodoListEntity>> _listsEmitter;

  final StreamController<List<TodoItem>> _itemsController =
      StreamController<List<TodoItem>>.broadcast();

  Stream<List<TodoListEntity>> get listsStream => _listsEmitter.stream;
  Stream<List<TodoItem>> get itemsStream => _itemsController.stream;

  StreamSubscription<List<TodoListEntity>>? _listsSub;
  Timer? _refreshTimer;
  bool _fetchInFlight = false;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _listsSub = _listsEmitter.stream.listen((_) {
      unawaited(_fetchItems());
    });
    _listsEmitter.start();
    _refreshTimer = Timer.periodic(refreshInterval, (_) {
      unawaited(_fetchItems());
    });
  }

  Future<void> checkNow() async {
    _listsEmitter.emit(force: true);
    await _fetchItems();
  }

  Future<void> _fetchItems() async {
    final lists = _listsEmitter.last;
    if (lists == null || _fetchInFlight) return;
    if (lists.isEmpty) {
      if (!_itemsController.isClosed) _itemsController.add([]);
      return;
    }
    _fetchInFlight = true;
    try {
      final rows = <Map<String, dynamic>>[];
      var delivered = 0;
      for (final list in lists) {
        final items = await _fetchListItems(list.entityId);
        if (items == null) continue;
        delivered++;
        for (final item in items) {
          rows.add(_flattenItem(list.entityId, item));
        }
      }
      // Only a delivered fetch replaces the items; when every
      // list failed, the last good items stay on screen.
      if (delivered > 0 && !_itemsController.isClosed) {
        _itemsController.add(parseTodoItems(jsonEncode(rows)));
      }
    } finally {
      _fetchInFlight = false;
    }
  }

  Future<List<dynamic>?> _fetchListItems(String entityId) async {
    try {
      final res = await bridge.request({
        'type': 'todo/item/list',
        'entity_id': entityId,
      });
      if (res is Map && res['items'] is List) {
        return res['items'] as List<dynamic>;
      }
      return const [];
    } on HaBridgeException catch (e) {
      AppLog.warn('todo', 'item/list failed for $entityId, trying get_items', e);
    }
    try {
      final res = await bridge.callService(
        'todo',
        'get_items',
        target: {'entity_id': entityId},
        returnResponse: true,
      );
      return _itemsFromServiceResponse(res, entityId);
    } on HaBridgeException catch (e) {
      AppLog.warn('todo', 'get_items failed for $entityId', e);
      return null;
    }
  }

  List<dynamic> _itemsFromServiceResponse(Object? res, String entityId) {
    if (res is Map) {
      final response = res['response'];
      if (response is Map) {
        final perEntity = response[entityId];
        if (perEntity is Map && perEntity['items'] is List) {
          return perEntity['items'] as List<dynamic>;
        }
      }
      final perEntity = res[entityId];
      if (perEntity is Map && perEntity['items'] is List) {
        return perEntity['items'] as List<dynamic>;
      }
      if (res['items'] is List) return res['items'] as List<dynamic>;
    }
    return const [];
  }

  Map<String, dynamic> _flattenItem(String listId, Object? raw) {
    String asString(Object? v) => v is String ? v : '';
    final item = raw is Map ? raw : const {};
    return {
      'list': listId,
      'uid': asString(item['uid']),
      'summary': asString(item['summary']),
      'status': asString(item['status']),
      'due': asString(item['due']),
      'description': asString(item['description']),
    };
  }

  /// Calls a todo control service for one entity, then
  /// refetches items so the change shows immediately. A field
  /// sent as null clears it in HA (update_item only).
  Future<void> control(TodoControl control) async {
    try {
      await bridge.callService(
        'todo',
        control.service,
        data: _controlData(control),
        target: {'entity_id': control.entityId},
      );
      await _fetchItems();
    } on HaBridgeException catch (e) {
      AppLog.warn('todo', 'control ${control.service} failed', e);
    }
  }

  Map<String, dynamic> _controlData(TodoControl control) {
    final data = <String, dynamic>{};
    switch (control.service) {
      case 'add_item':
        data['item'] = control.item;
        if (control.dueDate != null) data['due_date'] = control.dueDate;
        if (control.dueDatetime != null) {
          data['due_datetime'] = control.dueDatetime;
        }
        if (control.description != null) {
          data['description'] = control.description;
        }
      case 'update_item':
        data['item'] = control.item;
        if (control.rename != null) data['rename'] = control.rename;
        if (control.status != null) data['status'] = control.status;
        if (control.clearDue) {
          data['due_date'] = null;
        } else if (control.dueDate != null) {
          data['due_date'] = control.dueDate;
        }
        if (control.dueDatetime != null) {
          data['due_datetime'] = control.dueDatetime;
        }
        if (control.clearDescription) {
          data['description'] = null;
        } else if (control.description != null) {
          data['description'] = control.description;
        }
      case 'remove_item':
        data['item'] = control.item;
      case 'remove_completed_items':
        break;
    }
    return data;
  }

  void dispose() {
    _started = false;
    _listsSub?.cancel();
    _listsSub = null;
    _refreshTimer?.cancel();
    _listsEmitter.dispose();
    _itemsController.close();
  }
}
