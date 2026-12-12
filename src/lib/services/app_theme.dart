import 'package:flutter/material.dart';

/// The app's own theme choice, mirroring the old desktop/Android lever:
/// Automatic follows the platform, Dark and Light are manual.
/// Defaults to Automatic, matching the old Android setup defaults.
enum AppThemeMode { automatic, dark, light }

extension AppThemeModeStorage on AppThemeMode {
  static AppThemeMode fromString(String? value) {
    switch (value) {
      case 'dark':
        return AppThemeMode.dark;
      case 'light':
        return AppThemeMode.light;
      case 'automatic':
      default:
        return AppThemeMode.automatic;
    }
  }
}

/// The shared light/dark palettes (Roadmap 6): the single source
/// of truth for every surface's colours, so a surface is fully
/// light or fully dark — never mixed. Light ground is near-white
/// with dark-slate text (the slate the Apps Drawer already uses);
/// dark ground is near-black with near-white text. Accent is HA
/// blue in light, a lighter blue in dark so it stays readable.
///
/// Surfaces use these colours directly (`AppPalette.ofContext`)
/// or through the [ThemeData] built from them ([themeData]);
/// nothing hardcodes its own light/dark ground any more.
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.ground,
    required this.surface,
    required this.text,
    required this.secondary,
    required this.divider,
    required this.primary,
  });

  final Brightness brightness;

  /// The screen's ground: scaffold background, face background.
  final Color ground;

  /// Cards, sheets, dialogs, menus: the raised surface.
  final Color surface;

  /// Primary text on ground and surface.
  final Color text;

  /// Secondary text: subtitles, hints, captions.
  final Color secondary;

  /// Hairlines between rows.
  final Color divider;

  /// Accent: switches, segmented buttons, selection.
  final Color primary;

  static const light = AppPalette(
    brightness: Brightness.light,
    ground: Color(0xFFFAFAFA),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF1F2937),
    secondary: Color(0xFF6B7280),
    divider: Color(0xFFE5E7EB),
    primary: Color(0xFF1565C0),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    ground: Color(0xFF121212),
    surface: Color(0xFF1E1E1E),
    text: Color(0xFFF5F5F5),
    secondary: Color(0xFF9CA3AF),
    divider: Color(0xFF2E2E2E),
    primary: Color(0xFF90CAF9),
  );

  static AppPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static AppPalette ofContext(BuildContext context) =>
      of(Theme.of(context).brightness);

  /// The app's [ThemeData] for this palette: the colour scheme
  /// and the scaffold ground come from here, so every
  /// Theme-driven widget (Settings rows, switches, dialogs,
  /// menus, text fields) is fully one mode.
  ThemeData get themeData {
    final scheme = brightness == Brightness.dark
        ? ColorScheme.dark(
            primary: primary,
            surface: surface,
            onSurface: text,
          )
        : ColorScheme.light(
            primary: primary,
            surface: surface,
            onSurface: text,
          );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: ground,
      dividerColor: divider,
    );
  }
}

/// Resolves the effective Flutter theme mode.
///
/// A manual Dark or Light choice always wins: it is the theme
/// the user picked and the app remembered, so it applies at
/// startup and stays applied. Home Assistant's reported mode
/// never overrides it — HA can report Light (a per-user
/// profile theme) while the user picked Dark here, and
/// letting that report win made the remembered Dark show as
/// selected in Settings while the app stayed Light until the
/// user toggled Light then Dark by hand (reported on Windows,
/// 2026-12-05). HA sync still pushes the manual choice to
/// Home Assistant; the HA read only feeds the "Home
/// Assistant theme" line in Settings.
///
/// Automatic always follows the platform, even when HA sync
/// is on (the earlier deliberate break from the desktop rule:
/// with sync on by default, Automatic never changed anything).
/// The settings subtitle promises "Automatic follows the
/// device", so Automatic must do that.
///
/// [syncWithHa] and [haDarkMode] stay in the signature so the
/// controller passes its full state, but neither changes the
/// resolution any more.
ThemeMode resolveThemeMode({
  required AppThemeMode mode,
  required bool syncWithHa,
  bool? haDarkMode,
}) {
  switch (mode) {
    case AppThemeMode.dark:
      return ThemeMode.dark;
    case AppThemeMode.light:
      return ThemeMode.light;
    case AppThemeMode.automatic:
      return ThemeMode.system;
  }
}
