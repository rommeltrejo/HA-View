part of 'reminders_app.dart';

/// The Reminders app bodies: the lists overview and the
/// drilled-in list. Split out of the app file; same
/// library, the builders use the view state directly.
extension _RemindersBodies on _RemindersViewState {
  Widget _overviewBody(
    BuildContext context, {
    required TodoController controller,
    required List<TodoListEntity> lists,
    required Color onSurface,
    required Color ground,
    required Color muted,
  }) {
    // OG overview only, not drilled down: every entry
    // here is a list, never a reminder. Partitioning,
    // like the OG photo: the first 4 lists as big tiles,
    // subsequent lists (5th onwards) as plain rows below
    // the tiles, like the OG's Wellness / Shop rows.
    // Each list appears ONCE total, never duplicated as
    // tile + row. With only 2 real/sample lists, the
    // overview is 2 tiles + Add List, no rows — that is
    // correct, and no list is invented to fill it.
    // With 6 lists it is 4 tiles + 2 rows; with 7+ lists
    // the rows section grows. Add List sits directly
    // under the tiles/rows, nothing Expanded/pinned to
    // the bottom.
    void openList(TodoListEntity list) {
      controller.selectList(list.entityId);
      _update(() => _showOverview = false);
    }

    int countFor(TodoListEntity list) =>
        list.incompleteCount ??
        controller
          .itemsFor(list.entityId)
          .where((item) => !item.isCompleted)
          .length;
    final tileLists = lists.take(4).toList();
    final rowLists = lists.skip(4).toList();
    // big tiles a little less wide,
    // still 2 per row — content width 86% of before,
    // centred by symmetric side padding (7% of screen
    // width extra on each side, on top of the 16 px).
    // Rows and Add List share the same narrower column,
    // so tiles and rows stay aligned.
    final screenWidth = MediaQuery.sizeOf(context).width;
    final sidePadding = 16 + screenWidth * 0.07;
    return Container(
      color: ground,
      padding: EdgeInsets.fromLTRB(sidePadding, 16, sidePadding, 16),
      child: ListView(
        children: [
          Row(
            children: [
              if (widget.onBack != null)
                AppBackButton(onBack: widget.onBack!, color: onSurface),
              Text(
                'Reminders',
                style: TextStyle(
                  color: onSurface,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Compact OG tiles: 2 columns, fixed height
          // 88 px (down from 110 px, and ~363 px before;
          // a fixed height, not an aspect ratio, so the
          // height does not shrink on narrow screens and
          // overflow the content). Content is tight at
          // the top — icon/count row, then name — with
          // no Spacer creating an empty middle. Corners
          // are generously rounded (26 px) like the OG's
          // rounded squares, not the previous 16 px.
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 88,
            ),
            children: tileLists.asMap().entries.map((entry) {
              final index = entry.key;
              final list = entry.value;
              final color =
                  _reminderListColors[index % _reminderListColors.length];
              return Material(
                key: ValueKey('tile-${list.entityId}'),
                color: color,
                borderRadius: BorderRadius.circular(26),
                child: InkWell(
                  borderRadius: BorderRadius.circular(26),
                  onTap: () => openList(list),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.checklist,
                              color: Colors.white,
                              size: 20,
                            ),
                            const Spacer(),
                            Text(
                              '${countFor(list)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          list.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          // Subsequent lists (5th onwards) as plain rows,
          // like the OG's Wellness / Shop rows: coloured
          // circle icon, name, count on the right. Colour
          // follows overall list order, so a list's colour
          // is stable whether it is a tile or a row.
          if (rowLists.isNotEmpty) const SizedBox(height: 16),
        ...rowLists.asMap().entries.map((entry) {
            final index = entry.key + 4;
            final list = entry.value;
            final color =
                _reminderListColors[index % _reminderListColors.length];
            return Material(
              key: ValueKey('row-${list.entityId}'),
              color: Colors.transparent,
              child: InkWell(
                onTap: () => openList(list),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.checklist,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          list.name,
                          style: TextStyle(color: onSurface, fontSize: 18),
                        ),
                      ),
                      Text(
                        '${countFor(list)}',
                        style: TextStyle(color: muted, fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          // Apple's "Add List" directly under the tiles /
          // rows, not pinned to the very bottom. Lists are
          // created in HA's own UI: tapping it shows short
          // steps, then HA in a modal to create the list.
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: Icon(Icons.add, color: onSurface),
              label: Text(
                'Add List',
                style: TextStyle(color: onSurface, fontSize: 18),
              ),
              onPressed: _showCreateListFlow,
            ),
          ),
        ],
      ),
    );
  }

  Widget _listBody(
    BuildContext context, {
    required TodoController controller,
    required List<TodoListEntity> lists,
    required TodoListEntity selected,
    required Color onSurface,
    required Color ground,
    required Color surface,
    required Color muted,
    required Color faint,
    required Color divider,
  }) {
  final items = controller.selectedItems;
  // List colour, by list order, used only for the
  // checkbox accent (the list view itself is plain).
  final listIndex = lists.indexOf(selected);
  final listColor =
      _reminderListColors[listIndex < 0
          ? 0
          : listIndex % _reminderListColors.length];
  // iPhone-inspired (iPhone, NOT HomeView): back arrow
  // top left, list name as the large title, plain rows
  // with a circle checkbox, name, and a secondary line
  // ONLY for data HA actually gives (due and/or
  // description). No #tags, no repeat rules — HA todo
  // items have neither, and iPhone's tags are not copied.
  // Kept, not dropped: checkbox toggle (strikethrough +
  // grey), delete control, Hide completed and Clear
  // completed in the 3-line menu at the top right.
  // Add is a floating + bottom right, like iPhone; the
  // text box appears only after tapping it.
  return Container(
    color: ground,
    child: Stack(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back, color: onSurface),
                    tooltip: 'Back to lists',
                    onPressed: () => _update(() => _showOverview = true),
                  ),
                  Expanded(
                    child: Text(
                      selected.name,
                      style: TextStyle(
                        color: onSurface,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  // Right-hand 3-line menu: Hide completed
                  // and Clear completed live here, not as
                  // big controls in the list.
                  PopupMenuButton<String>(
                    icon: Icon(Icons.menu, color: onSurface),
                    tooltip: 'List options',
                    // Follows the app theme (Roadmap 6):
                    // palette surface and text, never
                    // forced light. Both rows are built
                    // the same way — a fixed-width check
                    // slot, then the text — so the two
                    // texts line up.
                    color: surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onSelected: (value) {
                      if (value == 'hide') {
                        controller.setHideCompleted(
                          !controller.hideCompleted,
                        );
                      } else if (value == 'clear') {
                        controller.removeCompleted();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'hide',
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              child: controller.hideCompleted
                                  ? Icon(
                                      Icons.check,
                                      size: 20,
                                      color: onSurface,
                                    )
                                  : null,
                            ),
                            Text(
                              'Hide completed',
                              style: TextStyle(color: onSurface),
                            ),
                          ],
                        ),
                      ),
                      if (controller
                            .itemsFor(selected.entityId)
                            .any((item) => item.isCompleted) &&
                          controller.canDelete)
                        PopupMenuItem<String>(
                          value: 'clear',
                          child: Row(
                            children: [
                              SizedBox(width: 24),
                              Text(
                                'Clear completed',
                                style: TextStyle(color: onSurface),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'No reminders in this list',
                          style: TextStyle(color: muted, fontSize: 18),
                        ),
                      )
                    : ListView(
                        padding: EdgeInsets.only(
                          bottom: _showAddItemField ? 0 : 88,
                        ),
                        children: items.map((item) {
                          final secondary = <String>[];
                          if (item.description != null &&
                              item.description!.isNotEmpty) {
                            secondary.add(item.description!);
                          }
                          if (item.due != null) {
                            secondary.add('Due ${item.due}');
                          }
                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Checkbox(
                                      shape: const CircleBorder(),
                                      activeColor: listColor,
                                      checkColor: Colors.white,
                                      side: BorderSide(color: faint),
                                      value: item.isCompleted,
                                      onChanged: item.uid.isEmpty
                                          ? null
                                          : (_) =>
                                                controller.toggleItem(item),
                                    ),
                                    const SizedBox(width: 8),
                                    // Tapping the name opens
                                    // the native edit sheet
                                    // (rename, due date,
                                    // description) when the
                                    // list supports editing.
                                    Expanded(
                                      child: GestureDetector(
                                        onTap:
                                            controller.canEdit &&
                                                item.uid.isNotEmpty
                                            ? () => _editItem(item)
                                            : null,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.summary,
                                              style: TextStyle(
                                                color: item.isCompleted
                                                    ? muted
                                                    : onSurface,
                                                fontSize: 20,
                                                decoration: item.isCompleted
                                                    ? TextDecoration
                                                        .lineThrough
                                                    : null,
                                                decorationColor: muted,
                                                decorationThickness: 2,
                                              ),
                                            ),
                                            if (secondary.isNotEmpty)
                                              Text(
                                                secondary.join(' · '),
                                                style: TextStyle(
                                                  color: muted,
                                                  fontSize: 16,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (item.uid.isNotEmpty &&
                                        controller.canDelete)
                                      IconButton(
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: faint,
                                        ),
                                        tooltip: 'Remove',
                                        onPressed: () =>
                                            controller.removeItem(item),
                                      ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: divider),
                            ],
                          );
                        }).toList(),
                      ),
              ),
              if (_showAddItemField)
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _addController,
                            autofocus: true,
                            style: TextStyle(color: onSurface),
                            decoration: InputDecoration(
                              border: OutlineInputBorder(),
                              hintText: 'Add a reminder',
                              hintStyle: TextStyle(color: faint),
                            ),
                            onSubmitted: (_) => _add(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: onSurface,
                            foregroundColor: surface,
                          ),
                          onPressed: _add,
                          child: const Text('Add'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _addController.clear();
                            _addDescriptionController.clear();
                            _update(() {
                              _showAddItemField = false;
                              _addDueDate = null;
                            });
                          },
                          child: Text(
                            'Cancel',
                            style: TextStyle(color: onSurface),
                          ),
                        ),
                      ],
                    ),
                    // Optional due date and description, only
                    // when this list supports them in HA.
                    if (controller.canSetDueDate ||
                        controller.canSetDescription)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            if (controller.canSetDueDate)
                              TextButton.icon(
                                icon: Icon(
                                  Icons.calendar_today,
                                  size: 18,
                                  color: onSurface,
                                ),
                                label: Text(
                                  _addDueDate == null
                                      ? 'Due date'
                                      : _formatDate(_addDueDate!),
                                  style: TextStyle(color: onSurface),
                                ),
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate:
                                        _addDueDate ?? DateTime.now(),
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100),
                                  );
                                  if (picked != null) {
                                    _update(() => _addDueDate = picked);
                                  }
                                },
                              ),
                            if (_addDueDate != null)
                              IconButton(
                                icon: Icon(
                                  Icons.clear,
                                  size: 18,
                                  color: muted,
                                ),
                                tooltip: 'No due date',
                                onPressed: () =>
                                    _update(() => _addDueDate = null),
                              ),
                            if (controller.canSetDescription)
                              Expanded(
                                child: TextField(
                                  controller: _addDescriptionController,
                                  style: TextStyle(color: onSurface),
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(),
                                    hintText: 'Description',
                                    hintStyle: TextStyle(color: faint),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        if (!_showAddItemField)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              backgroundColor: onSurface,
              foregroundColor: surface,
              tooltip: 'New Reminder',
              onPressed: () => _update(() => _showAddItemField = true),
              child: const Icon(Icons.add),
            ),
          ),
      ],
    ),
  );
  }
}
