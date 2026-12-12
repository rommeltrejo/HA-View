import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'apps_drawer_screen.dart';
import '../services/ambient_controller.dart';
import '../services/app_theme.dart';
import '../services/calendar_controller.dart';
import '../services/camera_dashboard.dart';
import '../services/face_controller.dart';
import '../services/home_camera_controller.dart';
import '../services/home_modular_controller.dart';
import '../services/kiosk_platform.dart';
import '../services/platform_info.dart' as platform_info;
import '../services/photos_data.dart';
import '../services/settings_store.dart';
import '../services/todo_controller.dart';
import '../services/theme_controller.dart';
import '../services/timer_controller.dart';
import '../services/timer_seize.dart';
import '../services/web_app.dart';
import '../services/world_clock_controller.dart';
import '../services/world_clock_data.dart';

part 'settings_sections.dart';

/// Settings app , in the NEW Settings look — the
/// centered 640-wide list, not the old desktop look. It is an
/// app in the Apps Drawer, reached from there (and from setup
/// and the HA load-error screen); there is deliberately no
/// floating button over the HA app.
///
/// Grouped by Home / Apps / Always-on display, not by
/// technical domain. Simple first: HA login, theme, faces in
/// Home, apps in the drawer, and the always-on display are
/// always visible; everything else is collapsed under
/// Advanced. Defaults work with no config: faces are gated by
/// the entities that exist, and Home favourites default to
/// existing entities when nothing is picked.
///
/// Removed behaviours stay removed: there is NO rotation
/// interval, NO schedule /
/// time-of-day rules, and NO state-based auto-switch rules
/// anywhere on this screen. The old Face Settings screen that
/// held them is no longer reachable from the app flow; its
/// file is kept unreferenced only because a snapshot push
/// cannot delete remote files (same reason as the legacy
/// chooser). Home swipe order and show/hide live HERE, in the
/// Faces list below — not in a chooser, not in a schedule.
///
/// Faces list semantics, kept distinct on purpose:
/// - Show/Hide is the user's choice, stored in SharedPreferences
///   as hiddenFaces. A hidden face stays in this list to be
///   turned back on, and never deletes anything in HA.
/// - Automatic gating is separate: a face with no matching HA
///   entities is also absent from Home, but its row here says
///   "No matching devices yet" and its switch still works, so
///   unhiding it takes effect as soon as devices appear.
/// - Order is the Home swipe order (Up/Down buttons; drag
///   ordering was judged harder to operate reliably on a kiosk
///   touch screen, so up/down is the control).
///
/// Entity pickers use search, not manual ids, on top of the
/// existing storage formats (nothing stored changes shape):
/// calendars (existing selectedCalendars list), Home
/// favourites (the homeFavourites key),
/// and World Clock zones (existing worldClockZones list).
/// Timer toggles and the camera dashboard path keep their
/// existing storage too.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.themeController,
    required this.haUrl,
    required this.onClose,
    required this.onEditAddress,
    this.faceController,
    this.calendarController,
    this.timerController,
    this.timerSeize,
    this.homeModularController,
    this.worldClockController,
    this.todoController,
    this.cameraController,
  });

  final SettingsStore settings;
  final ThemeController themeController;
  final String? haUrl;
  final void Function() onClose;
  final void Function() onEditAddress;

  /// Home faces, their show/hide state, swipe order, and pin.
  /// Null only when the caller has no face list (tests that
  /// exercise only the theme/address rows); the app always
  /// passes it, and the Faces list is omitted when it is null.
  final FaceController? faceController;

  /// Calendar entities + selection for the Advanced picker.
  final CalendarController? calendarController;

  /// Timer face toggles for Advanced.
  final TimerController? timerController;
  final TimerSeize? timerSeize;

  /// Home snapshot + favourites for the Home favourites picker.
  final HomeModularController? homeModularController;

  /// World Clock zones for the Advanced picker.
  final WorldClockController? worldClockController;

  /// Reminders: the HA todo lists for the default-list
  /// picker. Null only when the caller has no HA data
  /// (tests); the app always passes it, and the picker is
  /// omitted when null or when no todo list exists yet.
  final TodoController? todoController;

  /// Roadmap 5: the shared camera controller, for the Album
  /// feed note (which photo feed Album uses, or that none
  /// exists). Null only when the caller has no HA data
  /// (tests); the app always passes it, and the note is
  /// omitted when null.
  final HomeCameraController? cameraController;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final KioskPlatform _kiosk = MethodChannelKioskPlatform();

  /// Android battery exemption for the watchdog service;
  /// true where the concept does not apply.
  bool _batteryExempt = true;

  Set<String> _allowedHosts = {};
  late TextEditingController _cameraPath;
  CameraDashboardConfig _cameraConfig = CameraDashboardConfig.empty;
  String? _cameraError;

  Set<String> _selectedCalendars = {};
  late TextEditingController _calendarSearch;
  late TextEditingController _favouritesSearch;
  late TextEditingController _zoneSearch;
  late TextEditingController _timerDelay;

  /// Backup export text, and backup import text + result
  /// message.
  late TextEditingController _importText;
  late TextEditingController _exportController;
  String? _exportText;
  String? _importMessage;
  bool _timerEnabled = true;
  bool _timerShowOthers = true;
  String? _timerError;

  /// AOD night hours, loaded from the single
  /// `aodNightHours` key (default 22:00–07:00). During these
  /// hours the dimmed Clock renders warmest and dimmest — it
  /// never goes dark and never turns the screen off.
  AodNightHours _aodNightHours = AodNightHours.defaults;
  bool _hardwareDimming = true;
  bool _proximityWake = true;

  /// Roadmap 2: Apps Drawer pastel background, default mint.
  String _drawerBackgroundId = AppsDrawerBackground.defaultId;

  /// Roadmap 5: Apps Drawer background mode, default Color
  /// (the pastel above). Built-in images or Album when picked.
  String _drawerBackgroundModeId = DrawerBackgroundMode.defaultId;

  /// Roadmap 5: picked built-in image, default gradient7. Only
  /// used when the mode is Built-in images.
  String _drawerBuiltInImageId = DrawerBuiltInImage.defaultId;

  /// Roadmap 2: Apps Drawer grid width, default 5 columns.
  int _drawerGridColumns = 5;

  /// Reminders: the stored default list id, or null for
  /// "first list". Loaded in _loadSavedSelections.
  String? _defaultReminderListId;

  /// Calendar app: show the calendar name on event rows,
  /// opt-in, off by default. Loaded in _loadSavedSelections.
  bool _showCalendarName = false;

  /// Web apps (Hermes, OpenClaw): enable switch + address per
  /// app. Loaded in _loadWebApps.
  final Map<String, WebAppConfig> _webApps = {};
  final Map<String, TextEditingController> _webAppUrls = {
    for (final spec in webAppSpecs) spec.id: TextEditingController(),
  };
  final Map<String, String?> _webAppErrors = {};

  /// setState for the section builders in
  /// settings_sections.dart (extensions cannot call the
  /// protected setState directly).
  void _setState(void Function() change) => setState(change);

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _cameraPath = TextEditingController();
    _calendarSearch = TextEditingController();
    _favouritesSearch = TextEditingController();
    _zoneSearch = TextEditingController();
    _timerDelay = TextEditingController();
    _importText = TextEditingController();
    _exportController = TextEditingController();
    _loadHosts();
    _loadBatteryExempt();
    _loadCameraDashboard();
    _loadSavedSelections();
    _loadWebApps();
    widget.themeController.addListener(_refresh);
    widget.faceController?.addListener(_refresh);
    widget.calendarController?.addListener(_refresh);
    widget.timerController?.addListener(_refresh);
    widget.homeModularController?.addListener(_refresh);
    widget.worldClockController?.addListener(_refresh);
    widget.todoController?.addListener(_refresh);
    widget.cameraController?.addListener(_refresh);
  }

  @override
  void dispose() {
    _cameraPath.dispose();
    _calendarSearch.dispose();
    _favouritesSearch.dispose();
    _zoneSearch.dispose();
    _timerDelay.dispose();
    _importText.dispose();
    _exportController.dispose();
    for (final controller in _webAppUrls.values) {
      controller.dispose();
    }
    widget.themeController.removeListener(_refresh);
    widget.faceController?.removeListener(_refresh);
    widget.calendarController?.removeListener(_refresh);
    widget.timerController?.removeListener(_refresh);
    widget.homeModularController?.removeListener(_refresh);
    widget.worldClockController?.removeListener(_refresh);
    widget.todoController?.removeListener(_refresh);
    widget.cameraController?.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _loadBatteryExempt() async {
    final exempt = await _kiosk.batteryExempt;
    if (mounted) {
      setState(() => _batteryExempt = exempt);
    }
  }

  Future<void> _loadHosts() async {
    final hosts = await widget.settings.getAllowedHosts();
    if (mounted) setState(() => _allowedHosts = hosts);
  }

  Future<void> _loadWebApps() async {
    final configs = <String, WebAppConfig>{};
    for (final spec in webAppSpecs) {
      configs[spec.id] = await widget.settings.getWebAppConfig(spec);
    }
    if (mounted) {
      setState(() {
        _webApps
        ..clear()
        ..addAll(configs);
        for (final spec in webAppSpecs) {
          // No saved address: prefill the same-computer
          // default as real, editable text, so only the
          // host part needs changing.
          _webAppUrls[spec.id]!.text =
              configs[spec.id]?.url ?? spec.defaultUrl;
        }
      });
    }
  }

  Future<void> _saveWebAppUrl(WebAppSpec spec) async {
    // Saving never refuses: a bare host gets http://
    // prepended, anything else is saved as typed with a
    // warning, and an empty field clears the address. The
    // app's load-error screen reports what the address does.
    final prepared = prepareWebAppUrl(
      _webAppUrls[spec.id]!.text,
      title: spec.title,
    );
    if (prepared.saved.isEmpty) {
      await widget.settings.clearWebAppUrl(spec);
    } else {
      await widget.settings.setWebAppUrl(spec, prepared.saved);
    }
    if (mounted) {
      setState(() {
        _webApps[spec.id] = WebAppConfig(
          enabled: _webApps[spec.id]?.enabled ?? false,
          url: prepared.saved.isEmpty ? null : prepared.saved,
        );
        _webAppUrls[spec.id]!.text =
            prepared.saved.isEmpty ? spec.defaultUrl : prepared.saved;
        _webAppErrors[spec.id] = prepared.warning;
      });
    }
  }

  Future<void> _loadCameraDashboard() async {
    final config = await widget.settings.getCameraDashboard();
    if (mounted) {
      setState(() {
        _cameraConfig = config;
        _cameraPath.text = config.path;
      });
    }
  }

  Future<void> _loadSavedSelections() async {
    final calendars = await widget.settings.getSelectedCalendarIds();
    final timer = await widget.settings.getTimerSettings();
    final nightHours = await widget.settings.getAodNightHours();
    final drawerBackground =
        await widget.settings.getAppsDrawerBackgroundColor();
    final drawerBackgroundMode =
        await widget.settings.getAppsDrawerBackgroundMode();
    final drawerBuiltInImage =
        await widget.settings.getAppsDrawerBuiltInImage();
    final drawerGridColumns =
        await widget.settings.getAppsDrawerGridColumns();
    final defaultReminderListId =
        await widget.settings.getDefaultReminderListId();
    final showCalendarName =
        await widget.settings.getShowCalendarName();
    final hardwareDimming =
        await widget.settings.getHardwareDimming();
    final proximityWake =
        await widget.settings.getProximityWake();
    if (!mounted) return;
    setState(() {
      _selectedCalendars = calendars;
      _timerEnabled = timer.enabled;
      _timerDelay.text = timer.delaySeconds.toString();
      _timerShowOthers = timer.showOthers;
      _aodNightHours = nightHours;
      _drawerBackgroundId = drawerBackground;
      _drawerBackgroundModeId = drawerBackgroundMode;
      _drawerBuiltInImageId = drawerBuiltInImage;
      _drawerGridColumns = drawerGridColumns;
      _defaultReminderListId = defaultReminderListId;
      _showCalendarName = showCalendarName;
      _hardwareDimming = hardwareDimming;
      _proximityWake = proximityWake;
    });
  }

  Future<void> _saveDefaultReminderList(String? entityId) async {
    await widget.settings.setDefaultReminderListId(entityId);
    if (mounted) setState(() => _defaultReminderListId = entityId);
  }

  Future<void> _saveDrawerBackground(String id) async {
    await widget.settings.setAppsDrawerBackgroundColor(id);
    if (mounted) setState(() => _drawerBackgroundId = id);
  }

  Future<void> _saveDrawerBackgroundMode(String id) async {
    await widget.settings.setAppsDrawerBackgroundMode(id);
    if (mounted) setState(() => _drawerBackgroundModeId = id);
  }

  Future<void> _saveDrawerBuiltInImage(String id) async {
    await widget.settings.setAppsDrawerBuiltInImage(id);
    if (mounted) setState(() => _drawerBuiltInImageId = id);
  }

  Future<void> _saveDrawerGridColumns(int columns) async {
    await widget.settings.setAppsDrawerGridColumns(columns);
    if (mounted) setState(() => _drawerGridColumns = columns);
  }

  Future<void> _saveAodNightHours(AodNightHours hours) async {
    setState(() => _aodNightHours = hours);
    await widget.settings.setAodNightHours(hours);
  }

  Future<void> _saveHardwareDimming(bool value) async {
    setState(() => _hardwareDimming = value);
    await widget.settings.setHardwareDimming(value);
  }

  Future<void> _saveProximityWake(bool value) async {
    setState(() => _proximityWake = value);
    await widget.settings.setProximityWake(value);
  }

  /// Import pasted backup JSON. The result
  /// message states exactly what happened — applied, reset
  /// to defaults, ignored — or why nothing changed, so a
  /// failed paste is never silent. Note: an import does not
  /// itself refresh in-memory controllers (theme, faces);
  /// the message asks the user to restart the
  /// app, which picks the imported values up.
  Future<void> _importBackup() async {
    final result =
        await widget.settings.importSettings(_importText.text.trim());
    if (!mounted) return;
    setState(() {
      if (result.malformed) {
        _importMessage =
            'Nothing imported: ${result.error ?? 'invalid backup.'}';
      } else {
        _importMessage = 'Imported ${result.applied} setting(s)'
            '${result.resetToDefault > 0 ? ', ${result.resetToDefault} reset to defaults' : ''}'
            '${result.unknown > 0 ? ', ${result.unknown} unknown ignored' : ''}. '
            'Restart the app to apply them.';
      }
    });
  }

  String _hourLabel(int hour) {
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return '$h ${hour < 12 ? 'AM' : 'PM'}';
  }

  Future<void> _saveCameraDashboard() async {
    final baseUrl = widget.haUrl;
    if (baseUrl == null) {
      setState(() {
        _cameraError = 'Set a Home Assistant address first.';
      });
      return;
    }
    try {
      final config = resolveCameraDashboardPath(_cameraPath.text, baseUrl);
      await widget.settings.setCameraDashboard(config);
      setState(() {
        _cameraConfig = config;
        _cameraError = null;
      });
    } on ArgumentError catch (error) {
      setState(() => _cameraError = error.message);
    }
  }

  Future<void> _removeHost(String host) async {
    await widget.settings.removeAllowedHost(host);
    await _loadHosts();
  }

  Future<void> _toggleCalendar(String id, bool selected) async {
    final next = Set<String>.of(_selectedCalendars);
    if (selected) {
      if (next.length >= 8) return;
      next.add(id);
    } else {
      next.remove(id);
    }
    setState(() => _selectedCalendars = next);
    widget.calendarController?.setSelectedCalendarIds(next);
    await widget.settings.setSelectedCalendarIds(next);
  }

  Future<void> _toggleFavourite(String id, bool selected) async {
    final controller = widget.homeModularController;
    if (controller == null) return;
    final next = List<String>.of(controller.favouriteIds);
    if (selected) {
      if (next.length >= 4) return;
      next.add(id);
    } else {
      next.remove(id);
    }
    controller.setFavouriteIds(next);
    await widget.settings.setHomeFavourites(next);
  }

  Future<void> _saveTimerDelay() async {
    final delay = int.tryParse(_timerDelay.text.trim());
    if (delay == null || delay < 0 || delay > 30) {
      setState(() => _timerError = 'Enter a timer delay 0–30 seconds.');
      return;
    }
    final timerSettings = TimerSettings(
      enabled: _timerEnabled,
      delaySeconds: delay,
      showOthers: _timerShowOthers,
    );
    await widget.settings.setTimerSettings(timerSettings);
    widget.timerController?.setShowOthers(_timerShowOthers);
    if (widget.timerSeize != null) {
      widget.timerSeize!.enabled = _timerEnabled;
      widget.timerSeize!.delay = Duration(seconds: delay);
    }
    if (widget.timerController != null && widget.faceController != null) {
      widget.faceController!.setAvailable(
        'timer',
        _timerEnabled && widget.timerController!.timers.isNotEmpty,
      );
    }
    if (mounted) setState(() => _timerError = null);
  }

  Future<void> _saveTimerToggles() async {
    // Toggles save only the toggles: the stored delay is kept
    // as-is, never rewritten from the delay box.
    final stored = await widget.settings.getTimerSettings();
    final timerSettings = TimerSettings(
      enabled: _timerEnabled,
      delaySeconds: stored.delaySeconds,
      showOthers: _timerShowOthers,
    );
    await widget.settings.setTimerSettings(timerSettings);
    widget.timerController?.setShowOthers(_timerShowOthers);
    if (widget.timerSeize != null) {
      widget.timerSeize!.enabled = _timerEnabled;
    }
    if (widget.timerController != null && widget.faceController != null) {
      widget.faceController!.setAvailable(
        'timer',
        _timerEnabled && widget.timerController!.timers.isNotEmpty,
      );
    }
  }

  bool _matches(String query, String name, String id) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return name.toLowerCase().contains(q) || id.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: widget.onClose,
          tooltip: 'Close settings',
        ),
      ),
      // Centered, max 640 wide: on a phone this is full width;
      // on a desktop window it stops the mobile list stretching
      // across the whole screen. This is the centered-container
      // option, not a modal — the screen, close, and save paths
      // are unchanged from the pre-Settings look.
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            children: [
            ..._homeSection(context),
            ..._webAppsSection(context),
            ..._themeFacesSection(context),
            ..._appsSection(context),
            ..._aodSection(context),
            ..._advancedSection(context),
            ],
          ),
        ),
      ),
    );
  }

  /// Home favourites candidates, in snapshot order: the climate
  /// tile first when one exists, then the accessories. The
  /// search filter applies to name and entity id.
  List<(String, String)> _favouriteCandidates() {
    final controller = widget.homeModularController;
    if (controller == null) return const [];
    final query = _favouritesSearch.text.trim();
    final candidates = <(String, String)>[];
    final climate = controller.climate;
    if (climate != null &&
        _matches(query, climate.name, climate.entityId)) {
      candidates.add((climate.entityId, climate.name));
    }
    for (final accessory in controller.accessories) {
      if (_matches(query, accessory.name, accessory.entityId)) {
        candidates.add((accessory.entityId, accessory.name));
      }
    }
    return candidates;
  }

  /// Drawer apps with their availability note. HA and Settings
  /// are always listed; the rest follow the same gating the
  /// drawer itself uses (face availability, with Find My gated
  /// on person/device_tracker entities). Doorbell has no app.
  /// This is an informational list, not a set of switches:
  /// toggling an app with no data would create a dead entry.
  List<(String, String)> _drawerApps(FaceController? faces) {
    String note(String id, String gatedNote) {
      if (faces == null) return gatedNote;
      return faces.isAvailable(id) ? 'In the drawer' : gatedNote;
    }

    return [
      ('Home Assistant', 'Always in the drawer'),
      ('Settings', 'Always in the drawer'),
      ('Timer', note('timer', 'Shows when a timer helper exists')),
      ('Weather', note('weather', 'Shows when a weather entity exists')),
      (
        'Calendar',
        note('calendar', 'Shows when a calendar entity exists'),
      ),
      ('Home', 'Always in the drawer'),
      (
        'Cameras',
        note('home-camera', 'Shows when a camera entity exists'),
      ),
      ('Media', note('media', 'Shows when a media player exists')),
      (
        'Reminders',
        note('reminders', 'Shows when a to-do list exists'),
      ),
      ('Alarms', 'Always in the drawer'),
      ('Photos', note('photos', 'Shows when a photo camera exists')),
      (
        'Find My',
        note(
          'find-my',
          'Shows when a person or device tracker exists. '
              'No map, zone name only.',
        ),
      ),
    ];
  }
}
