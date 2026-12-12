import 'package:flutter/material.dart';

import '../services/todo_controller.dart';
import '../services/todo_data.dart';
import '../widgets/complication_tile.dart';
import '../widgets/homeview_glass.dart';
import 'reminders_app.dart';


/// Reminders face, Glance: the next due reminder
/// and the open count only — never the full list, never the
/// add field. The next due item is the earliest-due incomplete
/// item across all lists (due strings are HA ISO dates, so
/// lexical order is chronological); with no due item the face
/// shows only the count. Tapping the glance opens the
/// Reminders app ([RemindersView]); with no lists it renders
/// plain — never a dead tap.
class RemindersFaceView extends StatefulWidget {
  const RemindersFaceView({
    super.key,
    required this.controller,
    this.onOpenApp,
  });

  final TodoController controller;
  final void Function()? onOpenApp;

  @override
  State<RemindersFaceView> createState() => _RemindersFaceViewState();
}

class _RemindersFaceViewState extends State<RemindersFaceView> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final ground = theme.scaffoldBackgroundColor;
    final muted = onSurface.withValues(alpha: 0.54);
    if (controller.lists.isEmpty) {
      return Container(
        color: ground,
        child: Center(
          child: Text(
            'No reminders found',
            style: TextStyle(color: onSurface, fontSize: 20),
          ),
        ),
      );
    }
    final open = <TodoItem>[];
    for (final list in controller.lists) {
      open.addAll(
        controller.itemsFor(list.entityId).where((item) => !item.isCompleted),
      );
    }
    final due = open.where((item) => item.due != null).toList()
    ..sort((a, b) => a.due!.compareTo(b.due!));
    final next = due.isEmpty ? null : due.first;
    // HomeView restyle: the glance is a glass
    // tile with large count type, not plain text on black.
    final glance = HomeViewGlass(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${open.length} to do',
            style: TextStyle(
              color: onSurface,
              fontSize: 32,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          if (next != null) ...[
            Text(
              next.summary,
              style: TextStyle(color: onSurface, fontSize: 24),
            ),
            const SizedBox(height: 4),
            Text(
              'Due ${next.due}',
              style: TextStyle(color: muted, fontSize: 16),
            ),
          ] else
            Text(
              'Nothing due',
              style: TextStyle(color: muted, fontSize: 18),
            ),
        ],
      ),
    );
    final onOpenApp = widget.onOpenApp;
    return Container(
      color: ground,
      padding: const EdgeInsets.all(16),
      child: onOpenApp == null
          ? glance
          : ComplicationTile(onTap: onOpenApp, child: glance),
    );
  }
}
