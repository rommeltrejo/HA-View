import 'package:flutter/material.dart';

import 'home_modular_data.dart';

/// Holds the latest Home Modular snapshot from the HA face WebView,
/// and the control callback the HA face wires to the WebView.
/// Notifies listeners (the Home Modular face and the availability
/// gating) on every snapshot.
///
/// Control is user-initiated only (tile taps, thermostat up/down).
/// Optimistic feedback: the local snapshot is updated immediately,
/// and the next poll reconciles it — mirroring the old face's
/// optimistic control handling.
class HomeModularController extends ChangeNotifier {
  /// Called when the user taps a tile control. The HA face implements
  /// it by evaluating the modular control JS in the WebView.
  void Function(ModularControl control)? onControl;

  ModularSnapshot _snapshot = ModularSnapshot.empty;

  ModularSnapshot get snapshot => _snapshot;

  /// Home favourites: ordered climate/accessory
  /// entity ids picked in Settings (or the first-run wizard),
  /// persisted by the parent in SettingsStore.homeFavourites.
  /// Empty means "no explicit favourites" — the face then uses
  /// its default (climate + first accessories), so a fresh
  /// install works with no config. The UI caps this at 4.
  List<String> _favouriteIds = [];

  List<String> get favouriteIds => List.unmodifiable(_favouriteIds);

  void setFavouriteIds(List<String> ids) {
    final next = <String>[];
    for (final id in ids) {
      if (!next.contains(id)) next.add(id);
    }
    if (next.length == _favouriteIds.length &&
        next.every(_favouriteIds.contains)) {
      return;
    }
    _favouriteIds = next;
    notifyListeners();
  }

  bool _everLoaded = false;

  /// True once HA has returned a snapshot, even an empty one:
  /// after that the face shows its greyed sections, not Loading.
  bool get everLoaded => _everLoaded;
  ClimateEntity? get climate => _snapshot.climate;
  List<AccessoryEntity> get accessories =>
      List.unmodifiable(_snapshot.accessories);
  CameraTileEntity? get camera => _snapshot.camera;
  List<SceneEntity> get scenes => List.unmodifiable(_snapshot.scenes);
  List<CoverEntity> get covers => List.unmodifiable(_snapshot.covers);
  bool get available => _snapshot.available;

  void setSnapshot(ModularSnapshot next) {
    _snapshot = next;
    _everLoaded = true;
    notifyListeners();
  }

  void toggleAccessory(AccessoryEntity accessory) {
    final control = toggleControl(accessory);
    if (control == null) return;
    final nextState = switch (accessory.domain) {
      'light' || 'fan' => accessory.state == 'on' ? 'off' : 'on',
      'lock' => accessory.state == 'locked' ? 'unlocked' : 'locked',
      _ => accessory.state,
    };
    _snapshot = ModularSnapshot(
      climate: _snapshot.climate,
      accessories: _snapshot.accessories
        .map(
            (item) => item.entityId == accessory.entityId
                ? item.copyWith(
                    state: nextState,
                    stateLabel: stateLabelFor(nextState),
                  )
                : item,
          )
        .toList(),
      camera: _snapshot.camera,
      scenes: _snapshot.scenes,
      covers: _snapshot.covers,
    );
    notifyListeners();
    onControl?.call(control);
  }

  void setTarget(ClimateEntity climate, double target) {
    final control = temperatureControl(climate, target);
    if (control == null) return;
    _snapshot = ModularSnapshot(
      climate: _snapshot.climate?.entityId == climate.entityId
          ? _snapshot.climate!.copyWith(targetTemperature: target)
          : _snapshot.climate,
      accessories: _snapshot.accessories,
      camera: _snapshot.camera,
      scenes: _snapshot.scenes,
      covers: _snapshot.covers,
    );
    notifyListeners();
    onControl?.call(control);
  }

  void activateScene(SceneEntity scene) {
    onControl?.call(sceneControl(scene));
  }

  void coverAction(CoverEntity cover, String service) {
    final nextState = switch (service) {
      'open_cover' => 'opening',
      'close_cover' => 'closing',
      'stop_cover' => cover.isOpen ? 'open' : 'closed',
      _ => cover.state,
    };
    _snapshot = ModularSnapshot(
      climate: _snapshot.climate,
      accessories: _snapshot.accessories,
      camera: _snapshot.camera,
      scenes: _snapshot.scenes,
      covers: _snapshot.covers
        .map(
            (item) => item.entityId == cover.entityId
                ? item.copyWith(state: nextState)
                : item,
          )
        .toList(),
    );
    notifyListeners();
    onControl?.call(coverControl(cover, service));
  }

  void toggleCover(CoverEntity cover) {
    coverAction(cover, cover.isClosed ? 'open_cover' : 'close_cover');
  }

  /// Steps the target up or down by the unit step, clamped. A step
  /// that lands on the current target (already at a limit) does
  /// nothing — no service call for a no-op.
  void stepTarget(ClimateEntity climate, {required bool up}) {
    final next = steppedTarget(climate, up: up);
    if (next == null || next == climate.targetTemperature) return;
    setTarget(climate, next);
  }
}
