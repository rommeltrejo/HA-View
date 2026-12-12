part of 'reminders_app.dart';

/// The reminder edit sheet, split out of the Reminders app file.
class _EditItemSheet extends StatefulWidget {
  const _EditItemSheet({
    required this.item,
    required this.canSetDueDate,
    required this.canSetDescription,
    required this.onSave,
  });

  final TodoItem item;
  final bool canSetDueDate;
  final bool canSetDescription;
  final void Function({
    String? rename,
    String? dueDate,
    String? description,
    bool clearDue,
    bool clearDescription,
  })
  onSave;

  @override
  State<_EditItemSheet> createState() => _EditItemSheetState();
}

class _EditItemSheetState extends State<_EditItemSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  DateTime? _dueDate;
  bool _dueCleared = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item.summary);
    _descriptionController = TextEditingController(
      text: widget.item.description ?? '',
    );
    _dueDate = _parseDueDate(widget.item.due);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final surface = theme.colorScheme.surface;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            style: TextStyle(color: onSurface),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Name',
            ),
          ),
          if (widget.canSetDueDate) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton.icon(
                  icon: Icon(Icons.calendar_today, size: 18, color: onSurface),
                  label: Text(
                    _dueDate == null ? 'Due date' : _formatDate(_dueDate!),
                    style: TextStyle(color: onSurface),
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() {
                        _dueDate = picked;
                        _dueCleared = false;
                      });
                    }
                  },
                ),
                if (_dueDate != null)
                  TextButton(
                    onPressed: () => setState(() {
                      _dueDate = null;
                      _dueCleared = true;
                    }),
                    child: Text(
                      'No due date',
                      style: TextStyle(color: onSurface),
                    ),
                  ),
              ],
            ),
          ],
          if (widget.canSetDescription) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              style: TextStyle(color: onSurface),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Description',
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: onSurface,
                    foregroundColor: surface,
                  ),
                  onPressed: () {
                    widget.onSave(
                      rename: _nameController.text,
                      dueDate: _dueDate == null ? null : _formatDate(_dueDate!),
                      description: _descriptionController.text,
                      clearDue: _dueCleared,
                      clearDescription:
                          widget.item.description != null &&
                          _descriptionController.text.trim().isEmpty,
                    );
                    Navigator.of(context).pop();
                  },
                  child: const Text('Save'),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel', style: TextStyle(color: onSurface)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Coloured list tiles, Roadmap 2: the HomeView photo's
/// Scheduled pink, Groceries teal, My Tasks blue, plus a
/// purple for a fourth list, cycled by list order.
const _reminderListColors = [
  Color(0xFFF49DB1),
  Color(0xFF3EC6B0),
  Color(0xFF5EB2F2),
  Color(0xFFC9A7EB),
];
