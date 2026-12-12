import 'package:flutter/material.dart';

import '../services/todo_controller.dart';
import '../services/todo_data.dart';
import '../widgets/app_back_gestures.dart';
import '../widgets/ha_webview.dart';

part 'reminders_bodies.dart';
part 'reminders_edit_sheet.dart';

class RemindersView extends StatefulWidget {
  const RemindersView({
    super.key,
    required this.controller,
    this.startAtOverview = false,
    this.defaultListId,
    this.haUrl,
    this.onBack,
    this.backController,
  });

  final TodoController controller;

  /// True only for the lists-view screenshot/test: show the
  /// overview first. Default is false — every time the app
  /// is opened it starts in the default list's reminders,
  /// and the back arrow returns to the lists view.
  final bool startAtOverview;

  /// Stored default list entity id (todo.*), or null for
  /// "first list". A stale id falls back to the first list.
  final String? defaultListId;

  /// The HA base URL, for the Add List modal. Null in
  /// sample-data mode, where no HA page can be opened.
  final String? haUrl;

  /// Back to the Apps Drawer, in the overview header. Null
  /// hides the header back button. Inside a list, the
  /// arrow returns to the overview first.
  final VoidCallback? onBack;

  /// Registers the drilled-in back step (list -> overview)
  /// with the shell, so back swipes step inside the app
  /// before leaving it, like the visible arrow.
  final AppBackController? backController;

  @override
  State<RemindersView> createState() => _RemindersViewState();
}

class _RemindersViewState extends State<RemindersView> {
  final _addController = TextEditingController();
  final _addDescriptionController = TextEditingController();
  late bool _showOverview = widget.startAtOverview;
  // Apple pattern: a plus button only, never a text box just
  // sitting there. Tapping the plus shows the text box (with
  // Add and Cancel); adding or cancelling hides it again.
  bool _showAddItemField = false;
  // The default list is applied once per app open (per
  // widget instance), so in-session navigation (back to
  // lists, tap another list) is never overridden by it.
  bool _defaultApplied = false;
  DateTime? _addDueDate;
  String? _lastShownError;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _applyDefault();
  }

  /// Select the default list (stored id if it exists, else
  /// the first list) once. If HA lists have not arrived yet,
  /// _onChanged retries on the first poll that brings them.
  /// setState for the body builders in reminders_bodies.dart
  /// (extensions cannot call the protected setState).
  void _update(void Function() change) => setState(change);

  void _applyDefault() {
    if (_showOverview || _defaultApplied) return;
    final controller = widget.controller;
    if (controller.lists.isEmpty) return;
    final resolved = controller.defaultList(widget.defaultListId);
    if (resolved == null) return;
    _defaultApplied = true;
    controller.selectList(resolved.entityId);
  }

  @override
  void dispose() {
    widget.backController?.setHandler(null);
    _addController.dispose();
    _addDescriptionController.dispose();
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    _applyDefault();
    final error = widget.controller.errorMessage;
    if (error != null && error != _lastShownError) {
      _lastShownError = error;
      widget.controller.clearError();
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
        });
      }
    }
    if (mounted) setState(() {});
  }

  /// Add List: a short instruction popup first (OK dismisses
  /// it), then an 80% modal showing HA's own Helpers page,
  /// where the list is created. Closing the modal asks for
  /// an immediate refresh, so the new list appears. Lists
  /// are created in HA only — HA has no action to create one
  /// from the app — so without an HA URL (sample-data mode)
  /// the flow ends at the instructions.
  Future<void> _showCreateListFlow() async {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final surface = theme.colorScheme.surface;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // Follows the app theme (Roadmap 6): palette
        // surface and text, never forced light.
        backgroundColor: surface,
        title: Text(
          'Create a list in Home Assistant',
          style: TextStyle(color: onSurface),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('1. Tap Create Helper', style: TextStyle(color: onSurface)),
            SizedBox(height: 8),
            Text('2. Tap Local To-Do', style: TextStyle(color: onSurface)),
            SizedBox(height: 8),
            Text('3. Type a name', style: TextStyle(color: onSurface)),
            SizedBox(height: 8),
            Text('4. Tap Submit', style: TextStyle(color: onSurface)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('OK', style: TextStyle(color: onSurface)),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;
    final haUrl = widget.haUrl;
    if (haUrl == null || haUrl.isEmpty) return;
    final base = haUrl.endsWith('/')
        ? haUrl.substring(0, haUrl.length - 1)
        : haUrl;
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        // Follows the app theme (Roadmap 6): palette
        // surface and text, never forced light.
        backgroundColor: surface,
        insetPadding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width * 0.1,
          vertical: MediaQuery.sizeOf(context).height * 0.1,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: 16),
                    child: Text(
                      'Home Assistant',
                      style: TextStyle(
                        color: onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: onSurface),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(child: HaWebView(initialUrl: '$base/config/helpers')),
          ],
        ),
      ),
    );
    widget.controller.onRefreshRequest?.call();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final ground = theme.scaffoldBackgroundColor;
    final surface = theme.colorScheme.surface;
    final muted = onSurface.withValues(alpha: 0.54);
    final faint = onSurface.withValues(alpha: 0.38);
    final divider = theme.dividerColor;
    final lists = controller.lists;
    final selected = controller.selectedList;
    // Back steps inside the app first: drilled into a list,
    // back returns to the overview; at the overview, back
    // leaves the app (the shell's drawer destination).
    final drilledIn = lists.isNotEmpty && selected != null && !_showOverview;
    widget.backController?.setHandler(
      drilledIn
          ? () {
              if (mounted) setState(() => _showOverview = true);
            }
          : null,
    );
    if (lists.isEmpty || selected == null) {
      final empty = Container(
        color: ground,
        child: Center(
          child: Text(
            'No reminders found',
            style: TextStyle(color: onSurface, fontSize: 20),
          ),
        ),
      );
      if (widget.onBack == null) return empty;
      return Stack(
        children: [
          empty,
          Positioned(
            top: 16,
            left: 16,
            child: AppBackButton(onBack: widget.onBack!, color: onSurface),
          ),
        ],
      );
    }
    if (_showOverview) {
      return _overviewBody(
        context,
        controller: controller,
        lists: lists,
        onSurface: onSurface,
        ground: ground,
        muted: muted,
      );
    }
    return _listBody(
      context,
      controller: controller,
      lists: lists,
      selected: selected,
      onSurface: onSurface,
      ground: ground,
      surface: surface,
      muted: muted,
      faint: faint,
      divider: divider,
    );
  }

  void _add() {
    final text = _addController.text;
    final due = _addDueDate;
    if (widget.controller.addItem(
      text,
      dueDate: due == null ? null : _formatDate(due),
      description: _addDescriptionController.text,
    )) {
      _addController.clear();
      _addDescriptionController.clear();
      setState(() {
        _showAddItemField = false;
        _addDueDate = null;
      });
    }
  }

  /// Native edit sheet for one item: rename, due date,
  /// description. Only the fields this list supports are
  /// shown; saving sends just what changed to HA.
  void _editItem(TodoItem item) {
    final controller = widget.controller;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _EditItemSheet(
        item: item,
        canSetDueDate: controller.canSetDueDate,
        canSetDescription: controller.canSetDescription,
        onSave:
            ({
              String? rename,
              String? dueDate,
              String? description,
              bool clearDue = false,
              bool clearDescription = false,
            }) {
              controller.editItem(
                item,
                rename: rename,
                dueDate: dueDate,
                description: description,
                clearDue: clearDue,
                clearDescription: clearDescription,
              );
            },
      ),
    );
  }
}

String _formatDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime? _parseDueDate(String? due) {
  if (due == null || due.length < 10) return null;
  return DateTime.tryParse(due.substring(0, 10));
}

/// Bottom sheet for editing one reminder. Name first, then
/// a due date row (pick a date, or clear it) and a
/// description field — each only when the list supports it.
