library;

import 'dart:convert';
import 'app_log.dart';
import 'settings_keys.dart';

/// Settings backup (export / import), pure format
/// layer. SettingsStore owns the actual SharedPreferences reads
/// and writes; this file defines the format and validates it,
/// so import can never crash the app on a bad file.
///
/// Format (this format was NOT specified in the roadmap, so it
/// is defined here and only here — nothing else may invent a
/// second format):
///
/// ```json
/// {"version": 1, "settings": {"themeMode": "dark", ...}}
/// ```
///
/// `settings` holds exactly the keys the app actually uses
/// (see [backupKeyKinds], which must stay in sync with
/// SettingsStore). Values keep their stored types: strings,
/// string lists, booleans, integers, and JSON-encoded strings
/// (faceSchedule, contextPolicy, alarms) stored as strings.
///
/// Transfer needs NO file picker and NO platform channel:
/// the Settings screen shows the exported JSON as selectable
/// text (copy it to a file on another kiosk, or paste it
/// back) and imports pasted JSON. Clipboard is Flutter core.
/// No credentials are ever in a backup: SettingsStore stores
/// no credentials (sign-in happens only inside the HA WebView),
/// so there is nothing secret to leak — the HA address and
/// the trusted-host list are the only identifying values.
///
/// Import rules, applied by SettingsStore.importSettings:
/// - A malformed document (not JSON, not an object, no
///   `settings` object, or a `version` other than 1) changes
///   NOTHING and reports the failure.
/// - Unknown keys are IGNORED (forward compatibility: a backup
///   from a newer app version must not break this one).
/// - A known key with a wrong-typed value, or a JSON-string
///   value that does not parse, is RESET to its default: the
///   key is removed, so the existing getters (which already
///   fall back to defaults on missing/invalid values) return
///   the default. It is never written as-is, and import never
///   throws.

/// The backup format version. Import accepts a document with
/// no `version` (treated as version 1) or version 1; any other
/// version is malformed and changes nothing.
const int settingsBackupVersion = 1;

/// Stored type of each backed-up key.
enum BackupValueKind {
  string,
  stringList,
  boolean,
  integer,
  jsonString,
}

/// Every backed-up key with its stored type, derived from
/// the one registry in settings_keys.dart (keys flagged
/// backup: false, like transient alarm snoozes, stay out).
final Map<String, BackupValueKind> backupKeyKinds = {
  for (final key in settingsKeyRegistry)
    if (key.backup) key.name: _kindOf(key.kind),
};

BackupValueKind _kindOf(SettingsKeyKind kind) => switch (kind) {
  SettingsKeyKind.string => BackupValueKind.string,
  SettingsKeyKind.stringList => BackupValueKind.stringList,
  SettingsKeyKind.boolean => BackupValueKind.boolean,
  SettingsKeyKind.integer => BackupValueKind.integer,
  SettingsKeyKind.jsonString => BackupValueKind.jsonString,
};

/// Result of importing a backup document.
class SettingsBackupImport {
  const SettingsBackupImport({
    required this.applied,
    required this.resetToDefault,
    required this.unknown,
    required this.malformed,
    this.error,
  });

  /// Known keys with valid values, written as stored.
  final int applied;

  /// Known keys with invalid values, removed so reads fall
  /// back to defaults.
  final int resetToDefault;

  /// Unknown keys, ignored.
  final int unknown;

  /// True when the document itself was malformed: nothing
  /// was written or removed.
  final bool malformed;

  /// Human-readable failure reason when [malformed] is true.
  final String? error;
}

/// Validated import plan: what importSettings will write,
/// reset, and ignore. Pure — no storage access.
class SettingsBackupPlan {
  const SettingsBackupPlan({
    required this.values,
    required this.invalidKeys,
    required this.unknownKeys,
    required this.malformed,
    this.error,
  });

  /// Known keys with valid values, ready to write verbatim.
  final Map<String, Object> values;

  /// Known keys present with invalid values (to reset).
  final List<String> invalidKeys;

  /// Unknown keys present (to ignore).
  final List<String> unknownKeys;

  /// True when the document itself was malformed.
  final bool malformed;

  final String? error;
}

bool _isValidValue(BackupValueKind kind, Object? value) {
  switch (kind) {
    case BackupValueKind.string:
      return value is String;
    case BackupValueKind.stringList:
      return value is List && value.every((item) => item is String);
    case BackupValueKind.boolean:
      return value is bool;
    case BackupValueKind.integer:
      return value is int;
    case BackupValueKind.jsonString:
      if (value is! String) return false;
      try {
        jsonDecode(value);
        return true;
      } catch (e) {
        AppLog.warn('backup', 'backup value is not valid JSON', e);
        return false;
      }
  }
}

/// Encode a settings snapshot (already filtered to known
/// keys by the caller) as a backup document. Unknown keys
/// are dropped here too, so an export can never carry a
/// key import would not understand.
String encodeSettingsBackup(Map<String, Object?> snapshot) {
  final settings = <String, Object>{};
  for (final entry in snapshot.entries) {
    if (backupKeyKinds.containsKey(entry.key) && entry.value != null) {
      settings[entry.key] = entry.value!;
    }
  }
  return jsonEncode({
    'version': settingsBackupVersion,
    'settings': settings,
  });
}

/// Validate a pasted backup document. Never throws: any
/// failure is reported as [SettingsBackupPlan.malformed].
SettingsBackupPlan parseSettingsBackup(String text) {
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } catch (e) {
    AppLog.warn('backup', 'backup document is not valid JSON', e);
    return const SettingsBackupPlan(
      values: {},
      invalidKeys: [],
      unknownKeys: [],
      malformed: true,
      error: 'Not valid JSON.',
    );
  }
  if (decoded is! Map<String, dynamic>) {
    return const SettingsBackupPlan(
      values: {},
      invalidKeys: [],
      unknownKeys: [],
      malformed: true,
      error: 'Backup must be a JSON object.',
    );
  }
  final version = decoded['version'];
  if (version != null && version != settingsBackupVersion) {
    return const SettingsBackupPlan(
      values: {},
      invalidKeys: [],
      unknownKeys: [],
      malformed: true,
      error: 'Unsupported backup version.',
    );
  }
  final settings = decoded['settings'];
  if (settings is! Map<String, dynamic>) {
    return const SettingsBackupPlan(
      values: {},
      invalidKeys: [],
      unknownKeys: [],
      malformed: true,
      error: 'Backup has no settings.',
    );
  }
  final values = <String, Object>{};
  final invalidKeys = <String>[];
  final unknownKeys = <String>[];
  for (final entry in settings.entries) {
    final kind = backupKeyKinds[entry.key];
    if (kind == null) {
      unknownKeys.add(entry.key);
    } else if (_isValidValue(kind, entry.value)) {
      values[entry.key] = entry.value as Object;
    } else {
      invalidKeys.add(entry.key);
    }
  }
  return SettingsBackupPlan(
    values: values,
    invalidKeys: invalidKeys,
    unknownKeys: unknownKeys,
    malformed: false,
  );
}
