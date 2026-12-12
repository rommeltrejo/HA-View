import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'services/platform_info.dart' as platform_info;
import 'services/window_setup.dart';

import 'faces/clock_faces.dart';
import 'faces/face_registry.dart';
import 'faces/flow_face.dart';
import 'faces/home_camera_face.dart';
import 'faces/home_modular_face.dart';
import 'faces/home_modular_app.dart';
import 'faces/doorbell_face.dart';
import 'faces/find_my_face.dart';
import 'faces/alarm_face.dart';
import 'faces/photos_face.dart';
import 'faces/safety_face.dart';
import 'faces/world_clock_face.dart';
import 'faces/media_face.dart';
import 'faces/reminders_face.dart';
import 'faces/reminders_app.dart';
import 'faces/timer_face.dart';
import 'faces/calendar_face.dart';
import 'faces/calendar_app.dart';
import 'faces/weather_face.dart';
import 'faces/weather_app.dart';
import 'faces/web_app_face.dart';
import 'screens/apps_drawer_screen.dart';
import 'screens/world_clock_screen.dart';
import 'screens/first_run_wizard.dart';
import 'screens/settings_screen.dart';
import 'screens/setup_screen.dart';
import 'services/ambient_controller.dart';
import 'services/brightness_controller.dart';
import 'services/kiosk_platform.dart';
import 'services/heartbeat.dart';
import 'services/camera_dashboard.dart';
import 'services/context_policy.dart';
import 'services/face_controller.dart';
import 'services/settings_store.dart';
import 'services/shell_navigation.dart';
import 'services/app_theme.dart';
import 'services/theme_controller.dart';
import 'services/timer_controller.dart';
import 'services/timer_seize.dart';
import 'services/calendar_controller.dart';
import 'services/home_camera_controller.dart';
import 'services/home_modular_controller.dart';
import 'services/doorbell_controller.dart';
import 'services/find_my_controller.dart';
import 'services/alarm_controller.dart';
import 'services/alarm_sound.dart';
import 'services/photos_data.dart';
import 'services/safety_controller.dart';
import 'services/world_clock_controller.dart';
import 'services/media_controller.dart';
import 'services/todo_controller.dart';
import 'services/weather_controller.dart';
import 'services/web_app.dart';
import 'widgets/app_back_gestures.dart';
import 'widgets/dimmed_clock_aod.dart';
import 'widgets/face_navigator.dart';
import 'widgets/far_face_view.dart';
import 'widgets/live_activity_chips.dart';
import 'widgets/persistent_web_views.dart';

part 'shell_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (platform_info.isWindows || platform_info.isMacOS) {
    await setupDesktopWindow();
  }
  final settings = SettingsStore();
  final savedUrl = await settings.getHaUrl();
  final themeController = ThemeController(settings: settings);
  // Load before the first frame so the saved theme applies immediately
  // instead of flashing from Automatic.
  await themeController.load();
  final faceController = await _buildFaceController(settings);
  final (timerController, timerSeize) = await _buildTimer(
    settings,
    faceController,
  );
  final weatherController = await _buildWeather(settings, faceController);
  final calendarController = await _buildCalendar(settings, faceController);
  final (
    homeModularController,
    homeCameraController,
    mediaController,
    todoController,
  ) = await _buildHome(
    settings,
    faceController,
  );
  final (findMyController, doorbellController, safetyController) =
      await _buildSafety(settings, faceController);
  final worldClockController = await _buildWorldClock(settings);
  final (alarmController, alarmSound) = await _buildAlarms(settings);
  final ambientController = _buildAmbient();
  final contextPolicy = await settings.getContextPolicy();
  final cameraDashboard = await settings.getCameraDashboard();
  runApp(
    HaViewApp(
      settings: settings,
      themeController: themeController,
      faceController: faceController,
      timerController: timerController,
      timerSeize: timerSeize,
      weatherController: weatherController,
      calendarController: calendarController,
      homeModularController: homeModularController,
      homeCameraController: homeCameraController,
      mediaController: mediaController,
      todoController: todoController,
      findMyController: findMyController,
      doorbellController: doorbellController,
      safetyController: safetyController,
      worldClockController: worldClockController,
      alarmController: alarmController,
      alarmSound: alarmSound,
      ambientController: ambientController,
      initialUrl: savedUrl,
      initialContextPolicy: contextPolicy,
      initialCameraDashboard: cameraDashboard,
    ),
  );
}

/// The Home swipe faces, their saved order/pin, and the start face:
/// the pinned face if one is pinned, else the first face in Home
/// swipe order. Home is the start, not the HA app.
/// Restart goes to Home; HA is opened from the Apps Drawer.
Future<FaceController> _buildFaceController(SettingsStore settings) async {
  final faceController = FaceController(
    settings: settings,
    idleFaces: const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'clock2', title: 'Analog Clock'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
      IdleFaceInfo(id: 'timer', title: 'Timer'),
      IdleFaceInfo(id: 'weather', title: 'Weather'),
      IdleFaceInfo(id: 'calendar', title: 'Calendar'),
      IdleFaceInfo(id: 'home-modular', title: 'Home'),
      IdleFaceInfo(id: 'home-camera', title: 'Cameras'),
      IdleFaceInfo(id: 'media', title: 'Media'),
      IdleFaceInfo(id: 'reminders', title: 'Reminders'),
      // Find My is NOT a Home face anymore — it is
      // an Apps Drawer app only (see the drawer list and the
      // app screen below). It stays out of Home swipe order
      // even when person/device_tracker entities exist.
      IdleFaceInfo(id: 'doorbell', title: 'Doorbell'),
      IdleFaceInfo(id: 'safety', title: 'Safety'),
      IdleFaceInfo(id: 'world-clock', title: 'World Clock'),
      IdleFaceInfo(id: 'alarms', title: 'Alarms'),
      // NO 'live-activities' entry — Live
      // Activities are chips on the current face now, not a
      // Home swipe face (same pattern as Upcoming in
      // face/app pairs). Its selectors/controllers live on in
      // LiveActivityChips. Removing the entry also removes it
      // from the Settings Faces list, which is built from this
      // same list; a stored swipe order that still contains
      // 'live-activities' falls back to registry order (see
      // FaceController.homeOrder), so no migration is needed.
      IdleFaceInfo(id: 'photos', title: 'Photos'),
    ],
  );
  await faceController.load();
  if (faceController.pinnedId != null) {
    faceController.goToFace(faceController.pinnedId!);
  } else {
    final homes = faceController.homeFaces;
    if (homes.isNotEmpty) {
      faceController.goToFace(homes.first.id);
    }
  }
  return faceController;
}

/// Timers: the controller, the auto-show seizer, and the saved
/// timer settings. Timer gating (desktop rule): the Timer face
/// shows in Home when a timer helper exists at all, if the timer
/// face is enabled. Auto-showing is separate and live-only:
/// TimerSeize only seizes on an active or paused timer.
Future<(TimerController, TimerSeize)> _buildTimer(
  SettingsStore settings,
  FaceController faceController,
) async {
  final timerController = TimerController();
  final timerSeize = TimerSeize(faces: faceController, timers: timerController);
  timerController.addListener(() {
    faceController.setAvailable(
      'timer',
      timerSeize.enabled && timerController.timers.isNotEmpty,
    );
  });
  final timerSettings = await settings.getTimerSettings();
  timerController.setShowOthers(timerSettings.showOthers);
  timerSeize.enabled = timerSettings.enabled;
  timerSeize.delay = Duration(seconds: timerSettings.delaySeconds);
  return (timerController, timerSeize);
}

/// Weather: restores the picked weather entity (null = auto-pick)
/// and saves every later pick, like worldClockZones.
/// Availability gating: weather hides from Home until a
/// weather entity exists.
Future<WeatherController> _buildWeather(
  SettingsStore settings,
  FaceController faceController,
) async {
  final weatherController = WeatherController();
  weatherController.setPickedEntityId(await settings.getWeatherEntityId());
  weatherController.addListener(() {
    faceController.setAvailable('weather', weatherController.current != null);
    unawaited(settings.setWeatherEntityId(weatherController.pickedEntityId));
  });
  return weatherController;
}

/// Calendar: restores the picked calendars. Availability gating:
/// calendar hides from Home until calendar entities exist.
/// Upcoming is not a Home face anymore (it is the
/// Calendar app's Agenda tab), so there is no upcoming
/// availability to set.
Future<CalendarController> _buildCalendar(
  SettingsStore settings,
  FaceController faceController,
) async {
  final calendarController = CalendarController();
  calendarController.setSelectedCalendarIds(
    await settings.getSelectedCalendarIds(),
  );
  calendarController.addListener(() {
    final available = calendarController.entities.isNotEmpty;
    faceController.setAvailable('calendar', available);
  });
  return calendarController;
}

/// Home, Cameras, Media, Reminders: each hides from Home until
/// its entity exists — except Home Modular, which desktop never
/// gates: its sections render greyed out when no device exists,
/// and the face shows once HA data has loaded. Photos gates on
/// the same camera feed as the Cameras face.
Future<
  (HomeModularController, HomeCameraController, MediaController, TodoController)
>
_buildHome(SettingsStore settings, FaceController faceController) async {
  final homeModularController = HomeModularController();
  homeModularController.setFavouriteIds(await settings.getHomeFavourites());
  final homeCameraController = HomeCameraController();
  final mediaController = MediaController();
  final todoController = TodoController();
  homeCameraController.addListener(() {
    faceController.setAvailable('home-camera', homeCameraController.available);
    faceController.setAvailable(
      'photos',
      photoCamera(homeCameraController.cameras) != null,
    );
  });
  mediaController.addListener(() {
    faceController.setAvailable('media', mediaController.available);
  });
  todoController.addListener(() {
    faceController.setAvailable('reminders', todoController.available);
  });
  return (
    homeModularController,
    homeCameraController,
    mediaController,
    todoController,
  );
}

/// Find My, Doorbell, Safety: each hides from Home until its
/// entity exists. The Find My gating is drawer
/// gating now, not Home gating — Find My is listed in the drawer
/// exactly when a person/device_tracker entity exists, and never
/// in Home.
Future<(FindMyController, DoorbellController, SafetyController)> _buildSafety(
  SettingsStore settings,
  FaceController faceController,
) async {
  final findMyController = FindMyController();
  findMyController.addListener(() {
    faceController.setAvailable('find-my', findMyController.available);
  });
  final doorbellController = DoorbellController();
  doorbellController.addListener(() {
    faceController.setAvailable('doorbell', doorbellController.available);
  });
  final safetyController = SafetyController();
  safetyController.addListener(() {
    faceController.setAvailable('safety', safetyController.available);
  });
  return (findMyController, doorbellController, safetyController);
}

/// World Clock: restores the saved zones and saves every later
/// change.
Future<WorldClockController> _buildWorldClock(SettingsStore settings) async {
  final worldClockController = WorldClockController();
  worldClockController.setZones(await settings.getWorldClockZones());
  worldClockController.addListener(() {
    unawaited(settings.setWorldClockZones(worldClockController.zones));
  });
  return worldClockController;
}

/// Alarms: restores the saved alarms and snoozes, and saves every
/// later change. Alarms and timers alert only while the app is
/// open: the looping tone (see AlarmSound) is owned by main() and
/// passed to the app shell, which wires it to the alarm
/// controller. There is no OS scheduling — nothing fires
/// with the app closed.
Future<(AlarmController, AlarmSound)> _buildAlarms(
  SettingsStore settings,
) async {
  final alarmController = AlarmController();
  alarmController.setAlarms(await settings.getAlarms());
  alarmController.setSnoozes(await settings.getAlarmSnoozes());
  final alarmSound = AlarmSound();
  alarmController.addListener(() {
    unawaited(settings.setAlarms(alarmController.alarms));
    unawaited(settings.setAlarmSnoozes(alarmController.snoozes));
  });
  return (alarmController, alarmSound);
}

/// Ambient: far/near/AOD derived from idle time. Started once;
/// the shell listens to it and picks the Home presentation (near
/// face, far view, or dimmed Clock AOD). Nothing about it is
/// persisted.
AmbientController _buildAmbient() {
  final ambientController = AmbientController();
  ambientController.start();
  return ambientController;
}

/// Root : setup when no address is saved, otherwise
/// Home (the current face). The Apps Drawer holds the apps — HA
/// and Settings — and is opened by swiping up from Home; swipe
/// down and left-edge-back return to Home. There is no chooser
/// navigation anymore, and no timer ever switches faces on its own.
///
/// Settings is reached from setup, from the HA app load-error
/// screen, and as an app from the Apps Drawer. A
/// fresh install shows the first-run wizard instead of plain
/// setup, and face show/hide and order live in Settings itself
/// (there is no separate Face Settings screen anymore). There
/// is deliberately no floating button over the HA app.
class HaViewApp extends StatefulWidget {
  const HaViewApp({
    super.key,
    required this.settings,
    required this.themeController,
    required this.faceController,
    required this.timerController,
    required this.timerSeize,
    required this.weatherController,
    required this.calendarController,
    required this.homeModularController,
    required this.homeCameraController,
    required this.mediaController,
    required this.todoController,
    required this.findMyController,
    required this.doorbellController,
    required this.safetyController,
    required this.worldClockController,
    required this.alarmController,
    required this.alarmSound,
    required this.ambientController,
    required this.initialUrl,
    required this.initialContextPolicy,
    required this.initialCameraDashboard,
  });

  final SettingsStore settings;
  final ThemeController themeController;
  final FaceController faceController;
  final TimerController timerController;
  final TimerSeize timerSeize;
  final WeatherController weatherController;
  final CalendarController calendarController;
  final HomeModularController homeModularController;
  final HomeCameraController homeCameraController;
  final MediaController mediaController;
  final TodoController todoController;
  final FindMyController findMyController;
  final DoorbellController doorbellController;
  final SafetyController safetyController;
  final WorldClockController worldClockController;
  final AlarmController alarmController;

  /// The looping tone (plays while the app is open), owned by
  /// main() and wired up in the state below. Alarms and timers
  /// alert only while the app is open — there is no OS
  /// scheduling, nothing fires with the app closed.
  final AlarmSound alarmSound;

  /// Ambient controller (far/near/AOD), owned by
  /// main() and listened to by the shell's ListenableBuilder.
  final AmbientController ambientController;

  final String? initialUrl;
  final ContextPolicy initialContextPolicy;
  final CameraDashboardConfig initialCameraDashboard;

  @override
  State<HaViewApp> createState() => _HaViewAppState();
}

class _HaViewAppState extends State<HaViewApp> {
  String? _currentUrl;
  String? _setupInitialUrl;

  /// App-screen state lives in [ShellNavigation]: Home (the
  /// current face) is the default, exactly one app screen
  /// shows at a time, and back returns to the screen the app
  /// was opened from. Face show/hide and order live in the
  /// Settings app itself.
  final ShellNavigation _nav = ShellNavigation();

  /// The first-run wizard, shown once on a fresh install (no
  /// saved address at startup) instead of setup.
  bool _showWizard = false;

  /// True once this install has ever had an address: a fresh
  /// install (no address at startup) gets the wizard once;
  /// changing the address later goes through plain setup.
  bool _everConfigured = false;

  /// Keeps the wizard's step across the login moment: saving the
  /// address mounts the HA app behind the wizard (the Stack in
  /// build), which reparents the wizard — a GlobalKey keeps its
  /// state (faces step, not back to login) across that move.
  final GlobalKey _wizardKey = GlobalKey();

  /// Saved web app configuration by id, reloaded whenever
  /// Settings closes (where the switches and addresses live).
  final Map<String, WebAppConfig> _webApps = {};

  /// Prefill for a web app's setup after Change address.
  final Map<String, String> _webAppSetupInitialUrl = {};

  /// Internal back steps for the open app (Reminders list ->
  /// overview, enlarged camera -> grid, Weather menu ->
  /// closed). The app registers its current step here; the
  /// shell asks it before leaving the app, so back behaves
  /// like a real back button: internal step first, then the
  /// Apps Drawer menu.
  final AppBackController _appBackController = AppBackController();
  Timer? _alarmTimer;

  /// AOD night hours for the dimmed Clock,
  /// reloaded whenever Settings closes (where they are edited).
  AodNightHours _aodNightHours = AodNightHours.defaults;
  String _drawerBackgroundId = AppsDrawerBackground.defaultId;
  int _drawerGridColumns = 5;

  /// Roadmap 5: drawer background mode + picked built-in
  /// image, reloaded whenever Settings closes (where they
  /// are picked). Defaults keep the pastel until the user
  /// picks Built-in images or Album.
  String _drawerBackgroundModeId = DrawerBackgroundMode.defaultId;
  String _drawerBuiltInImageId = DrawerBuiltInImage.defaultId;

  /// Reminders: the stored default list id, or null for
  /// first list. Reloaded whenever Settings closes.
  String? _defaultReminderListId;

  /// Calendar app: show the calendar name on event rows,
  /// opt-in, off by default. Reloaded whenever Settings closes.
  bool _showCalendarName = false;

  /// Kiosk duties owned by the shell: hardware dimming for
  /// the AOD and proximity wake, both reloaded whenever
  /// Settings closes (where their toggles live).
  final KioskPlatform _kioskPlatform = MethodChannelKioskPlatform();
  final HeartbeatWriter _heartbeat = HeartbeatWriter();
  late final BrightnessController _brightness =
      BrightnessController(_kioskPlatform);
  StreamSubscription<bool>? _proximitySub;
  bool _proximityWakeEnabled = true;
  late ContextEvaluator _contextEvaluator;
  final CameraDashboardNavigator _cameraNavigator = CameraDashboardNavigator();
  late CameraDashboardConfig _cameraDashboard;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.initialUrl;
    _everConfigured = widget.initialUrl != null;
    _showWizard = !_everConfigured;
    _contextEvaluator = ContextEvaluator(policy: widget.initialContextPolicy);
    _cameraDashboard = widget.initialCameraDashboard;
    _loadAodNightHours();
    _loadKioskSettings();
    // Kiosk duties are app-wide, not per-face: the screen
    // stays awake and immersive whichever face or app is
    // showing.
    WakelockPlus.enable();
    if (platform_info.isMobile) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    _heartbeat.start();
    widget.ambientController.addListener(_onAmbientChanged);
    _proximitySub = _kioskPlatform.proximityNear.listen((near) {
      if (_proximityWakeEnabled) {
        widget.ambientController.setProximityNear(near);
      }
    });
    _loadDrawerBackground();
    _loadDefaultReminderList();
    _loadShowCalendarName();
    _loadWebApps();
    // Local alarms: when one becomes due, switch to the Alarms
    // face so its full-screen alert shows, unless the user is in
    // an app screen (drawer, HA, settings) or a face is pinned (a
    // pin is an explicit lock and is not overridden by an alarm).
    // This is an alarm-due alert, not idle/schedule/rotation
    // auto-switching: the latter was removed, this stays.
    _alarmTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      // The tone plays whenever an alarm is firing, even while
      // the user is in an app screen — the visual alert waits
      // on the Alarms face, but the sound does not.
      _updateAlertSound();
      final controller = widget.faceController;
      if (_nav.showDrawer ||
          _nav.showHa ||
          _nav.showSettings ||
          _showWizard ||
          _nav.openAppId != null ||
          _nav.openWebAppId != null ||
          controller.isPinned ||
          controller.currentId == 'alarms') {
        return;
      }
      if (widget.alarmController.activeAlarmAt(DateTime.now()) != null) {
        controller.goToFace('alarms');
      }
    });
    widget.alarmController.addListener(_onAlarmsChanged);
    widget.timerController.addListener(_onTimersChanged);
    // Key activity counts as near, observed globally instead
    // of through an autofocused shell Focus: a shell focus
    // node that owns keyboard focus fights the HA WebView's
    // native focus on Windows and typing in the dashboard
    // (the HA login password) loses focus. The handler
    // never consumes the event, so keys still reach the
    // focused control — Flutter text fields and the WebView
    // alike. Dashboard keys never reach Flutter at all;
    // they arrive via the activity bridge instead.
    HardwareKeyboard.instance.addHandler(_onKeyActivity);
    _updateAlertSound();
  }

  bool _onKeyActivity(KeyEvent event) {
    widget.ambientController.recordActivity();
    return false;
  }

  /// Any alarm change updates the tone: a firing alarm loops
  /// the tone, anything else stops it. Persistence lives in
  /// main()'s listener.
  void _onAlarmsChanged() {
    _updateAlertSound();
  }

  /// Any timer change updates the tone. A finished timer shows
  /// the Timer face's Done screen, under the same guards as
  /// the alarm alert: not while the user is in an app screen
  /// (drawer, HA, settings) or a face is pinned.
  void _onTimersChanged() {
    _updateAlertSound();
    if (widget.timerController.finished.isNotEmpty) {
      final controller = widget.faceController;
      if (_nav.showDrawer ||
          _nav.showHa ||
          _nav.showSettings ||
          _showWizard ||
          _nav.openAppId != null ||
          _nav.openWebAppId != null ||
          controller.isPinned ||
          controller.currentId == 'timer') {
        return;
      }
      controller.goToFace('timer');
    }
  }

  /// The alert tone loops while an alarm is firing or a timer
  /// has finished and not been dismissed, and stops otherwise.
  /// One tone serves both: dismissing the last alert of either
  /// kind stops it, and an alert of either kind (re)starts it.
  void _updateAlertSound() {
    final alerting =
        widget.alarmController.activeAlarmAt(DateTime.now()) != null ||
        widget.timerController.finished.isNotEmpty;
    if (alerting) {
      unawaited(widget.alarmSound.start());
    } else {
      unawaited(widget.alarmSound.stop());
    }
  }

  void _onAmbientChanged() {
    unawaited(
      _brightness.applyMode(
        widget.ambientController.mode,
        isNight: _aodNightHours.isNightAt(DateTime.now()),
      ),
    );
  }

  Future<void> _loadKioskSettings() async {
    final dimming = await widget.settings.getHardwareDimming();
    final proximity = await widget.settings.getProximityWake();
    if (!mounted) return;
    _brightness.enabled = dimming;
    _proximityWakeEnabled = proximity;
    if (!proximity) {
      widget.ambientController.setProximityNear(false);
    }
    _onAmbientChanged();
  }

  Future<void> _loadAodNightHours() async {
    final hours = await widget.settings.getAodNightHours();
    if (mounted) setState(() => _aodNightHours = hours);
  }

  Future<void> _loadDrawerBackground() async {
    final id = await widget.settings.getAppsDrawerBackgroundColor();
    final columns = await widget.settings.getAppsDrawerGridColumns();
    final mode = await widget.settings.getAppsDrawerBackgroundMode();
    final builtInImage = await widget.settings.getAppsDrawerBuiltInImage();
    if (mounted) {
      setState(() {
        _drawerBackgroundId = id;
        _drawerGridColumns = columns;
        _drawerBackgroundModeId = mode;
        _drawerBuiltInImageId = builtInImage;
      });
    }
  }

  Future<void> _loadDefaultReminderList() async {
    final id = await widget.settings.getDefaultReminderListId();
    if (mounted) setState(() => _defaultReminderListId = id);
  }

  Future<void> _loadShowCalendarName() async {
    final value = await widget.settings.getShowCalendarName();
    if (mounted) setState(() => _showCalendarName = value);
  }

  @override
  void dispose() {
    widget.ambientController.removeListener(_onAmbientChanged);
    _heartbeat.dispose();
    _proximitySub?.cancel();
    _brightness.dispose();
    WakelockPlus.disable();
    HardwareKeyboard.instance.removeHandler(_onKeyActivity);
    widget.alarmController.removeListener(_onAlarmsChanged);
    widget.timerController.removeListener(_onTimersChanged);
    widget.timerSeize.dispose();
    widget.ambientController.dispose();
    _alarmTimer?.cancel();
    super.dispose();
  }

  /// Navigate to [dest], remembering the current screen as
  /// back's return target.
  void _navigateTo(String dest) {
    if (dest == _nav.currentDest) return;
    _appBackController.clear();
    setState(() => _nav.navigateTo(dest));
  }

  /// Home: close every app screen, leaving the current face
  /// showing, and forget the return stack. Called by
  /// swipe-down from Home itself (a no-op there), by back
  /// from the Apps Drawer, and by the HA two-finger swipe.
  void _goHome() {
    _appBackController.clear();
    setState(_nav.goHome);
  }

  /// Back from an app (or Settings): a real back button.
  /// The app's internal back step runs first (Reminders
  /// list -> overview, enlarged camera -> grid, Weather
  /// menu -> closed); with no internal step, back returns
  /// to the screen the app was opened from.
  void _backFromApp() {
    if (_appBackController.handleBack()) return;
    _appBackController.clear();
    setState(
      () => _nav.applyDest(_nav.backTarget(hasUrl: _currentUrl != null)),
    );
  }

  /// Apps Drawer: swipe up from Home opens it; the HA
  /// long-press opens it from the dashboard.
  void _openDrawer() => _navigateTo('drawer');

  /// HA app, from the drawer (or from a camera-dashboard shortcut).
  /// The HA WebView itself is not recreated here: it is the Stack's
  /// fixed first child (see build), mounted once a URL exists, so
  /// opening the app just reveals it and closing it just covers it.
  void _openHaApp() => _navigateTo('ha');

  /// Settings app, from the drawer, the HA error screen, or
  /// setup.
  void _openSettingsApp() => _navigateTo('settings');

  /// Open a Face + App pair's app from its face tile or from
  /// the Apps Drawer. Closes every other screen.
  void _openApp(String id) => _navigateTo('app:$id');

  /// Web app (Hermes, OpenClaw), from the Apps Drawer.
  void _openWebApp(String id) => _navigateTo('webapp:$id');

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
      });
    }
  }

  /// Change a web app's address: clear the saved one and fall
  /// back to its setup, prefilled with the old address.
  Future<void> _editWebAppAddress(WebAppSpec spec) async {
    final old = _webApps[spec.id]?.url;
    await widget.settings.clearWebAppUrl(spec);
    if (old != null) _webAppSetupInitialUrl[spec.id] = old;
    await _loadWebApps();
  }

  /// A fresh entity-state sample from the HA app WebView.
  /// Context rules no longer switch faces on their
  /// own — the sample is only recorded in the evaluator.
  /// The UI that edited the policy was removed, so a
  /// stored policy is never edited in the app anymore. Home
  /// stays on the picked face until the user swipes, regardless
  /// of entity state.
  void _applyContextSample(Map<String, String> sample) {
    _contextEvaluator.accept(sample);
  }

  /// Dashboard interaction from the HA app: this
  /// is Ambient activity — a touch inside the dashboard counts
  /// as near, exactly like a touch on a face, so HA use resets
  /// the far/AOD idle clocks. (This was once a no-op
  /// because there was no idle presentation to reset.)
  void _onDashboardActivity() {
    widget.ambientController.recordActivity();
  }

  Future<void> _editAddress() async {
    final old = _currentUrl;
    await widget.settings.clearHaUrl();
    setState(() {
      _currentUrl = null;
      _setupInitialUrl = old;
      _nav.resetForSetup();
    });
  }

  void _update(void Function() change) {
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.themeController,
        widget.faceController,
        // Rebuilds Home exactly when the Ambient
        // mode changes (near -> far -> AOD) or activity wakes it.
        widget.ambientController,
      ]),
      builder: (context, _) {
        final theme = widget.themeController;
        final faces = widget.faceController;
        Widget home;
        var homeIsHaFace = false;
        var webAppUncovered = false;
        if (_nav.showDrawer) {
          // Face + App pair drawer apps, in face order, listed only
          // when their data exists (no dead entries). Doorbell
          // is deliberately absent: it has no app — its feed
          // lives in the Home Camera app. The drawer adds
          // Find My here (app only, never a Home face), gated
          // on person/device_tracker entities like the rest.
          // Web apps sit right after Home Assistant: enabled
          // in Settings, each opens its own web UI.
          final webAppEntries = [
            for (final spec in webAppSpecs)
              if (_webApps[spec.id]?.enabled ?? false)
                AppDrawerEntry(
                  id: 'webapp-${spec.id}',
                  label: spec.title,
                  icon: spec.id == 'hermes'
                      ? Icons.psychology_outlined
                      : Icons.smart_toy_outlined,
                  onTap: () => _openWebApp(spec.id),
                ),
          ];
          final drawerApps =
              [
                    ('timer', 'Timer', Icons.timer),
                    ('weather', 'Weather', Icons.wb_sunny),
                    ('calendar', 'Calendar', Icons.calendar_month),
                    ('home-modular', 'Home', Icons.home_outlined),
                    ('home-camera', 'Cameras', Icons.videocam),
                    ('media', 'Media', Icons.music_note),
                    ('reminders', 'Reminders', Icons.checklist),
                    ('alarms', 'Alarms', Icons.alarm),
                    ('world-clock', 'World Clock', Icons.public),
                    ('photos', 'Photos', Icons.photo_library),
                    ('find-my', 'Find My', Icons.person_search),
                  ]
                .where((entry) => faces.isAvailable(entry.$1))
                .map(
                    (entry) => AppDrawerEntry(
                      id: entry.$1,
                      label: entry.$2,
                      icon: entry.$3,
                      onTap: () => _openApp(entry.$1),
                    ),
                  )
                .toList();
          home = AppsDrawerScreen(
            onOpenHa: _openHaApp,
            onOpenSettings: _openSettingsApp,
            onBackToHome: _goHome,
            apps: [...webAppEntries, ...drawerApps],
            backgroundId: _drawerBackgroundId,
            backgroundModeId: _drawerBackgroundModeId,
            builtInImageId: _drawerBuiltInImageId,
            cameraController: widget.homeCameraController,
            gridColumns: _drawerGridColumns,
          );
        } else if (_nav.openWebAppId != null) {
          // Web app: with an address saved it IS a Stack child
          // (see below), so it needs no foreground. Without
          // one, its setup shows as the foreground, with the
          // usual back gestures.
          final spec = webAppSpecById(_nav.openWebAppId!)!;
          if (_webApps[spec.id]?.hasUrl ?? false) {
            home = const SizedBox.shrink();
            webAppUncovered = true;
          } else {
            home = AppBackGestures(
              onBack: _backFromApp,
              child: _webAppWidget(spec),
            );
          }
        } else if (_nav.openAppId != null) {
          // App screen: back (chevron, swipe down, or
          // left-edge swipe) runs the app's internal back
          // step first, then returns to where the app was
          // opened from — its face, the Apps Drawer menu,
          // or the app that opened it — like a real back
          // button.
          home = AppBackGestures(
            onBack: _backFromApp,
            child: _appWidget(_nav.openAppId!),
          );
        } else if (_nav.showHa) {
          // The HA app IS the Stack's first child (see below), so
          // it needs no foreground: homeIsHaFace leaves it uncovered.
          home = const SizedBox.shrink();
          homeIsHaFace = true;
        } else if (_showWizard) {
          // First-run wizard (fresh install only):
          // login, pick faces, pick favourites, done. The
          // wizard's GlobalKey keeps its step when saving the
          // address mounts the HA app behind it (see _wizardKey).
          home = FirstRunWizard(
            key: _wizardKey,
            settings: widget.settings,
            faceController: faces,
            homeModularController: widget.homeModularController,
            onUrlSaved: (url) => _update(() => _currentUrl = url),
            onFavouritesChanged: (ids) {
              unawaited(widget.settings.setHomeFavourites(ids));
            },
            onDone: () async {
              await widget.settings.setHomeFavourites(
                widget.homeModularController.favouriteIds,
              );
              _update(() {
                _showWizard = false;
                _everConfigured = true;
              });
            },
          );
        } else if (_nav.showSettings) {
          // Settings is an app: swipe down or left-edge swipe
          // goes back to where it was opened from, like its
          // close button.
          // Face show/hide and swipe order live in
          // this screen (Faces in Home); there is no separate
          // Face Settings screen anymore.
          home = AppBackGestures(
            onBack: _backFromApp,
            child: SettingsScreen(
              settings: widget.settings,
              themeController: theme,
              haUrl: _currentUrl,
              onClose: () async {
                // A camera dashboard path may have been saved or
                // cleared; reload it so the camera faces gate the
                // shortcut button correctly. AOD night hours
                // may also have changed; reload those too.
                final config = await widget.settings.getCameraDashboard();
                final nightHours = await widget.settings.getAodNightHours();
                unawaited(_loadKioskSettings());
                final drawerBackground = await widget.settings
                  .getAppsDrawerBackgroundColor();
                final drawerGridColumns = await widget.settings
                  .getAppsDrawerGridColumns();
                final drawerBackgroundMode = await widget.settings
                  .getAppsDrawerBackgroundMode();
                final drawerBuiltInImage = await widget.settings
                  .getAppsDrawerBuiltInImage();
                final defaultReminderListId = await widget.settings
                  .getDefaultReminderListId();
                final showCalendarName = await widget.settings
                  .getShowCalendarName();
                final webApps = <String, WebAppConfig>{};
                for (final spec in webAppSpecs) {
                  webApps[spec.id] = await widget.settings
                    .getWebAppConfig(spec);
                }
                if (mounted) {
                  setState(() {
                    _cameraDashboard = config;
                    _aodNightHours = nightHours;
                    _drawerBackgroundId = drawerBackground;
                    _drawerGridColumns = drawerGridColumns;
                    _drawerBackgroundModeId = drawerBackgroundMode;
                    _drawerBuiltInImageId = drawerBuiltInImage;
                    _defaultReminderListId = defaultReminderListId;
                    _showCalendarName = showCalendarName;
                    _webApps
                    ..clear()
                    ..addAll(webApps);
                  });
                }
                // Closing Settings is a back press: return
                // to wherever it was opened from (the Apps
                // Drawer menu, the HA error screen, or setup
                // before any address exists).
                _backFromApp();
              },
              onEditAddress: _editAddress,
              faceController: faces,
              calendarController: widget.calendarController,
              timerController: widget.timerController,
              timerSeize: widget.timerSeize,
              homeModularController: widget.homeModularController,
              worldClockController: widget.worldClockController,
              todoController: widget.todoController,
              cameraController: widget.homeCameraController,
            ),
          );
        } else if (_currentUrl == null) {
          home = SetupScreen(
            settings: widget.settings,
            initialUrl: _setupInitialUrl,
            onSaved: (url) => _update(() => _currentUrl = url),
            onSettings: _openSettingsApp,
          );
        } else {
          // Home, ambient presentation: the presentation depends
          // on idle time, but the FACE underneath never changes
          // — far and AOD are presentations of the current face
          // / clock, not face switches, and waking returns to
          // that same face in full detail.
          //
          // - near: the current face in full detail, with Live
          //   Activity chips above it (tap a chip -> its app).
          // - far: big clock + face title + at most 2
          //   essentials. Any tap wakes to near (the same face).
          // - aod: dimmed Clock only, drifting, warm and
          //   low-luminance, never dark. Any tap wakes to near.
          // Far/AOD replace the face widget entirely while they
          // show, so a wake tap cannot also press a face
          // control underneath — there is nothing underneath
          // to press, and both covers are opaque detectors.
          final now = DateTime.now();
          final ambientMode = widget.ambientController.modeAt(now);
          final currentFaceId = faces.currentId ?? 'clock1';
          if (ambientMode == AmbientMode.aod) {
            home = DimmedClockAod(
              drift: widget.ambientController.driftAt(now),
              isNight: _aodNightHours.isNightAt(now),
              onWake: () => widget.ambientController.recordActivity(),
            );
          } else if (ambientMode == AmbientMode.far) {
            var title = 'Clock';
            for (final face in faces.idleFaces) {
              if (face.id == currentFaceId) title = face.title;
            }
            home = FarFaceView(
              title: title,
              essentials: farEssentialsFor(
                currentFaceId,
                timers: widget.timerController,
                media: widget.mediaController,
                calendar: widget.calendarController,
                weather: widget.weatherController,
                homeModular: widget.homeModularController,
                todos: widget.todoController,
                alarms: widget.alarmController,
                now: now,
              ),
              onWake: () => widget.ambientController.recordActivity(),
            );
          } else {
            // Near: the current face. FaceNavigator handles
            // swipe through faces, swipe up to the drawer, and
            // swipe down to Home (a no-op here, since this
            // already is Home).
            home = Column(
              children: [
                LiveActivityChips(
                  timerController: widget.timerController,
                  mediaController: widget.mediaController,
                  calendarController: widget.calendarController,
                  onOpenApp: _openApp,
                ),
                Expanded(
                  child: FaceNavigator(
                    faceController: faces,
                    // Faces with internal scroll keep their
                    // two-finger drag and scroll behaviour;
                    // single-finger horizontal drags still
                    // switch faces, and vertical drags still
                    // scroll the face, by gesture direction.
                    // The Calendar glance has no
                    // internal scroll, so it leaves this set
                    // (Upcoming keeps it).
                    requiresTwoFingerDrag: const {
                      'home-modular',
                      'home-camera',
                    }.contains(faces.currentId),
                    onSwipeUp: _openDrawer,
                    onSwipeDown: _goHome,
                    child: _idleFaceWidget(currentFaceId),
                  ),
                ),
              ],
            );
          }
        }
        // Keep the HA WebView alive: the HA app is always
        // Stack child 0 once a URL exists, with any other screen
        // (a Home face, the drawer, settings) as a full-screen
        // foreground on top of it. That fixed position is what
        // keeps its state — and its WebView — alive across
        // switches: moving it between different parents would
        // dispose and recreate it, which is exactly the reload
        // this fixes. The foreground fully covers it, so it
        // never shows through or takes touches while another
        // screen is on top, and returning to HA just reveals
        // an already-loaded dashboard. This also keeps the
        // app's adapters, theme push, and camera dashboard
        // binding alive across screen changes, so face data in
        // Home stays current while the HA app runs behind it.
        final Widget screen;
        final mountedWebApps = [
          for (final spec in webAppSpecs)
            if (_webApps[spec.id]?.hasUrl ?? false) spec,
        ];
        if (_currentUrl != null || mountedWebApps.isNotEmpty) {
          // Opaque ground under every foreground screen: a
          // screen whose root shrinks to its content (the Home
          // Modular tiles did) must never let the HA dashboard
          // show through below it (reported on Windows,
          // 2026-12-05). Screens paint their own backgrounds
          // over this; it only fills what they leave.
          final backdropDark = theme.resolved == ThemeMode.dark ||
              (theme.resolved == ThemeMode.system &&
                  MediaQuery.platformBrightnessOf(context) ==
                      Brightness.dark);
          // Only the active web view is onstage: mounted web
          // apps later in a plain Stack paint above the HA
          // WebView, which made Home Assistant show the Hermes
          // site after Hermes had been opened (2026-12-07).
          screen = PersistentWebViews(
            haChild: _currentUrl != null
                ? _haFaceWidget(theme, active: homeIsHaFace)
                : null,
            webApps: [
              for (final spec in mountedWebApps)
                (
                  id: spec.id,
                  child: _webAppWidget(
                    spec,
                    active: webAppUncovered && _nav.openWebAppId == spec.id,
                  ),
                ),
            ],
            activeId: homeIsHaFace
                ? 'ha'
                : (webAppUncovered ? _nav.openWebAppId : null),
            foreground: (!homeIsHaFace && !webAppUncovered)
                ? Stack(
                    children: [
                      Positioned.fill(
                        child: ColoredBox(
                          color: AppPalette.of(
                            backdropDark ? Brightness.dark : Brightness.light,
                          ).ground,
                        ),
                      ),
                      Positioned.fill(child: home),
                    ],
                  )
                : null,
          );
        } else {
          screen = home;
        }
        return MaterialApp(
          title: 'HA View',
          debugShowCheckedModeBanner: false,
          // Roadmap 6: the shared palettes are the single source
          // of truth — stock ThemeData would mix modes.
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: theme.resolved,
          // Idle faces are plain Containers, not Scaffolds, so without
          // a Material ancestor their Text fell back to Flutter's
          // unstyled debug style: a yellow underline on every line
          // in every face (the HA face is a WebView, so it was clean).
          // A transparent Material here gives every face a proper
          // DefaultTextStyle and IconTheme without changing any
          // face's own background or layout.
          // Activity capture: any pointer down or
          // pointer signal (touch, mouse click/drag, scroll)
          // anywhere in the app counts as activity and returns
          // the presentation to near. The Listener is passive
          // (it never claims a gesture), so face controls,
          // scrollables, and navigation still receive their
          // own events. Key activity is observed globally in
          // initState (see _onKeyActivity) — deliberately NOT
          // through an autofocused shell Focus, which owned
          // keyboard focus and pulled it out of the HA
          // WebView's text fields on Windows. HA dashboard
          // touches never reach this Flutter layer (the
          // WebView consumes them), so they arrive instead via
          // _onDashboardActivity above.
          home: Material(
            color: Colors.transparent,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => widget.ambientController.recordActivity(),
              onPointerSignal: (_) =>
                  widget.ambientController.recordActivity(),
              child: screen,
            ),
          ),
        );
      },
    );
  }
}
