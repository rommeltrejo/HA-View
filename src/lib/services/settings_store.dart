import 'dart:convert';
import 'app_clock.dart';
import 'app_log.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../screens/apps_drawer_screen.dart';
import 'ambient_controller.dart';
import 'settings_backup.dart';
import 'settings_keys.dart';
import 'app_theme.dart';
import 'alarm_data.dart';
import 'camera_dashboard.dart';
import 'context_policy.dart';
import 'face_controller.dart';
import 'face_schedule.dart';
import 'web_app.dart';

/// Durable app settings: the saved Home Assistant address, the
/// per-host certificate allow list, and the theme lever.
/// No credentials are ever stored here — sign-in happens only on
/// Home Assistant's own page inside the HA face WebView.
class SettingsStore implements FaceSettings {
  SettingsStore({SharedPreferencesAsync? prefs, AppClock? clock})
    : _prefs = prefs ?? SharedPreferencesAsync(),
      _clock = clock ?? const SystemClock();

  final SharedPreferencesAsync _prefs;
  final AppClock _clock;

  static const _haUrlKey = SettingsKeys.haUrl;
  static const _allowedHostsKey = SettingsKeys.allowedHosts;
  static const _themeModeKey = SettingsKeys.themeMode;
  static const _themeSyncKey = SettingsKeys.themeSync;
  static const _pinnedFaceKey = SettingsKeys.pinnedFace;
  static const _hiddenFacesKey = SettingsKeys.hiddenFaces;
  static const _faceScheduleKey = SettingsKeys.faceSchedule;
  static const _contextPolicyKey = SettingsKeys.contextPolicy;
  static const _cameraDashboardPathKey = SettingsKeys.cameraDashboardPath;
  static const _cameraDashboardOriginKey = SettingsKeys.cameraDashboardOrigin;
  static const _selectedCalendarsKey = SettingsKeys.selectedCalendars;
  static const _timerEnabledKey = SettingsKeys.timerEnabled;
  static const _timerDelayKey = SettingsKeys.timerDelaySeconds;
  static const _timerShowOthersKey = SettingsKeys.timerShowOthers;
  static const _worldClockZonesKey = SettingsKeys.worldClockZones;
  static const _alarmsKey = SettingsKeys.alarms;
  static const _alarmSnoozesKey = SettingsKeys.alarmSnoozes;

  /// Home Modular favourites:
  /// an ordered list of climate/accessory entity ids, in pick
  /// order, capped at 4 in the UI. An empty list means "no
  /// explicit favourites" — the face then uses its default
  /// (climate + first accessories), so a fresh install works
  /// with no config. Stored format is the existing string-list
  /// format used by the other id lists here.
  static const _homeFavouritesKey = SettingsKeys.homeFavourites;

  /// The picked weather.* entity id, or absent
  /// when no pick is made (auto-pick: hourly first, then
  /// daily, then by entity id). A stale id is inert — the
  /// controller falls back to auto-pick when the entity is
  /// no longer in the live list.
  static const _weatherEntityIdKey = SettingsKeys.weatherEntityId;

  /// Roadmap 2: Apps Drawer background colour id, picked in
  /// Settings. One of three modes since Roadmap 5 (Color is
  /// the pastel; see the mode key below). Unknown/stale ids
  /// fall back to mint.
  static const _appsDrawerBackgroundColorKey = SettingsKeys.appsDrawerBackgroundColor;

  /// Roadmap 5: Apps Drawer background mode id, picked in
  /// Settings: Color (pastel), Built-in images, or Album
  /// (first photo-feed camera from HA). Default Color.
  /// Unknown/stale ids fall back to Color.
  static const _appsDrawerBackgroundModeKey = SettingsKeys.appsDrawerBackgroundMode;

  /// Roadmap 5: picked built-in image id, picked in Settings
  /// when the mode is Built-in images. Unknown/stale ids fall
  /// back to gradient7.
  static const _appsDrawerBuiltInImageKey = SettingsKeys.appsDrawerBuiltInImage;

  /// Roadmap 2: Apps Drawer grid width in columns. Default 5
  /// (wider screens); 4 is the Apple-like option in Settings.
  static const _appsDrawerGridColumnsKey = SettingsKeys.appsDrawerGridColumns;

  /// Calendar app: show the calendar name on event rows,
  /// opt-in, OFF by default (Roadmap 2, 2026-10-31).
  static const _showCalendarNameKey = SettingsKeys.showCalendarName;

  /// Kiosk: dim the screen itself in the dimmed Clock AOD
  /// (hardware brightness), on by default. Off keeps the
  /// AOD's software dim only.
  static const _hardwareDimmingKey = SettingsKeys.hardwareDimming;

  /// Kiosk: wake when the device proximity sensor sees
  /// someone approach, on by default. Inert on devices
  /// without a proximity sensor.
  static const _proximityWakeKey = SettingsKeys.proximityWake;

  /// Reminders: the default reminder list id (a todo.*
  /// entity id), or absent when no pick is made (first list).
  /// Stored raw, like weatherEntityId: a stale id is inert —
  /// the app falls back to the first list when the entity is
  /// no longer in the live list.
  static const _defaultReminderListIdKey = SettingsKeys.defaultReminderListId;

  /// Every SharedPreferences key this store reads or writes,
  /// derived from the one registry in settings_keys.dart.
  /// Declare a new setting there, not here.
  static final List<String> allStoredKeys = [
    for (final key in settingsKeyRegistry) key.name,
  ];

  /// AOD night hours, stored as "start-end" 24-hour
  /// hours (default "22-7") via [AodNightHours]. Far/near state
  /// is deliberately NOT stored here — it is derived from idle
  /// time (see AmbientController), and the last Media player
  /// stays transient-only as before.

  Future<String?> getHaUrl() => _prefs.getString(_haUrlKey);

  Future<void> setHaUrl(String url) => _prefs.setString(_haUrlKey, url);

  Future<void> clearHaUrl() => _prefs.remove(_haUrlKey);

  /// Web apps (Hermes, OpenClaw): an enable switch and an
  /// address per app, picked in Settings. Disabled by
  /// default; no address until one is saved. Sign-in stays on
  /// the web UI's own page — only the address is stored.
  Future<WebAppConfig> getWebAppConfig(WebAppSpec spec) async {
    final enabled = await _prefs.getBool(spec.enabledKey) ?? false;
    final url = await _prefs.getString(spec.urlKey);
    return WebAppConfig(enabled: enabled, url: url);
  }

  Future<void> setWebAppEnabled(WebAppSpec spec, bool enabled) =>
      _prefs.setBool(spec.enabledKey, enabled);

  Future<void> setWebAppUrl(WebAppSpec spec, String url) =>
      _prefs.setString(spec.urlKey, url);

  Future<void> clearWebAppUrl(WebAppSpec spec) =>
      _prefs.remove(spec.urlKey);

  Future<Set<String>> getAllowedHosts() async {
    final stored = await _prefs.getStringList(_allowedHostsKey);
    return (stored ?? <String>[]).toSet();
  }

  Future<void> addAllowedHost(String host) async {
    final hosts = await getAllowedHosts()..add(host);
    final sorted = hosts.toList()..sort();
    await _prefs.setStringList(_allowedHostsKey, sorted);
  }

  Future<void> removeAllowedHost(String host) async {
    final hosts = await getAllowedHosts()..remove(host);
    final sorted = hosts.toList()..sort();
    await _prefs.setStringList(_allowedHostsKey, sorted);
  }

  Future<AppThemeMode> getThemeMode() async {
    final stored = await _prefs.getString(_themeModeKey);
    return AppThemeModeStorage.fromString(stored);
  }

  Future<void> setThemeMode(AppThemeMode mode) =>
      _prefs.setString(_themeModeKey, mode.name);

  /// Defaults to on, matching the old Android setup defaults.
  Future<bool> getThemeSync() async {
    final stored = await _prefs.getBool(_themeSyncKey);
    return stored ?? true;
  }

  Future<void> setThemeSync(bool value) =>
      _prefs.setBool(_themeSyncKey, value);

  /// The pinned face key predates the schedule JSON; it is kept in
  /// sync with the schedule's pinned face so a pin saved before the
  /// schedule existed survives the migration (getFaceSchedule falls
  /// back to it when no schedule JSON is stored yet).
  Future<String?> getPinnedFace() => _prefs.getString(_pinnedFaceKey);

  Future<void> setPinnedFace(String? faceId) async {
    if (faceId == null) {
      await _prefs.remove(_pinnedFaceKey);
    } else {
      await _prefs.setString(_pinnedFaceKey, faceId);
    }
  }

  /// Schedule storage is navigation-inert since
  /// the navigation rework and no Settings UI edits it anymore. These
  /// getters are kept (not deleted) because FaceController still
  /// reads them: the stored rotation-faces list is reused as the
  /// Home swipe order when it covers every current face (see
  /// FaceController.homeOrder), and the pinned face still lives
  /// here. Rotation interval, daily rules, and idle time stored
  /// in this JSON have no effect on navigation.
  @override
  Future<FaceSchedule> getFaceSchedule(
    List<String> knownFaceIds,
  ) async {
    final stored = await _prefs.getString(_faceScheduleKey);
    if (stored == null) {
      // No schedule yet: old defaults, plus a pre-schedule pin.
      final legacyPin = await getPinnedFace();
      final defaults = FaceSchedule.defaults(knownFaceIds);
      if (legacyPin != null && knownFaceIds.contains(legacyPin)) {
        return defaults.copyWith(pinnedFace: legacyPin);
      }
      return defaults;
    }
    try {
      final decoded = jsonDecode(stored);
      return FaceSchedule.fromJson(decoded, knownFaceIds);
    } catch (e) {
      AppLog.warn('settings', 'stored face schedule unreadable; using defaults', e);
      return FaceSchedule.defaults(knownFaceIds);
    }
  }

  @override
  Future<void> setFaceSchedule(FaceSchedule schedule) async {
    await _prefs.setString(
      _faceScheduleKey,
      jsonEncode(schedule.toJson()),
    );
    await setPinnedFace(schedule.pinnedFace);
  }

  /// Context (state-based auto-switch) storage is
  /// kept for stored-data compatibility only. No Settings UI
  /// edits it anymore and auto-switching is disabled, so a stored
  /// policy is loaded but never acts on navigation. Kept (not
  /// deleted) because main still loads it for the evaluator.
  Future<ContextPolicy> getContextPolicy() async {
    final stored = await _prefs.getString(_contextPolicyKey);
    if (stored == null) return ContextPolicy.defaults;
    try {
      return ContextPolicy.fromJson(jsonDecode(stored));
    } catch (e) {
      AppLog.warn('settings', 'stored context policy unreadable; using defaults', e);
      return ContextPolicy.defaults;
    }
  }

  Future<void> setContextPolicy(ContextPolicy policy) async {
    final validated = ContextPolicy.validate(policy);
    await _prefs.setString(
      _contextPolicyKey,
      jsonEncode(validated.toJson()),
    );
  }

  Future<CameraDashboardConfig> getCameraDashboard() async {
    final path = await _prefs.getString(_cameraDashboardPathKey);
    final origin = await _prefs.getString(_cameraDashboardOriginKey);
    if (path == null || path.isEmpty || origin == null) {
      return CameraDashboardConfig.empty;
    }
    return CameraDashboardConfig(path: path, origin: origin);
  }

  Future<void> setCameraDashboard(CameraDashboardConfig config) async {
    if (!config.isConfigured) {
      await _prefs.remove(_cameraDashboardPathKey);
      await _prefs.remove(_cameraDashboardOriginKey);
    } else {
      await _prefs.setString(_cameraDashboardPathKey, config.path);
      await _prefs.setString(_cameraDashboardOriginKey, config.origin);
    }
  }

  /// Calendar selection for Calendar/Upcoming, old desktop rule:
  /// an empty set means "none selected", which uses all readable
  /// calendars automatically (maximum 8). A non-empty set is the
  /// explicit selection, capped at 8 in the UI.
  Future<Set<String>> getSelectedCalendarIds() async {
    final stored = await _prefs.getStringList(_selectedCalendarsKey);
    return (stored ?? <String>[]).toSet();
  }

  Future<void> setSelectedCalendarIds(Set<String> ids) async {
    final sorted = ids.toList()..sort();
    await _prefs.setStringList(_selectedCalendarsKey, sorted);
  }

  /// World Clock zones (IANA ids), persisted in the new settings
  /// look via the controller: the face edits, the parent saves.
  Future<List<String>> getWorldClockZones() async {
    final stored = await _prefs.getStringList(_worldClockZonesKey);
    return stored ?? <String>['UTC'];
  }

  Future<void> setWorldClockZones(List<String> zones) async {
    await _prefs.setStringList(_worldClockZonesKey, zones);
  }

  /// Local kiosk alarms, stored as one JSON string list. Invalid
  /// entries are dropped on load, never crash startup.
  Future<List<Alarm>> getAlarms() async {
    final stored = await _prefs.getString(_alarmsKey);
    if (stored == null) return <Alarm>[];
    try {
      return Alarm.parseAlarmList(jsonDecode(stored));
    } catch (e) {
      AppLog.warn('settings', 'stored alarms unreadable; using none', e);
      return <Alarm>[];
    }
  }

  Future<void> setAlarms(List<Alarm> alarms) async {
    await _prefs.setString(
      _alarmsKey,
      jsonEncode(alarms.map((alarm) => alarm.toJson()).toList()),
    );
  }

  /// Live alarm snoozes, stored as one JSON string map from
  /// alarm id to the ISO-8601 time the snooze fires. Snoozes
  /// are transient (minutes), so they are NOT part of the
  /// settings backup — only the alarms themselves are. Invalid
  /// or past entries are dropped on load, never crash startup.
  Future<Map<String, DateTime>> getAlarmSnoozes() async {
    final stored = await _prefs.getString(_alarmSnoozesKey);
    if (stored == null) return <String, DateTime>{};
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! Map) return <String, DateTime>{};
      final snoozes = <String, DateTime>{};
      final now = _clock.now();
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is! String) continue;
        final when = DateTime.tryParse(value);
        if (when == null) continue;
        if (when.add(const Duration(seconds: 60)).isBefore(now)) {
          continue;
        }
        snoozes[entry.key as String] = when;
      }
      return snoozes;
    } catch (e) {
      AppLog.warn('settings', 'stored snoozes unreadable; using none', e);
      return <String, DateTime>{};
    }
  }

  Future<void> setAlarmSnoozes(Map<String, DateTime> snoozes) async {
    await _prefs.setString(
      _alarmSnoozesKey,
      jsonEncode(
        snoozes.map((id, when) => MapEntry(id, when.toIso8601String())),
      ),
    );
  }

  /// Timer face settings, old desktop defaults: enabled, 3-second
  /// show-after delay, show-others off (2026-10-25
  /// decision, and the old desktop default).
  Future<TimerSettings> getTimerSettings() async {
    final enabled = await _prefs.getBool(_timerEnabledKey) ?? true;
    final delay = await _prefs.getInt(_timerDelayKey) ?? 3;
    final showOthers = await _prefs.getBool(_timerShowOthersKey) ?? false;
    return TimerSettings(
      enabled: enabled,
      delaySeconds: delay.clamp(0, 30),
      showOthers: showOthers,
    );
  }

  Future<void> setTimerSettings(TimerSettings settings) async {
    await _prefs.setBool(_timerEnabledKey, settings.enabled);
    await _prefs.setInt(
      _timerDelayKey,
      settings.delaySeconds.clamp(0, 30),
    );
    await _prefs.setBool(_timerShowOthersKey, settings.showOthers);
  }

  /// Home Modular favourites .
  /// Order is pick order; the UI caps the list at 4. Empty
  /// means "use the default favourites", not "no favourites".
  /// AOD night hours (Settings, Always-on
  /// display). Defaults to 22:00–07:00; an invalid stored value
  /// falls back to the default (see [AodNightHours]).
  Future<AodNightHours> getAodNightHours() async {
    final stored = await _prefs.getString(AodNightHours.storageKey);
    return AodNightHours.fromStorage(stored);
  }

  Future<void> setAodNightHours(AodNightHours hours) async {
    await _prefs.setString(AodNightHours.storageKey, hours.toStorage());
  }

  Future<List<String>> getHomeFavourites() async {
    final stored = await _prefs.getStringList(_homeFavouritesKey);
    return stored ?? <String>[];
  }

  Future<void> setHomeFavourites(List<String> entityIds) async {
    final deduped = <String>[];
    for (final id in entityIds) {
      if (!deduped.contains(id)) deduped.add(id);
    }
    await _prefs.setStringList(_homeFavouritesKey, deduped);
  }

  @override
  Future<Set<String>> getHiddenFaces() async {
    final stored = await _prefs.getStringList(_hiddenFacesKey);
    return (stored ?? <String>[]).toSet();
  }

  @override
  Future<void> setHiddenFaces(Set<String> faceIds) async {
    final sorted = faceIds.toList()..sort();
    await _prefs.setStringList(_hiddenFacesKey, sorted);
  }

  /// The picked weather entity id, or null
  /// when auto-pick is in effect. Stored raw (no validation
  /// here): the controller only acts on entities it actually
  /// sees in HA states, so a stale id is inert, never a crash.
  Future<String> getAppsDrawerBackgroundColor() async {
    final stored = await _prefs.getString(
      _appsDrawerBackgroundColorKey,
    );
    return AppsDrawerBackground.fromId(stored).id;
  }

  Future<void> setAppsDrawerBackgroundColor(String id) async {
    await _prefs.setString(
      _appsDrawerBackgroundColorKey,
      AppsDrawerBackground.fromId(id).id,
    );
  }

  /// Roadmap 5: the picked background mode id, or Color
  /// when absent. Stored raw (no validation here): the mode
  /// resolver falls back to Color for an unknown id.
  Future<String> getAppsDrawerBackgroundMode() async {
    final stored = await _prefs.getString(
      _appsDrawerBackgroundModeKey,
    );
    return DrawerBackgroundMode.fromId(stored).id;
  }

  Future<void> setAppsDrawerBackgroundMode(String id) async {
    await _prefs.setString(
      _appsDrawerBackgroundModeKey,
      DrawerBackgroundMode.fromId(id).id,
    );
  }

  /// Roadmap 5: the picked built-in image id, or gradient7
  /// when absent. Stored raw: the image resolver falls back
  /// to gradient7 for an unknown id.
  Future<String> getAppsDrawerBuiltInImage() async {
    final stored = await _prefs.getString(
      _appsDrawerBuiltInImageKey,
    );
    return DrawerBuiltInImage.fromId(stored).id;
  }

  Future<void> setAppsDrawerBuiltInImage(String id) async {
    await _prefs.setString(
      _appsDrawerBuiltInImageKey,
      DrawerBuiltInImage.fromId(id).id,
    );
  }

  Future<int> getAppsDrawerGridColumns() async {
    final stored = await _prefs.getInt(_appsDrawerGridColumnsKey);
    return stored == 4 ? 4 : 5;
  }

  Future<void> setAppsDrawerGridColumns(int columns) async {
    await _prefs.setInt(
      _appsDrawerGridColumnsKey,
      columns == 4 ? 4 : 5,
    );
  }

  /// Calendar app: whether event rows show their calendar
  /// name. Absent means off.
  Future<bool> getShowCalendarName() async =>
      await _prefs.getBool(_showCalendarNameKey) ?? false;

  Future<void> setShowCalendarName(bool value) async =>
      await _prefs.setBool(_showCalendarNameKey, value);

  /// Kiosk hardware dimming in the dimmed Clock AOD.
  /// Absent means on.
  Future<bool> getHardwareDimming() async =>
      await _prefs.getBool(_hardwareDimmingKey) ?? true;

  Future<void> setHardwareDimming(bool value) async =>
      await _prefs.setBool(_hardwareDimmingKey, value);

  /// Kiosk proximity wake. Absent means on.
  Future<bool> getProximityWake() async =>
      await _prefs.getBool(_proximityWakeKey) ?? true;

  Future<void> setProximityWake(bool value) async =>
      await _prefs.setBool(_proximityWakeKey, value);

  /// Reminders: the stored default list id, or null when
  /// no pick is made (first list). See [_defaultReminderListIdKey].
  Future<String?> getDefaultReminderListId() =>
      _prefs.getString(_defaultReminderListIdKey);

  Future<void> setDefaultReminderListId(String? entityId) async {
    if (entityId == null) {
      await _prefs.remove(_defaultReminderListIdKey);
    } else {
      await _prefs.setString(_defaultReminderListIdKey, entityId);
    }
  }

  Future<String?> getWeatherEntityId() =>
      _prefs.getString(_weatherEntityIdKey);

  Future<void> setWeatherEntityId(String? entityId) async {
    if (entityId == null) {
      await _prefs.remove(_weatherEntityIdKey);
    } else {
      await _prefs.setString(_weatherEntityIdKey, entityId);
    }
  }

  /// Export every key the app actually uses
  /// (see backupKeyKinds in settings_backup.dart) as one
  /// JSON document. Keys that were never set are omitted;
  /// importing an export on a fresh install therefore leaves
  /// those keys at their defaults. A read that fails (wrong
  /// stored type) is skipped, never thrown. No credentials
  /// are involved: this store holds none.
  Future<String> exportSettings() async {
    final snapshot = <String, Object?>{};
    for (final entry in backupKeyKinds.entries) {
      try {
        switch (entry.value) {
          case BackupValueKind.string:
          case BackupValueKind.jsonString:
            snapshot[entry.key] = await _prefs.getString(entry.key);
          case BackupValueKind.stringList:
            snapshot[entry.key] =
                await _prefs.getStringList(entry.key);
          case BackupValueKind.boolean:
            snapshot[entry.key] = await _prefs.getBool(entry.key);
          case BackupValueKind.integer:
            snapshot[entry.key] = await _prefs.getInt(entry.key);
        }
      } catch (e) {
        AppLog.warn('settings', 'backup snapshot read failed for a key', e);
        // Skip an unreadable key rather than failing export.
      }
    }
    return encodeSettingsBackup(snapshot);
  }

  /// Import a backup document produced by
  /// [exportSettings]. See settings_backup.dart for the rules:
  /// a malformed document changes nothing; unknown keys are
  /// ignored; invalid known values are removed so reads fall
  /// back to defaults. Never throws on document content.
  /// Keys absent from the document are left untouched, so a
  /// partial backup cannot wipe unrelated settings.
  Future<SettingsBackupImport> importSettings(String text) async {
    final plan = parseSettingsBackup(text);
    if (plan.malformed) {
      return SettingsBackupImport(
        applied: 0,
        resetToDefault: 0,
        unknown: 0,
        malformed: true,
        error: plan.error,
      );
    }
    for (final entry in plan.values.entries) {
      final kind = backupKeyKinds[entry.key]!;
      try {
        switch (kind) {
          case BackupValueKind.string:
          case BackupValueKind.jsonString:
            await _prefs.setString(entry.key, entry.value as String);
          case BackupValueKind.stringList:
            await _prefs.setStringList(
              entry.key,
              (entry.value as List).cast<String>(),
            );
          case BackupValueKind.boolean:
            await _prefs.setBool(entry.key, entry.value as bool);
          case BackupValueKind.integer:
            await _prefs.setInt(entry.key, entry.value as int);
        }
      } catch (e) {
        AppLog.warn('settings', 'backup apply failed for a key', e);
        // A write failure for one key must not abort the rest.
      }
    }
    for (final key in plan.invalidKeys) {
      try {
        await _prefs.remove(key);
      } catch (e) {
        AppLog.warn('settings', 'backup reset failed for a key', e);
        // Reset is best-effort; the getters already fall back
        // to defaults on invalid stored values.
      }
    }
    return SettingsBackupImport(
      applied: plan.values.length,
      resetToDefault: plan.invalidKeys.length,
      unknown: plan.unknownKeys.length,
      malformed: false,
    );
  }
}


/// Timer face settings (see SettingsStore.getTimerSettings).
class TimerSettings {
  const TimerSettings({
    required this.enabled,
    required this.delaySeconds,
    required this.showOthers,
  });

  final bool enabled;
  final int delaySeconds;
  final bool showOthers;
}
