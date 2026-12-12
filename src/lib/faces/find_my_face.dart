import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/find_my_controller.dart';
import '../services/find_my_data.dart';
import '../widgets/app_back_gestures.dart';

class FindMyView extends StatefulWidget {
  const FindMyView({super.key, required this.controller, this.onBack});

  final FindMyController controller;

  /// Back to the Apps Drawer. Null hides the header back button.
  final VoidCallback? onBack;

  @override
  State<FindMyView> createState() => _FindMyViewState();
}

class _FindMyViewState extends State<FindMyView> {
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
    final palette = AppPalette.ofContext(context);
    final background = palette.ground;
    final fg = palette.text;
    final fgDim = palette.secondary;
    final people = widget.controller.people;
    if (people.isEmpty) {
      final empty = Container(
        color: background,
        child: Center(
          child: Text(
            'No people found',
            style: TextStyle(color: fg, fontSize: 20),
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
            child: AppBackButton(onBack: widget.onBack!, color: fg),
          ),
        ],
      );
    }
    return Container(
      color: background,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (widget.onBack != null)
                AppBackButton(onBack: widget.onBack!, color: fg),
              Text(
                'Find My',
                style: TextStyle(
                  color: fg,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              itemCount: people.length,
              separatorBuilder: (context, index) =>
                  Divider(color: palette.divider),
              itemBuilder: (context, index) {
                final person = people[index];
                final details = <String>[findMyStateLabel(person.state)];
                if (person.battery != null) {
                  details.add('${person.battery!.round()}% battery');
                }
                if (person.lastSeen != null) {
                  details.add('Last seen ${_formatLocal(person.lastSeen!)}');
                }
                return ListTile(
                  leading: Icon(Icons.person, color: fgDim),
                  title: Text(
                    person.name,
                    style: TextStyle(color: fg, fontSize: 20),
                  ),
                  subtitle: Text(
                    details.join('  ·  '),
                    style: TextStyle(color: fgDim),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Local date/time as HA reported it, in the device's own local
  /// time — no timezone is invented or converted beyond toLocal().
  String _formatLocal(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }
}
