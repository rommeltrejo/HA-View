import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/home_modular_controller.dart';
import '../services/home_modular_data.dart';
import 'home_modular_app.dart';
import 'home_modular_shared.dart';

/// Home face favourites .
///
/// With no explicit selection ([selectedIds] null or empty) the
/// default applies, so a fresh install works with no config: the
/// climate tile when one exists, then the first accessories in
/// snapshot (adapter) order, capped at 4 tiles total — so with a
/// thermostat the face shows 3 accessories, without one it
/// shows 4.
///
/// With an explicit selection (entity ids picked in Settings,
/// in pick order, stored in SettingsStore.homeFavourites) the
/// face shows exactly those, in that order, still capped at 4
/// tiles total: the climate tile only when its id is selected,
/// then the selected accessories in pick order. Ids that no
/// longer exist in the snapshot are dropped, never invented.
/// Scenes, covers, and the camera tile live only in the Home
/// app, never on the face.
({bool climate, List<AccessoryEntity> accessories}) modularFavourites(
  ModularSnapshot snapshot, {
  List<String>? selectedIds,
}) {
  const cap = 4;
  if (selectedIds == null || selectedIds.isEmpty) {
    final includeClimate = snapshot.climate != null;
    final accessoryCount = includeClimate ? cap - 1 : cap;
    return (
      climate: includeClimate,
      accessories: snapshot.accessories.take(accessoryCount).toList(),
    );
  }
  final selected = selectedIds.toSet();
  final includeClimate =
      snapshot.climate != null &&
      selected.contains(snapshot.climate!.entityId);
  final accessoryBudget = includeClimate ? cap - 1 : cap;
  final byId = {
    for (final accessory in snapshot.accessories) accessory.entityId: accessory,
  };
  final accessories = <AccessoryEntity>[];
  for (final id in selectedIds) {
    if (accessories.length >= accessoryBudget) break;
    final accessory = byId[id];
    if (accessory != null) accessories.add(accessory);
  }
  return (climate: includeClimate, accessories: accessories);
}

/// Home face, Glance: favourites only, large tiles.
/// The full controls/scenes/covers grid is the Home app
/// ([HomeModularView]); this face shows only [modularFavourites]
/// plus, when [onOpenApp] is set, an "Open Home app" button —
/// the tiles themselves stay controls (thermostat steppers,
/// accessory toggles), so the button is the tap to the app.
class HomeModularFaceView extends StatefulWidget {
  const HomeModularFaceView({
    super.key,
    required this.controller,
    this.onOpenApp,
  });

  final HomeModularController controller;
  final void Function()? onOpenApp;

  @override
  State<HomeModularFaceView> createState() => _HomeModularFaceViewState();
}

class _HomeModularFaceViewState extends State<HomeModularFaceView> {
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
    final snapshot = widget.controller.snapshot;
    final palette = AppPalette.ofContext(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final favourites = modularFavourites(
      snapshot,
      selectedIds: widget.controller.favouriteIds,
    );
    final onOpenApp = widget.onOpenApp;
    return Container(
      // Fill the screen (see home_modular_app.dart): a
      // content-height container lets the HA dashboard behind
      // the shell show through below the tiles.
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [
                  Color(0xFF123F38),
                  Color(0xFF0B2925),
                  Color(0xFF071A17),
                ]
              : const [
                  Color(0xFFEEF2F0),
                  Color(0xFFDDE7E4),
                  Color(0xFFD2DEDB),
                ],
        ),
      ),
      child: SafeArea(
        child: widget.controller.everLoaded
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Home',
                            style: TextStyle(
                              color: palette.text,
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (onOpenApp != null)
                          TextButton(
                            onPressed: onOpenApp,
                            child: const Text('Open Home app'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (favourites.climate)
                      ThermostatTile(
                        climate: snapshot.climate,
                        controller: widget.controller,
                      ),
                    for (final accessory in favourites.accessories) ...[
                      const SizedBox(height: 12),
                      AccessoryTile(
                        accessory: accessory,
                        onTap: () => widget.controller
                          .toggleAccessory(accessory),
                      ),
                    ],
                    if (!favourites.climate &&
                        favourites.accessories.isEmpty)
                      Text(
                        'No favourites yet',
                        style: TextStyle(color: palette.secondary),
                      ),
                  ],
                ),
              )
            : Center(
                child: Text(
                  'Loading…',
                  style: TextStyle(color: palette.secondary, fontSize: 18),
                ),
              ),
      ),
    );
  }
}
