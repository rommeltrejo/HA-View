import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/settings_screen.dart';
import 'package:ha_view/services/alarm_data.dart';
import 'package:ha_view/services/ambient_controller.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/settings_backup.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/theme_controller.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// (Long view) tests.
///
/// NOTE — Voice assist is NOT POSSIBLE yet, and
/// deliberately has NO test and NO code here (a fake passing
/// test for a feature that does not exist would be worse than
/// none). The specific reasons, recorded in the long-view
/// report, are:
/// 1. Voice input has no path in this codebase: Flutter has no
///    built-in speech recognition, no mic plugin or platform
///    channel exists here, and none can be verified across
///    Windows/Android/Linux/macOS from this VM (analyze +
///    tests only). On Android, OS speech recognition would
///    itself be a non-HA service, breaking the HA-only rule.
/// 2. HA exposes no Assist/LLM availability through the adapter
///    model this app uses (hass.states reads plus service/
///    WebSocket calls from the HA WebView). Assist pipeline
///    configuration is not an entity, so a drawer app could
///    not gate itself and would be a dead entry whenever
///    Assist is unconfigured — against the no-dead-entries
///    and no-broken-UI-promises rules.
/// 3. A typed conversation.process chat would not be voice.
///    Shipping it under a "Voice assist" name would be a fake
///    voice feature, so it was not built as a substitute.
/// Docs must not document a voice app as existing.

void main() {
  // ---- Ambient idle timing ----
  test('ambient: idle timing goes near, then far, then AOD', () {
    final ambient = AmbientController(
      initialActivity: DateTime(2026, 10, 29, 20, 0),
    );
    expect(
      ambient.modeAt(DateTime(2026, 10, 29, 20, 1)),
      AmbientMode.near,
    );
    expect(
      ambient.modeAt(DateTime(2026, 10, 29, 20, 2)),
      AmbientMode.far,
    );
    expect(
      ambient.modeAt(DateTime(2026, 10, 29, 20, 10)),
      AmbientMode.aod,
    );
    ambient.dispose();
  });

  // ---- Backup format (pure) ----
  test('backup format: unknown keys ignored, wrong types invalid', () {
    final plan = parseSettingsBackup(
      '{"version":1,"settings":{'
      '"themeMode":"dark",'
      '"timerDelaySeconds":"not-a-number",'
      '"futureKey":true}}',
    );
    expect(plan.malformed, isFalse);
    expect(plan.values, {'themeMode': 'dark'});
    expect(plan.invalidKeys, ['timerDelaySeconds']);
    expect(plan.unknownKeys, ['futureKey']);
    expect(
      parseSettingsBackup('not json').malformed,
      isTrue,
    );
    expect(
      parseSettingsBackup('{"version":99,"settings":{}}').malformed,
      isTrue,
    );
    expect(
      parseSettingsBackup('{"version":1}').malformed,
      isTrue,
    );
    // A JSON-string value that does not parse is invalid.
    final badJson = parseSettingsBackup(
      '{"version":1,"settings":{"faceSchedule":"{broken"}}',
    );
    expect(badJson.invalidKeys, ['faceSchedule']);
  });

  test('backup format: encode drops unknown keys and nulls', () {
    final encoded = encodeSettingsBackup({
      'themeMode': 'light',
      'futureKey': 'x',
      'hiddenFaces': null,
    });
    expect(encoded, contains('"themeMode":"light"'));
    expect(encoded, isNot(contains('futureKey')));
    expect(encoded, isNot(contains('hiddenFaces')));
  });

  // ---- Backup round-trip through SettingsStore ----
  test('backup round-trip: export, change, import restores all keys',
      () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    await settings.setThemeMode(AppThemeMode.dark);
    await settings.setHiddenFaces({'flow', 'media'});
    await settings.setHomeFavourites(['climate.living']);
    await settings.setDefaultReminderListId('todo.groceries');
    await settings.setAppsDrawerBackgroundMode('album');
    await settings.setAppsDrawerBuiltInImage('gradient5');
    await settings.setAodNightHours(
      const AodNightHours(startHour: 21, endHour: 6),
    );
    await settings.setTimerSettings(
      const TimerSettings(enabled: false, delaySeconds: 9, showOthers: false),
    );
    await settings.setAlarms(
      [const Alarm(id: 'a1', timeMinutes: 420, label: 'Wake')],
    );
    final exported = await settings.exportSettings();
    expect(exported, contains('todo.groceries'));

    // Change everything, then restore from the export.
    await settings.setThemeMode(AppThemeMode.light);
    await settings.setHiddenFaces({});
    await settings.setHomeFavourites([]);
    await settings.setDefaultReminderListId(null);
    await settings.setAppsDrawerBackgroundMode('color');
    await settings.setAppsDrawerBuiltInImage('gradient7');
    await settings.setTimerSettings(
      const TimerSettings(enabled: true, delaySeconds: 3, showOthers: true),
    );
    await settings.setAlarms([]);
    final result = await settings.importSettings(exported);
    expect(result.malformed, isFalse);
    expect(result.applied, greaterThan(0));
    expect(await settings.getThemeMode(), AppThemeMode.dark);
    expect(await settings.getHiddenFaces(), {'flow', 'media'});
    expect(await settings.getHomeFavourites(), ['climate.living']);
    expect(await settings.getDefaultReminderListId(), 'todo.groceries');
    expect(await settings.getAppsDrawerBackgroundMode(), 'album');
    expect(await settings.getAppsDrawerBuiltInImage(), 'gradient5');
    expect(
      await settings.getAodNightHours(),
      const AodNightHours(startHour: 21, endHour: 6),
    );
    final timer = await settings.getTimerSettings();
    expect(timer.enabled, isFalse);
    expect(timer.delaySeconds, 9);
    expect((await settings.getAlarms()).single.label, 'Wake');
  });

  test('backup covers every stored key except transient snoozes', () {
    // No duplicates in the store's own key list.
    expect(
      SettingsStore.allStoredKeys.toSet().length,
      SettingsStore.allStoredKeys.length,
    );
    // Every stored key is backed up, except alarmSnoozes:
    // snoozes last minutes and are deliberately not part of
    // a backup. A new setting added to the store without a
    // backupKeyKinds entry fails here instead of silently
    // dropping out of backups (Roadmap 5 drawer keys did).
    final expected =
        SettingsStore.allStoredKeys.toSet()..remove('alarmSnoozes');
    expect(backupKeyKinds.keys.toSet(), expected);
  });

  test('backup import: malformed changes nothing, invalid resets to default',
      () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    await settings.setThemeMode(AppThemeMode.dark);
    await settings.setTimerSettings(
      const TimerSettings(enabled: true, delaySeconds: 7, showOthers: true),
    );
    final malformed = await settings.importSettings('{broken');
    expect(malformed.malformed, isTrue);
    expect(await settings.getThemeMode(), AppThemeMode.dark);

    // Wrong-typed values are removed, so reads fall back to
    // defaults; a valid key in the same document still applies;
    // a key absent from the document is left untouched.
    final mixed = await settings.importSettings(
      '{"version":1,"settings":{'
      '"themeMode":123,'
      '"timerDelaySeconds":"seven",'
      '"themeSync":false}}',
    );
    expect(mixed.malformed, isFalse);
    expect(mixed.applied, 1);
    expect(mixed.resetToDefault, 2);
    expect(await settings.getThemeMode(), AppThemeMode.automatic);
    expect((await settings.getTimerSettings()).delaySeconds, 3);
    expect(await settings.getThemeSync(), isFalse);
  });

  test('backup import: partial backup leaves untouched keys alone',
      () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    await settings.setThemeMode(AppThemeMode.dark);
    await settings.importSettings(
      '{"version":1,"settings":{"themeSync":false}}',
    );
    expect(await settings.getThemeMode(), AppThemeMode.dark);
    expect(await settings.getThemeSync(), isFalse);
  });

  // ---- Settings UI: backup ----
  testWidgets('settings backup: export shows JSON, bad import imports nothing',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    await settings.setThemeMode(AppThemeMode.dark);
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          settings: settings,
          themeController: ThemeController(settings: settings),
          haUrl: 'http://homeassistant.local:8123',
          onClose: () {},
          onEditAddress: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('advanced-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Backup & restore'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('export-settings')));
    await tester.pumpAndSettle();
    final exportField = tester.widget<TextField>(
      find.byKey(const ValueKey('export-text')),
    );
    expect(exportField.controller!.text, contains('"themeMode":"dark"'));
    await tester.enterText(
      find.byKey(const ValueKey('import-text')),
      '{broken',
    );
    await tester.tap(find.byKey(const ValueKey('import-settings')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing imported'), findsOneWidget);
    // The failed import left the stored value untouched.
    expect(await settings.getThemeMode(), AppThemeMode.dark);
  });
}
