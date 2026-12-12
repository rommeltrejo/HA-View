import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/theme_controller.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('a manual Dark or Light choice wins over the HA report', () {
    // The reported bug (Windows, 2026-12-05): Dark was
    // remembered and shown selected in Settings, but HA
    // reported Light and the app stayed Light until the user
    // toggled Light then Dark by hand. The manual pick is
    // the app's theme; HA sync pushes it to HA, the HA read
    // never overrides it.
    expect(
      resolveThemeMode(
        mode: AppThemeMode.light,
        syncWithHa: true,
        haDarkMode: true,
      ),
      ThemeMode.light,
    );
    expect(
      resolveThemeMode(
        mode: AppThemeMode.dark,
        syncWithHa: true,
        haDarkMode: false,
      ),
      ThemeMode.dark,
    );
  });

  test('remembered Dark applies at startup, HA Light report or not',
      () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    await settings.setThemeMode(AppThemeMode.dark);
    await settings.setThemeSync(true);
    final controller = ThemeController(settings: settings);
    await controller.load();
    expect(controller.mode, AppThemeMode.dark);
    expect(controller.resolved, ThemeMode.dark);
    // HA comes up reporting Light (a per-user profile theme):
    // the remembered Dark stays applied.
    controller.setHaDarkMode(false);
    expect(controller.resolved, ThemeMode.dark);
    controller.dispose();
  });

  test('an unavailable HA mode falls through to the manual mode', () {
    expect(
      resolveThemeMode(
        mode: AppThemeMode.dark,
        syncWithHa: true,
        haDarkMode: null,
      ),
      ThemeMode.dark,
    );
    expect(
      resolveThemeMode(
        mode: AppThemeMode.automatic,
        syncWithHa: true,
        haDarkMode: null,
      ),
      ThemeMode.system,
    );
  });

  test('with sync off, HA mode is ignored', () {
    expect(
      resolveThemeMode(
        mode: AppThemeMode.light,
        syncWithHa: false,
        haDarkMode: true,
      ),
      ThemeMode.light,
    );
  });

  test('automatic follows the platform', () {
    expect(
      resolveThemeMode(
        mode: AppThemeMode.automatic,
        syncWithHa: false,
        haDarkMode: null,
      ),
      ThemeMode.system,
    );
  });

  test('automatic follows the platform even when HA sync is on', () {
    // The reported bug: with sync on by default, Automatic stayed
    // on the HA theme on both Windows and Android.
    expect(
      resolveThemeMode(
        mode: AppThemeMode.automatic,
        syncWithHa: true,
        haDarkMode: true,
      ),
      ThemeMode.system,
    );
    expect(
      resolveThemeMode(
        mode: AppThemeMode.automatic,
        syncWithHa: true,
        haDarkMode: false,
      ),
      ThemeMode.system,
    );
  });

  test('theme mode string round-trips, unknown falls back to automatic',
      () {
    expect(
      AppThemeModeStorage.fromString('dark'),
      AppThemeMode.dark,
    );
    expect(
      AppThemeModeStorage.fromString('light'),
      AppThemeMode.light,
    );
    expect(
      AppThemeModeStorage.fromString('automatic'),
      AppThemeMode.automatic,
    );
    expect(
      AppThemeModeStorage.fromString(null),
      AppThemeMode.automatic,
    );
    expect(
      AppThemeModeStorage.fromString('bogus'),
      AppThemeMode.automatic,
    );
  });

  group('Roadmap 6 shared palettes', () {
    test('light and dark differ on every colour', () {
      expect(AppPalette.light.brightness, Brightness.light);
      expect(AppPalette.dark.brightness, Brightness.dark);
      expect(AppPalette.light.ground, isNot(AppPalette.dark.ground));
      expect(AppPalette.light.surface, isNot(AppPalette.dark.surface));
      expect(AppPalette.light.text, isNot(AppPalette.dark.text));
      expect(AppPalette.light.secondary, isNot(AppPalette.dark.secondary));
      expect(AppPalette.light.divider, isNot(AppPalette.dark.divider));
      expect(AppPalette.light.primary, isNot(AppPalette.dark.primary));
    });

    test('of resolves per brightness', () {
      expect(AppPalette.of(Brightness.light), AppPalette.light);
      expect(AppPalette.of(Brightness.dark), AppPalette.dark);
    });

    test('themeData carries the palette, fully one mode', () {
      final lightData = AppPalette.light.themeData;
      expect(lightData.brightness, Brightness.light);
      expect(
        lightData.scaffoldBackgroundColor,
        AppPalette.light.ground,
      );
      expect(lightData.colorScheme.surface, AppPalette.light.surface);
      expect(lightData.colorScheme.onSurface, AppPalette.light.text);
      expect(lightData.colorScheme.primary, AppPalette.light.primary);
      final darkData = AppPalette.dark.themeData;
      expect(darkData.brightness, Brightness.dark);
      expect(
        darkData.scaffoldBackgroundColor,
        AppPalette.dark.ground,
      );
      expect(darkData.colorScheme.surface, AppPalette.dark.surface);
      expect(darkData.colorScheme.onSurface, AppPalette.dark.text);
      expect(darkData.colorScheme.primary, AppPalette.dark.primary);
    });
  });
}
