import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/face_controller.dart';
import '../services/home_modular_controller.dart';
import '../services/settings_store.dart';
import 'setup_screen.dart';

/// First-run wizard : login, pick faces, pick
/// favourites, done. Everything else stays on defaults.
///
/// No new persisted schema: login reuses the existing setup
/// storage (the HA address, probe-validated by [SetupScreen]),
/// face picks reuse the existing hiddenFaces storage (via
/// [FaceController.toggleHidden], which saves immediately),
/// and favourites are held on [HomeModularController] and
/// reported through [onFavouritesChanged] so the parent can
/// save them in the existing homeFavourites key (the one new
/// key) — the wizard itself writes no new key.
///
/// Flow: step 0 is the login screen. On save, the parent is
/// told the address ([onUrlSaved]) so the HA app can mount and
/// its adapters can start, and the wizard advances to faces.
/// Faces and favourites are both skippable, and Skip/Done both
/// end at [onDone] — the wizard shows once, on a fresh install;
/// after that, Settings covers the same picks. If no Home
/// devices have arrived yet at the favourites step, that step
/// says so and Done keeps the default favourites (climate +
/// first accessories), which work with no config.
///
/// [initialStep] is 0 in the app. It exists so the faces and
/// favourites steps can be driven on their own (the login step
/// needs a probe, like setup itself); the app never passes it.
class FirstRunWizard extends StatefulWidget {
  const FirstRunWizard({
    super.key,
    required this.settings,
    required this.faceController,
    required this.homeModularController,
    required this.onUrlSaved,
    required this.onDone,
    this.onFavouritesChanged,
    this.initialStep = 0,
  });

  final SettingsStore settings;
  final FaceController faceController;
  final HomeModularController homeModularController;

  /// The saved HA address, so the parent can mount the HA app.
  final void Function(String url) onUrlSaved;

  /// Wizard finished (Done or Skip on any step).
  final void Function() onDone;

  /// Favourites as picked, in pick order, after each toggle,
  /// so the parent can persist them. Null means "controller
  /// only" (the parent persists on Done instead).
  final void Function(List<String> ids)? onFavouritesChanged;

  final int initialStep;

  @override
  State<FirstRunWizard> createState() => _FirstRunWizardState();
}

class _FirstRunWizardState extends State<FirstRunWizard> {
  late int _step;
  late TextEditingController _favouritesSearch;

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep.clamp(0, 2);
    _favouritesSearch = TextEditingController();
    widget.faceController.addListener(_refresh);
    widget.homeModularController.addListener(_refresh);
  }

  @override
  void dispose() {
    _favouritesSearch.dispose();
    widget.faceController.removeListener(_refresh);
    widget.homeModularController.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _next() => setState(() => _step = (_step + 1).clamp(0, 2));

  @override
  Widget build(BuildContext context) {
    if (_step == 0) {
      return SetupScreen(
        settings: widget.settings,
        onSaved: (url) {
          widget.onUrlSaved(url);
          _next();
        },
      );
    }
    // Roadmap 6: steps 2–3 follow the palette (the login step is
    // the Setup screen, themed there). Header in palette text,
    // body copy and subtitles in palette secondary, Scaffold
    // ground from the palette — fully light or fully dark.
    final palette = AppPalette.ofContext(context);
    return Scaffold(
      backgroundColor: palette.ground,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                _step == 1 ? 'Step 2 of 3 — Pick faces' : 'Step 3 of 3 — Pick favourites',
                style: TextStyle(
                  color: palette.text,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (_step == 1) ...[
                Text(
                  'Choose which faces show in Home. You can '
                  'change this later in Settings.',
                  style: TextStyle(color: palette.secondary),
                ),
                const SizedBox(height: 16),
                for (final face in widget.faceController.orderedIdleFaces)
                  ListTile(
                    title: Text(
                      face.title,
                      style: TextStyle(color: palette.text),
                    ),
                    subtitle: Text(
                      widget.faceController.hidden.contains(face.id)
                          ? 'Hidden from Home'
                          : !widget.faceController.isAvailable(face.id)
                              ? 'No matching devices yet'
                              : 'Shown in Home',
                      style: TextStyle(color: palette.secondary),
                    ),
                    trailing: Switch(
                      key: ValueKey('wizard-face-show-${face.id}'),
                      value: !widget.faceController.hidden.contains(face.id),
                      onChanged: (shown) async {
                        await widget.faceController.toggleHidden(face.id);
                      },
                    ),
                  ),
              ] else ...[
                Text(
                  'Pick up to 4 favourites for the Home face. '
                  'Nothing picked means the default: the '
                  'thermostat, then the first accessories.',
                  style: TextStyle(color: palette.secondary),
                ),
                const SizedBox(height: 16),
                if (!widget.homeModularController.everLoaded ||
                    (widget.homeModularController.climate == null &&
                        widget.homeModularController.accessories.isEmpty))
                  ListTile(
                    title: Text(
                      'No Home devices yet',
                      style: TextStyle(color: palette.text),
                    ),
                    subtitle: Text(
                      'Favourites use the default until devices appear.',
                      style: TextStyle(color: palette.secondary),
                    ),
                  )
                else ...[
                  TextField(
                    key: const ValueKey('wizard-favourites-search'),
                    controller: _favouritesSearch,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Search favourites',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 8),
                ..._candidates().map((candidate) {
                    final picked = widget.homeModularController.favouriteIds
                      .contains(candidate.$1);
                    final atCap =
                        widget.homeModularController.favouriteIds.length >=
                            4 &&
                        !picked;
                    return CheckboxListTile(
                      title: Text(
                        candidate.$2,
                        style: TextStyle(color: palette.text),
                      ),
                      subtitle: Text(
                        candidate.$1,
                        style: TextStyle(color: palette.secondary),
                      ),
                      value: picked,
                      onChanged: atCap
                          ? null
                          : (checked) {
                              final next = List<String>.of(
                                widget.homeModularController.favouriteIds,
                              );
                              if (checked == true) {
                                next.add(candidate.$1);
                              } else {
                                next.remove(candidate.$1);
                              }
                              widget.homeModularController.setFavouriteIds(
                                next,
                              );
                              widget.onFavouritesChanged?.call(next);
                            },
                    );
                  }),
                ],
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  TextButton(
                    onPressed: widget.onDone,
                    child: const Text('Skip'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _step == 1 ? _next : widget.onDone,
                    child: Text(_step == 1 ? 'Next' : 'Done'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<(String, String)> _candidates() {
    final controller = widget.homeModularController;
    final query = _favouritesSearch.text.trim().toLowerCase();
    bool matches(String name, String id) =>
        query.isEmpty ||
        name.toLowerCase().contains(query) ||
        id.toLowerCase().contains(query);
    final candidates = <(String, String)>[];
    final climate = controller.climate;
    if (climate != null && matches(climate.name, climate.entityId)) {
      candidates.add((climate.entityId, climate.name));
    }
    for (final accessory in controller.accessories) {
      if (matches(accessory.name, accessory.entityId)) {
        candidates.add((accessory.entityId, accessory.name));
      }
    }
    return candidates;
  }
}
