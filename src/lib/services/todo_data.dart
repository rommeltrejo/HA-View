import 'dart:convert';
import 'app_log.dart';

/// Todo / reminders normalization. Pure functions, unit-testable.
/// No data is synthesized: an item shows only what Home Assistant
/// actually returns for a todo list.
///
/// HA facts (verified against HA docs / core source):
/// - A todo.* entity's state is the number of items with status
///   NEEDS_ACTION, or 'unknown' when items are unknown.
/// - Items themselves are NOT in hass.states. They come from
///   `todo/item/list` (callWS) or `todo.get_items` with
///   returnResponse, returning items with uid, summary, and
///   status ('needs_action' / 'completed'), plus optional
///   due / description.
/// - Item actions: add_item takes {item, due_date?, due_datetime?,
///   description?}; update_item takes {item, rename?, status?,
///   due_date?, due_datetime?, description?} (rename changes the
///   name; a field sent as null clears it); remove_item takes
///   {item: uid}; remove_completed_items takes no item fields.
///   There is NO action to create, delete, or rename a list —
///   lists are created in HA's own UI (Helpers -> Local To-Do).
/// - Each list advertises what it supports in its
///   supported_features attribute (HA TodoListEntityFeature):
///   CREATE_TODO_ITEM = 1, DELETE_TODO_ITEM = 2,
///   UPDATE_TODO_ITEM = 4, MOVE_TODO_ITEM = 8,
///   SET_DUE_DATE_ON_ITEM = 16, SET_DUE_DATETIME_ON_ITEM = 32,
///   SET_DESCRIPTION_ON_ITEM = 64. Sending a field the list
///   does not support fails in HA before anything is written,
///   so callers must gate on these bits.

String _asString(dynamic value) => value is String ? value : '';

bool _validTodoId(String id) =>
    RegExp(r'^todo\.[a-z0-9_]+$').hasMatch(id);

/// HA TodoListEntityFeature bits, as above. A null features value
/// means "unknown" (older data, tests, sample data): callers
/// treat unknown as capable, so a list is never locked out
/// for lack of metadata. Only an explicitly absent bit
/// disables a capability.
class TodoFeatures {
  static const int createItem = 1;
  static const int deleteItem = 2;
  static const int updateItem = 4;
  static const int moveItem = 8;
  static const int setDueDate = 16;
  static const int setDueDatetime = 32;
  static const int setDescription = 64;
}

class TodoListEntity {
  const TodoListEntity({
    required this.entityId,
    required this.name,
    required this.incompleteCount,
    this.supportedFeatures,
  });

  final String entityId;
  final String name;
  final int? incompleteCount;

  /// Raw supported_features bits from HA, or null when unknown.
  final int? supportedFeatures;

  bool _has(int bit) =>
      supportedFeatures == null || supportedFeatures! & bit != 0;

  bool get canCreate => _has(TodoFeatures.createItem);
  bool get canDelete => _has(TodoFeatures.deleteItem);
  bool get canUpdate => _has(TodoFeatures.updateItem);
  bool get canSetDueDate => _has(TodoFeatures.setDueDate);
  bool get canSetDescription => _has(TodoFeatures.setDescription);
}

class TodoItem {
  const TodoItem({
    required this.listId,
    required this.uid,
    required this.summary,
    required this.status,
    this.due,
    this.description,
  });

  final String listId;
  final String uid;
  final String summary;
  final String status;
  final String? due;
  final String? description;

  bool get isCompleted => status == 'completed';

  TodoItem copyWith({
    String? status,
    String? summary,
    String? due,
    String? description,
    bool clearDue = false,
    bool clearDescription = false,
  }) =>
      TodoItem(
        listId: listId,
        uid: uid,
        summary: summary ?? this.summary,
        status: status ?? this.status,
        due: clearDue ? null : (due ?? this.due),
        description:
            clearDescription ? null : (description ?? this.description),
      );
}

/// One validated control action, handed to the HA face WebView.
class TodoControl {
  const TodoControl({
    required this.service,
    required this.entityId,
    this.item,
    this.status,
    this.rename,
    this.dueDate,
    this.dueDatetime,
    this.description,
    this.clearDue = false,
    this.clearDescription = false,
  });

  final String service;
  final String entityId;

  /// Item uid for update/remove, summary for add.
  final String? item;
  final String? status;

  /// update_item only: new name for the item.
  final String? rename;

  /// add/update only: due date as 'YYYY-MM-DD', or a full
  /// ISO datetime for dueDatetime. Only one of the two.
  final String? dueDate;
  final String? dueDatetime;

  /// add/update only: description text.
  final String? description;

  /// update_item only: send the field as null to clear it.
  final bool clearDue;
  final bool clearDescription;
}

TodoListEntity? normalizeTodoList(dynamic raw) {
  if (raw is! Map) return null;
  final entityId = _asString(raw['entity_id']);
  if (!_validTodoId(entityId)) return null;
  final state = _asString(raw['state']);
  final attrs = raw['attributes'];
  final name = attrs is Map ? _asString(attrs['friendly_name']) : '';
  final features =
      attrs is Map && attrs['supported_features'] is int
          ? attrs['supported_features'] as int
          : null;
  return TodoListEntity(
    entityId: entityId,
    name: name.isEmpty ? entityId : name,
    incompleteCount: int.tryParse(state),
    supportedFeatures: features,
  );
}

List<TodoListEntity> parseTodoLists(dynamic result) {
  if (result is! String || result.isEmpty) return [];
  try {
    final decoded = jsonDecode(result);
    if (decoded is! List) return [];
    final lists = decoded
      .map(normalizeTodoList)
      .whereType<TodoListEntity>()
      .toList();
    lists.sort((a, b) => a.entityId.compareTo(b.entityId));
    return lists;
  } catch (e) {
    AppLog.warn('todo', 'todo lists parse failed', e);
    return [];
  }
}

TodoItem? normalizeTodoItem(dynamic raw, String listId) {
  if (raw is! Map) return null;
  final summary = _asString(raw['summary']);
  if (summary.isEmpty) return null;
  final uid = _asString(raw['uid']);
  final status = _asString(raw['status']);
  if (status != 'needs_action' && status != 'completed') return null;
  final due = _asString(raw['due']);
  final description = _asString(raw['description']);
  return TodoItem(
    listId: listId,
    // Items without a uid cannot be updated/removed, so they are
    // shown with their summary as the fallback key only if the
    // caller needs it; controls require a uid and are disabled
    // for uid-less items by the controller.
    uid: uid,
    summary: summary,
    status: status,
    due: due.isEmpty ? null : due,
    description: description.isEmpty ? null : description,
  );
}

/// Parses the adapter's stored items JSON. Shape is a flat list of
/// {list, uid, summary, status, due, description} rows, as built
/// by the adapter (which already flattened both the callWS
/// and the get_items response shapes).
List<TodoItem> parseTodoItems(dynamic result) {
  if (result is! String || result.isEmpty) return [];
  try {
    final decoded = jsonDecode(result);
    if (decoded is! List) return [];
    final items = <TodoItem>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final listId = _asString(raw['list']);
      if (!_validTodoId(listId)) continue;
      final item = normalizeTodoItem(raw, listId);
      if (item != null) items.add(item);
    }
    return items;
  } catch (e) {
    AppLog.warn('todo', 'todo items parse failed', e);
    return [];
  }
}

/// Needs-action items first, in HA's returned order, then
/// completed items in returned order.
List<TodoItem> orderItems(List<TodoItem> items) {
  final open = items.where((i) => !i.isCompleted).toList();
  final done = items.where((i) => i.isCompleted).toList();
  return [...open, ...done];
}

TodoControl? toggleControl(TodoItem item) {
  if (item.uid.isEmpty) return null;
  return TodoControl(
    service: 'update_item',
    entityId: item.listId,
    item: item.uid,
    status: item.isCompleted ? 'needs_action' : 'completed',
  );
}

TodoControl? removeControl(TodoItem item) {
  if (item.uid.isEmpty) return null;
  return TodoControl(
    service: 'remove_item',
    entityId: item.listId,
    item: item.uid,
  );
}

TodoControl? removeCompletedControl(String listId) {
  if (!_validTodoId(listId)) return null;
  return TodoControl(
    service: 'remove_completed_items',
    entityId: listId,
  );
}

TodoControl? addControl(
  String listId,
  String summary, {
  String? dueDate,
  String? description,
}) {
  final trimmed = summary.trim();
  if (!_validTodoId(listId) || trimmed.isEmpty) return null;
  final due = dueDate?.trim();
  final desc = description?.trim();
  return TodoControl(
    service: 'add_item',
    entityId: listId,
    item: trimmed,
    dueDate: due != null && due.isNotEmpty ? due : null,
    description: desc != null && desc.isNotEmpty ? desc : null,
  );
}

/// Builds an update_item control. At least one change is
/// required: a rename, a status, a due date, a description,
/// or a clear. Callers gate on the list's supported features
/// (canUpdate for rename/status, canSetDueDate for due,
/// canSetDescription for description) before calling this.
TodoControl? updateControl(
  TodoItem item, {
  String? rename,
  String? status,
  String? dueDate,
  String? description,
  bool clearDue = false,
  bool clearDescription = false,
}) {
  if (item.uid.isEmpty) return null;
  final newName = rename?.trim();
  final due = dueDate?.trim();
  final desc = description?.trim();
  final hasChange = (newName != null && newName.isNotEmpty) ||
      status != null ||
      (due != null && due.isNotEmpty) ||
      clearDue ||
      (desc != null && desc.isNotEmpty) ||
      clearDescription;
  if (!hasChange) return null;
  return TodoControl(
    service: 'update_item',
    entityId: item.listId,
    item: item.uid,
    rename: newName != null && newName.isNotEmpty ? newName : null,
    status: status,
    dueDate: due != null && due.isNotEmpty ? due : null,
    description: desc != null && desc.isNotEmpty ? desc : null,
    clearDue: clearDue,
    clearDescription: clearDescription,
  );
}
