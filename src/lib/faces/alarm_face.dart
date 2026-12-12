import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/alarm_controller.dart';
import '../services/alarm_data.dart';
import '../services/alarm_schedule.dart';
import '../services/app_theme.dart';
import '../widgets/app_back_gestures.dart';
import '../widgets/complication_tile.dart';

class AlarmView extends StatefulWidget {
  const AlarmView({super.key, required this.controller, this.onBack});

  final AlarmController controller;

  /// Back to the Apps Drawer. Null hides the header back button (the alarm
  /// face glance never shows it).
  final VoidCallback? onBack;

  @override
  State<AlarmView> createState() => _AlarmViewState();
}

class _AlarmViewState extends State<AlarmView> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    // 30 seconds: the active alarm is picked up within half
    // a minute of its minute starting.
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void didUpdateWidget(covariant AlarmView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _showAlarmSheet({Alarm? alarm}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.ofContext(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => _AlarmEditSheet(
        alarm: alarm,
        onSave: (timeMinutes, label) {
          if (alarm == null) {
            widget.controller.addAlarm(
              timeMinutes: timeMinutes,
              label: label,
            );
          } else {
            widget.controller.updateAlarm(
              alarm.id,
              timeMinutes: timeMinutes,
              label: label,
            );
          }
        },
        onDelete: alarm == null
            ? null
            : () => widget.controller.removeAlarm(alarm.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Roadmap 6: ground and text follow the palette (light
    // ground + dark-slate text in Light mode, dark ground +
    // near-white text in Dark mode) — no mixed states. The
    // Switch, FilledButton and 'Remove' text stay theme-driven:
    // their accent is the palette primary in both modes.
    final palette = AppPalette.ofContext(context);
    final active = widget.controller.activeAlarmAt(_now);
    if (active != null) return _alert(context, theme, active);
    final alarms = widget.controller.alarms;
    return Container(
      color: palette.ground,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (widget.onBack != null)
                    AppBackButton(
                      onBack: widget.onBack!,
                      color: palette.text,
                    ),
                  Text(
                    'Alarms',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: palette.text,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const ValueKey('alarms-add'),
                    icon: const Icon(Icons.add),
                    color: palette.text,
                    tooltip: 'Add alarm',
                    onPressed: () => _showAlarmSheet(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: alarms.isEmpty
                    ? Center(
                        child: Text(
                          'No alarms yet.',
                          style: TextStyle(color: palette.secondary),
                        ),
                      )
                    : ListView(
                        children: alarms.map((alarm) {
                          return InkWell(
                            onTap: () => _showAlarmSheet(alarm: alarm),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          formatAlarmTime(alarm.timeMinutes),
                                          style: TextStyle(
                                            fontSize: 32,
                                            color: palette.text,
                                          ),
                                        ),
                                        if (alarm.label.isNotEmpty)
                                          Text(
                                            alarm.label,
                                            style: TextStyle(
                                              color: palette.secondary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: alarm.enabled,
                                    onChanged: (value) => widget.controller
                                      .toggleAlarm(alarm.id, value),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The firing alarm, as the whole face — not an overlay.
  /// Big time and label, Snooze (9 minutes) and Dismiss.
  Widget _alert(BuildContext context, ThemeData theme, Alarm alarm) {
    final palette = AppPalette.ofContext(context);
    return Container(
      color: palette.ground,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  alarm.label.isEmpty ? 'Alarm' : alarm.label,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: palette.text,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  formatAlarmTime(alarm.timeMinutes),
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 48),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      // Act on the minute the alert shows, not a
                      // fresh clock read: _now can lag real time
                      // by up to 30 seconds, and a Dismiss at the
                      // minute boundary must still land.
                      onPressed: () => widget.controller.snoozeActive(_now),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        child: Text('Snooze', style: TextStyle(fontSize: 20)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    FilledButton(
                      onPressed: () => widget.controller.dismissActive(_now),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        child:
                            Text('Dismiss', style: TextStyle(fontSize: 20)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Add/edit alarm sheet: an Apple-style time picker wheel
/// (hour / minute / AM-PM) plus a label, Save, and — for an
/// existing alarm — Delete. No typed hour/minute boxes.
class _AlarmEditSheet extends StatefulWidget {
  const _AlarmEditSheet({
    required this.alarm,
    required this.onSave,
    required this.onDelete,
  });

  /// Null when adding a new alarm.
  final Alarm? alarm;

  /// Called with the picked minute of day and label.
  final void Function(int timeMinutes, String label) onSave;

  /// Called to delete the alarm. Null when adding.
  final VoidCallback? onDelete;

  @override
  State<_AlarmEditSheet> createState() => _AlarmEditSheetState();
}

class _AlarmEditSheetState extends State<_AlarmEditSheet> {
  late DateTime _picked;
  late final TextEditingController _labelController;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final alarm = widget.alarm;
    _picked = alarm == null
        ? DateTime(now.year, now.month, now.day, now.hour, now.minute)
        : DateTime(
            now.year,
            now.month,
            now.day,
            alarm.timeMinutes ~/ 60,
            alarm.timeMinutes % 60,
          );
    _labelController = TextEditingController(text: alarm?.label ?? '');
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.alarm == null ? 'Add alarm' : 'Edit alarm',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: palette.text,
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 216,
            child: CupertinoTheme(
              data: CupertinoThemeData(brightness: palette.brightness),
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: false,
                initialDateTime: _picked,
                onDateTimeChanged: (value) => _picked = value,
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('alarm-label'),
            controller: _labelController,
            style: TextStyle(color: palette.text),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: 'Label (optional)',
              hintStyle: TextStyle(color: palette.secondary),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const Spacer(),
              if (widget.onDelete != null)
                TextButton(
                  onPressed: () {
                    widget.onDelete!();
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Delete alarm',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  widget.onSave(
                    _picked.hour * 60 + _picked.minute,
                    _labelController.text.trim(),
                  );
                  Navigator.of(context).pop();
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Alarms face, Glance: the firing alarm only when
/// one is firing, else the NEXT alarm (time + label + today/
/// tomorrow) — never the full list, never the add form.
/// Tapping opens the Alarms app, where alarms are set, edited,
/// and dismissed. With no alarms at all the glance shows a
/// quiet state and no tap — never a dead tap.
///
/// KNOWN GAP, kept: no HA script trigger is wired — the alarm
/// lives on the kiosk and never calls HA services.
class AlarmFaceView extends StatefulWidget {
  const AlarmFaceView({
    super.key,
    required this.controller,
    this.onOpenApp,
  });

  final AlarmController controller;
  final void Function()? onOpenApp;

  @override
  State<AlarmFaceView> createState() => _AlarmFaceViewState();
}

class _AlarmFaceViewState extends State<AlarmFaceView> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Roadmap 6: same palette ground/text as the app — the
    // glance and the app never mix modes.
    final palette = AppPalette.ofContext(context);
    final active = widget.controller.activeAlarmAt(_now);
    if (active != null) {
      final alert = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            active.label.isEmpty ? 'Alarm' : active.label,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: palette.text,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            formatAlarmTime(active.timeMinutes),
            style: theme.textTheme.displaySmall?.copyWith(
              color: palette.text,
            ),
          ),
        ],
      );
      final onOpenApp = widget.onOpenApp;
      return Container(
        color: palette.ground,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: onOpenApp == null
                ? alert
                : ComplicationTile(onTap: onOpenApp, child: alert),
          ),
        ),
      );
    }
    // Quiet state: the next alarm to fire, not an empty screen.
    Alarm? next;
    DateTime? nextFire;
    for (final alarm in widget.controller.alarms) {
      if (!alarm.enabled) continue;
      final fire = nextAlarmFireTime(alarm.timeMinutes, _now);
      if (nextFire == null || fire.isBefore(nextFire)) {
        next = alarm;
        nextFire = fire;
      }
    }
    final nextAlarm = next;
    final nextFireTime = nextFire;
    final Widget content;
    if (nextAlarm == null || nextFireTime == null) {
      content = Text(
        'No alarms',
        style: TextStyle(fontSize: 20, color: palette.secondary),
      );
    } else {
      final dayLabel = nextFireTime.day == _now.day &&
              nextFireTime.month == _now.month &&
              nextFireTime.year == _now.year
          ? 'Today'
          : 'Tomorrow';
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatAlarmTime(nextAlarm.timeMinutes),
            style: theme.textTheme.displaySmall?.copyWith(
              color: palette.text,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            nextAlarm.label.isEmpty ? dayLabel : nextAlarm.label,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: palette.text,
            ),
            textAlign: TextAlign.center,
          ),
          if (nextAlarm.label.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              dayLabel,
              style: TextStyle(color: palette.secondary),
            ),
          ],
        ],
      );
    }
    final onOpenApp = widget.onOpenApp;
    return Container(
      color: palette.ground,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: onOpenApp == null || nextAlarm == null
              ? content
              : ComplicationTile(onTap: onOpenApp, child: content),
        ),
      ),
    );
  }
}
