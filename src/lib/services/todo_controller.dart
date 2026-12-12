import 'dart:async';

import 'package:flutter/material.dart';

import 'todo_data.dart';

/// Holds the latest todo lists and items from the HA face
/// WebView, and the control callback the HA face wires to the
/// WebView. Notifies listeners (the Reminders face and the
/// availability gating) on every snapshot.
///
/// Control is user-initiated only. Toggle and edit are
/// optimistic (the item is real, only its fields change, and
/// the next poll reconciles it). Add/remove do not invent
/// items: after the service call the controller asks the
/// adapter for an immediate refresh, so the real HA result
/// appears within seconds.
///
/// Every change is verified against the next HA snapshot.
/// A change that has not landed after a fresh snapshot is
/// sent again — up to two retries, seconds apart — and only
/// then does the controller give up: the optimistic change
/// is put back how it was and [errorMessage] says so, so
/// the screen never silently disagrees with HA.
///
/// Lists come only from HA. There is no local list: HA has
/// no action to create a list, so lists are created in HA's
/// own UI and picked up on the next poll.
class TodoController extends ChangeNotifier {
  /// Called when the user toggles, adds, edits, or removes
  /// an item.
  void Function(TodoControl control)? onControl;

  /// Called after a change, so the HA face can re-fetch
  /// items immediately instead of waiting for the next poll.
  void Function()? onRefreshRequest;

  /// How long to wait for a fresh HA snapshot before
  /// deciding a change has not landed. Overridden in tests.
  Duration retryDelay = const Duration(seconds: 3);

  /// Retries after the first attempt.
  static const int maxRetries = 2;

  List<TodoListEntity> _lists = [];
  List<TodoItem> _items = [];
  String? _selectedId;

  List<TodoListEntity> get lists => List.unmodifiable(_lists);
  bool get available => _lists.isNotEmpty;

  /// Hide completed items in the Reminders app.
  /// In-memory only (not persisted): the default view still
  /// shows completed items struck through, HA order preserved
  /// (open first) either way.
  bool _hideCompleted = false;
  bool get hideCompleted => _hideCompleted;

  void setHideCompleted(bool value) {
    if (_hideCompleted == value) return;
    _hideCompleted = value;
    notifyListeners();
  }

  /// The last change that gave up after retries, in plain
  /// language, or null. The face shows it once and clears it.
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  void clearError() {
    _errorMessage = null;
  }

  final List<_PendingChange> _pending = [];
  Timer? _verifyTimer;

  TodoListEntity? get selectedList {
    if (_lists.isEmpty) return null;
    if (_selectedId != null) {
      for (final list in _lists) {
        if (list.entityId == _selectedId) return list;
      }
    }
    return _lists.first;
  }

  /// What the selected list actually supports, from HA's
  /// supported_features. Unknown (null) means capable, so
  /// sample data and older snapshots are never locked out.
  bool get canAdd => selectedList?.canCreate ?? false;
  bool get canEdit => selectedList?.canUpdate ?? false;
  bool get canDelete => selectedList?.canDelete ?? false;
  bool get canSetDueDate => selectedList?.canSetDueDate ?? false;
  bool get canSetDescription =>
      selectedList?.canSetDescription ?? false;

  /// The list the Reminders app opens in by default: the
  /// stored default list id when it exists in [_lists],
  /// otherwise the first list. A stale stored id (a list HA
  /// no longer returns) falls back to the first list, never
  /// to null and never to a crash. Null stored id also
  /// means "first list".
  TodoListEntity? defaultList(String? storedDefaultId) {
    if (_lists.isEmpty) return null;
    if (storedDefaultId != null) {
      for (final list in _lists) {
        if (list.entityId == storedDefaultId) return list;
      }
    }
    return _lists.first;
  }

  List<TodoItem> itemsFor(String listId) =>
      orderItems(_items.where((item) => item.listId == listId).toList());

  List<TodoItem> get selectedItems {
    final list = selectedList;
    if (list == null) return [];
    final items = itemsFor(list.entityId);
    if (!_hideCompleted) return items;
    return items.where((item) => !item.isCompleted).toList();
  }

  void setLists(List<TodoListEntity> next) {
    _lists = List.of(next);
    if (_selectedId != null &&
        !_lists.any((list) => list.entityId == _selectedId)) {
      _selectedId = null;
    }
    notifyListeners();
  }

  void setItems(List<TodoItem> next) {
    _items = List.of(next);
    _checkPending();
    notifyListeners();
  }

  void selectList(String entityId) {
    if (!_lists.any((list) => list.entityId == entityId)) return;
    _selectedId = entityId;
    notifyListeners();
  }

  void toggleItem(TodoItem item) {
    final control = toggleControl(item);
    if (control == null) return;
    final target =
        item.isCompleted ? 'needs_action' : 'completed';
    _items = _items
      .map(
          (candidate) => candidate.uid == item.uid &&
                  candidate.listId == item.listId
              ? candidate.copyWith(status: target)
              : candidate,
        )
      .toList();
    notifyListeners();
    onControl?.call(control);
    onRefreshRequest?.call();
    _track(
      control,
      isSatisfied: () => _items.any(
        (candidate) =>
            candidate.uid == item.uid &&
            candidate.listId == item.listId &&
            candidate.status == target,
      ),
      revert: () {
        _items = _items
          .map(
              (candidate) => candidate.uid == item.uid &&
                      candidate.listId == item.listId
                  ? candidate.copyWith(status: item.status)
                  : candidate,
            )
          .toList();
        notifyListeners();
      },
      errorMessage: 'Could not save that change. Please try again.',
    );
  }

  void removeItem(TodoItem item) {
    final control = removeControl(item);
    if (control == null) return;
    onControl?.call(control);
    onRefreshRequest?.call();
    _track(
      control,
      isSatisfied: () => !_items.any(
        (candidate) =>
            candidate.uid == item.uid &&
            candidate.listId == item.listId,
      ),
      revert: () {},
      errorMessage: 'Could not delete that reminder. Please try again.',
    );
  }

  void removeCompleted() {
    final list = selectedList;
    if (list == null || !list.canDelete) return;
    if (!itemsFor(list.entityId).any((item) => item.isCompleted)) return;
    final control = removeCompletedControl(list.entityId);
    if (control == null) return;
    onControl?.call(control);
    onRefreshRequest?.call();
    _track(
      control,
      isSatisfied: () => !itemsFor(
        list.entityId,
      ).any((item) => item.isCompleted),
      revert: () {},
      errorMessage:
          'Could not clear completed reminders. Please try again.',
    );
  }

  bool addItem(
    String summary, {
    String? dueDate,
    String? description,
  }) {
    final list = selectedList;
    if (list == null || !list.canCreate) return false;
    // Only send fields the list supports; the face never
    // offers the others, this is the backstop.
    final control = addControl(
      list.entityId,
      summary,
      dueDate: list.canSetDueDate ? dueDate : null,
      description: list.canSetDescription ? description : null,
    );
    if (control == null) return false;
    final trimmed = summary.trim();
    onControl?.call(control);
    onRefreshRequest?.call();
    _track(
      control,
      isSatisfied: () => _items.any(
        (candidate) =>
            candidate.listId == list.entityId &&
            candidate.summary == trimmed &&
            !candidate.isCompleted,
      ),
      revert: () {},
      errorMessage: 'Could not add that reminder. Please try again.',
    );
    return true;
  }

  /// Edits an item in place: rename, due date, description,
  /// or clearing either. Only fields the list supports are
  /// sent. Returns false when nothing changed or the list
  /// does not support editing.
  bool editItem(
    TodoItem item, {
    String? rename,
    String? dueDate,
    String? description,
    bool clearDue = false,
    bool clearDescription = false,
  }) {
    final list = selectedList;
    if (list == null || !list.canUpdate) return false;
    final control = updateControl(
      item,
      rename: rename,
      dueDate: list.canSetDueDate ? dueDate : null,
      description: list.canSetDescription ? description : null,
      clearDue: list.canSetDueDate && clearDue,
      clearDescription: list.canSetDescription && clearDescription,
    );
    if (control == null) return false;
    final updated = item.copyWith(
      summary: control.rename,
      due: control.dueDate,
      description: control.description,
      clearDue: control.clearDue,
      clearDescription: control.clearDescription,
    );
    _items = _items
      .map(
          (candidate) => candidate.uid == item.uid &&
                  candidate.listId == item.listId
              ? updated
              : candidate,
        )
      .toList();
    notifyListeners();
    onControl?.call(control);
    onRefreshRequest?.call();
    _track(
      control,
      isSatisfied: () {
        final found = _items.where(
          (candidate) =>
              candidate.uid == item.uid &&
              candidate.listId == item.listId,
        );
        if (found.isEmpty) return false;
        final current = found.first;
        return current.summary == updated.summary &&
            current.due == updated.due &&
            current.description == updated.description;
      },
      revert: () {
        _items = _items
          .map(
              (candidate) => candidate.uid == item.uid &&
                      candidate.listId == item.listId
                  ? item
                  : candidate,
            )
          .toList();
        notifyListeners();
      },
      errorMessage: 'Could not save that change. Please try again.',
    );
    return true;
  }

  void _track(
    TodoControl control, {
    required bool Function() isSatisfied,
    required void Function() revert,
    required String errorMessage,
  }) {
    _pending.add(
      _PendingChange(
        control: control,
        isSatisfied: isSatisfied,
        revert: revert,
        errorMessage: errorMessage,
      ),
    );
    _armVerifyTimer();
  }

  /// A fresh snapshot arrived: drop what landed, mark the
  /// rest as having fresh data to judge against.
  void _checkPending() {
    if (_pending.isEmpty) return;
    for (final change in _pending) {
      change.awaitingRefresh = false;
    }
    _pending.removeWhere((change) => change.isSatisfied());
    if (_pending.isEmpty) {
      _verifyTimer?.cancel();
      _verifyTimer = null;
    }
  }

  void _armVerifyTimer() {
    _verifyTimer?.cancel();
    _verifyTimer = Timer(retryDelay, _onVerifyTick);
  }

  void _onVerifyTick() {
    _verifyTimer = null;
    if (_pending.isEmpty) return;
    final remaining = <_PendingChange>[];
    for (final change in List.of(_pending)) {
      if (change.isSatisfied()) continue;
      if (change.awaitingRefresh) {
        // The refresh was asked for but no fresh snapshot
        // has arrived yet: ask again and wait, do not
        // re-send the change on stale data.
        onRefreshRequest?.call();
        remaining.add(change);
        continue;
      }
      if (change.attempts <= maxRetries) {
        change.attempts++;
        change.awaitingRefresh = true;
        onControl?.call(change.control);
        onRefreshRequest?.call();
        remaining.add(change);
        continue;
      }
      change.revert();
      _errorMessage = change.errorMessage;
    }
    _pending
    ..clear()
    ..addAll(remaining);
    if (_errorMessage != null) notifyListeners();
    if (_pending.isNotEmpty) _armVerifyTimer();
  }

  @override
  void dispose() {
    _verifyTimer?.cancel();
    super.dispose();
  }
}

class _PendingChange {
  _PendingChange({
    required this.control,
    required this.isSatisfied,
    required this.revert,
    required this.errorMessage,
  });

  final TodoControl control;
  final bool Function() isSatisfied;
  final void Function() revert;
  final String errorMessage;

  int attempts = 1;
  bool awaitingRefresh = true;
}
