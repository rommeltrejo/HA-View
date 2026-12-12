import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'settings_store.dart';

/// Owns the app theme: the manual mode, the HA-sync switch, and the
/// last mode reported by Home Assistant. Notifies listeners (the
/// MaterialApp) whenever the resolved theme changes.
///
/// The manual mode is the app's theme: Dark and Light apply as
/// picked, at startup and after, and the HA read never overrides
/// them (see resolveThemeMode). Push direction is one-way and
/// user-initiated only: `setMode` (and turning sync on with a
/// manual mode) calls `onManualModeChanged`, which the HA face
/// wires to the WebView push. `setHaDarkMode` — the HA read —
/// only feeds the Settings display and never pushes back, so
/// there is no loop.
class ThemeController extends ChangeNotifier {
  ThemeController({
    required this.settings,
    this.onManualModeChanged,
  });

  final SettingsStore settings;

  /// Called when the user changes the manual mode while sync is on,
  /// or turns sync on with a manual mode. The HA face implements it
  /// by evaluating the `frontend.set_theme` JS in the WebView.
  void Function(AppThemeMode mode)? onManualModeChanged;

  AppThemeMode mode = AppThemeMode.automatic;
  bool syncWithHa = true;
  bool? haDarkMode;

  ThemeMode get resolved => resolveThemeMode(
        mode: mode,
        syncWithHa: syncWithHa,
        haDarkMode: haDarkMode,
      );

  Future<void> load() async {
    mode = await settings.getThemeMode();
    syncWithHa = await settings.getThemeSync();
    notifyListeners();
  }

  Future<void> setMode(AppThemeMode next) async {
    if (next == mode) return;
    mode = next;
    await settings.setThemeMode(next);
    // The manual choice is the resolved theme by itself (see
    // resolveThemeMode), so it applies immediately — no
    // optimistic HA-mode seeding needed, and no HA report can
    // flip it back.
    notifyListeners();
    if (syncWithHa && next != AppThemeMode.automatic) {
      onManualModeChanged?.call(next);
    }
  }

  Future<void> setSync(bool next) async {
    if (next == syncWithHa) return;
    syncWithHa = next;
    await settings.setThemeSync(next);
    notifyListeners();
    if (next && mode != AppThemeMode.automatic) {
      onManualModeChanged?.call(mode);
    }
  }

  void setHaDarkMode(bool? next) {
    if (next == haDarkMode) return;
    haDarkMode = next;
    notifyListeners();
  }
}
