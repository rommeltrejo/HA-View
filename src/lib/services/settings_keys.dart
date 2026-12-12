import 'ambient_controller.dart';
import 'web_app.dart';

/// The one registry of every SharedPreferences key the app
/// uses: name, stored type, and whether backups carry it.
/// [SettingsStore.allStoredKeys] and the backup format's key
/// kinds both derive from this list, so a new setting is
/// declared exactly once — here — and cannot silently drop
/// out of backups or the stored-keys list.
enum SettingsKeyKind { string, stringList, boolean, integer, jsonString }

class SettingsKey {
  const SettingsKey(this.name, this.kind, {this.backup = true});

  final String name;
  final SettingsKeyKind kind;

  /// False only for transient state that must never travel
  /// in a backup (alarm snoozes).
  final bool backup;
}

/// Key names, referenced by SettingsStore's accessors so the
/// string literals live in exactly one place.
abstract final class SettingsKeys {
  static const haUrl = 'haUrl';
  static const allowedHosts = 'allowedHosts';
  static const themeMode = 'themeMode';
  static const themeSync = 'themeSync';
  static const pinnedFace = 'pinnedFace';
  static const hiddenFaces = 'hiddenFaces';
  static const faceSchedule = 'faceSchedule';
  static const contextPolicy = 'contextPolicy';
  static const cameraDashboardPath = 'cameraDashboardPath';
  static const cameraDashboardOrigin = 'cameraDashboardOrigin';
  static const selectedCalendars = 'selectedCalendars';
  static const timerEnabled = 'timerEnabled';
  static const timerDelaySeconds = 'timerDelaySeconds';
  static const timerShowOthers = 'timerShowOthers';
  static const worldClockZones = 'worldClockZones';
  static const alarms = 'alarms';
  static const alarmSnoozes = 'alarmSnoozes';
  static const homeFavourites = 'homeFavourites';
  static const weatherEntityId = 'weatherEntityId';
  static const appsDrawerBackgroundColor = 'appsDrawerBackgroundColor';
  static const appsDrawerBackgroundMode = 'appsDrawerBackgroundMode';
  static const appsDrawerBuiltInImage = 'appsDrawerBuiltInImage';
  static const appsDrawerGridColumns = 'appsDrawerGridColumns';
  static const showCalendarName = 'showCalendarName';
  static const hardwareDimming = 'hardwareDimming';
  static const proximityWake = 'proximityWake';
  static const defaultReminderListId = 'defaultReminderListId';
}

/// Every key, in declaration order. Web app keys come from
/// their specs so a new web app registers itself.
final List<SettingsKey> settingsKeyRegistry = [
  const SettingsKey(SettingsKeys.haUrl, SettingsKeyKind.string),
  const SettingsKey(SettingsKeys.allowedHosts, SettingsKeyKind.stringList),
  const SettingsKey(SettingsKeys.themeMode, SettingsKeyKind.string),
  const SettingsKey(SettingsKeys.themeSync, SettingsKeyKind.boolean),
  const SettingsKey(SettingsKeys.pinnedFace, SettingsKeyKind.string),
  const SettingsKey(SettingsKeys.hiddenFaces, SettingsKeyKind.stringList),
  const SettingsKey(SettingsKeys.faceSchedule, SettingsKeyKind.jsonString),
  const SettingsKey(SettingsKeys.contextPolicy, SettingsKeyKind.jsonString),
  const SettingsKey(
    SettingsKeys.cameraDashboardPath,
    SettingsKeyKind.string,
  ),
  const SettingsKey(
    SettingsKeys.cameraDashboardOrigin,
    SettingsKeyKind.string,
  ),
  const SettingsKey(
    SettingsKeys.selectedCalendars,
    SettingsKeyKind.stringList,
  ),
  const SettingsKey(SettingsKeys.timerEnabled, SettingsKeyKind.boolean),
  const SettingsKey(SettingsKeys.timerDelaySeconds, SettingsKeyKind.integer),
  const SettingsKey(SettingsKeys.timerShowOthers, SettingsKeyKind.boolean),
  const SettingsKey(SettingsKeys.worldClockZones, SettingsKeyKind.stringList),
  const SettingsKey(SettingsKeys.alarms, SettingsKeyKind.jsonString),
  const SettingsKey(
    SettingsKeys.alarmSnoozes,
    SettingsKeyKind.jsonString,
    backup: false,
  ),
  const SettingsKey(SettingsKeys.homeFavourites, SettingsKeyKind.stringList),
  const SettingsKey(SettingsKeys.weatherEntityId, SettingsKeyKind.string),
  const SettingsKey(
    SettingsKeys.appsDrawerBackgroundColor,
    SettingsKeyKind.string,
  ),
  const SettingsKey(
    SettingsKeys.appsDrawerBackgroundMode,
    SettingsKeyKind.string,
  ),
  const SettingsKey(
    SettingsKeys.appsDrawerBuiltInImage,
    SettingsKeyKind.string,
  ),
  const SettingsKey(
    SettingsKeys.appsDrawerGridColumns,
    SettingsKeyKind.integer,
  ),
  const SettingsKey(SettingsKeys.showCalendarName, SettingsKeyKind.boolean),
  const SettingsKey(SettingsKeys.hardwareDimming, SettingsKeyKind.boolean),
  const SettingsKey(SettingsKeys.proximityWake, SettingsKeyKind.boolean),
  const SettingsKey(
    SettingsKeys.defaultReminderListId,
    SettingsKeyKind.string,
  ),
  const SettingsKey(AodNightHours.storageKey, SettingsKeyKind.string),
  for (final spec in webAppSpecs) ...[
    SettingsKey(spec.enabledKey, SettingsKeyKind.boolean),
    SettingsKey(spec.urlKey, SettingsKeyKind.string),
  ],
];
