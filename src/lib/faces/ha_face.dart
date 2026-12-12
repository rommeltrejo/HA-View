import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../services/app_theme.dart';
import '../services/camera_dashboard.dart';
import '../services/ha_auth_adapter.dart';
import '../services/ha_bridge.dart';
import '../services/ha_states_store.dart';
import '../services/ha_calendar_adapter.dart';
import '../services/ha_entity_adapter.dart';
import '../services/find_my_controller.dart';
import '../services/doorbell_controller.dart';
import '../services/safety_controller.dart';
import '../services/ha_camera_adapter.dart';
import '../services/home_camera_data.dart';
import '../services/ha_context_adapter.dart';
import '../services/ha_activity.dart';
import '../services/ha_long_press.dart';
import '../services/ha_swipe.dart';
import '../services/face_drag_filter.dart';
import '../services/ha_media_adapter.dart';
import '../services/ha_todo_adapter.dart';
import '../services/ha_modular_adapter.dart';
import '../services/ha_theme_adapter.dart';
import '../services/ha_timer_adapter.dart';
import '../services/ha_weather_adapter.dart';
import '../services/settings_store.dart';
import '../services/theme_controller.dart';
import '../services/calendar_controller.dart';
import '../services/home_camera_controller.dart';
import '../services/home_modular_controller.dart';
import '../services/media_controller.dart';
import '../services/todo_controller.dart';
import '../services/timer_controller.dart';
import '../services/weather_controller.dart';
import '../widgets/web_view_host.dart';
import 'face.dart';

/// The HA face: the Home Assistant dashboard itself, fullscreen, in the
/// app's one WebView. This is the only face in 0.0.1.
///
/// Session: the platform cookie store persists the HA session, so a
/// restart goes straight to the dashboard when a session exists. If the
/// session expired, Home Assistant's own login page appears in the
/// WebView — credentials are entered only there, never captured by
/// the app.
///
/// No overlays, no launcher buttons: navigation is gestures (post-MVP)
/// and, in 0.0.1, this error screen when the saved address cannot load.
class HaFace implements Face {
  HaFace({
    required this.baseUrl,
    required this.settings,
    required this.themeController,
    required this.timerController,
    required this.calendarController,
    required this.weatherController,
    required this.homeModularController,
    required this.homeCameraController,
    required this.mediaController,
    required this.todoController,
    required this.findMyController,
    required this.doorbellController,
    required this.safetyController,
    required this.onEditAddress,
    required this.onSettings,
    required this.contextEntityIdsProvider,
    required this.onContextSample,
    required this.cameraDashboardNavigator,
    required this.onLongPress,
    required this.onSwipe,
    required this.onDashboardActivity,
    required this.onClose,
    required this.active,
  });

  final String baseUrl;
  final SettingsStore settings;
  final ThemeController themeController;
  final TimerController timerController;
  final CalendarController calendarController;
  final WeatherController weatherController;
  final HomeModularController homeModularController;
  final HomeCameraController homeCameraController;
  final MediaController mediaController;
  final TodoController todoController;
  final FindMyController findMyController;
  final DoorbellController doorbellController;
  final SafetyController safetyController;

  /// Entity ids the current state-based face rules need, read fresh
  /// on every poll so a policy edit takes effect without recreating
  /// the WebView (it is only created once per HA face visit).
  final List<String> Function() contextEntityIdsProvider;

  /// A fresh entity-state sample from the HA WebView, for the
  /// app's state-based face rules.
  final void Function(Map<String, String> sample) onContextSample;

  /// Carries camera-dashboard navigation requests from camera
  /// faces to this WebView.
  final CameraDashboardNavigator cameraDashboardNavigator;

  /// Opens the chooser (from a dashboard-background long-press,
  /// via the JS bridge). Same destination as the idle-face
  /// long-press in FaceNavigator.
  final void Function() onLongPress;

  /// Steps to the next/previous idle face (from a two-finger
  /// swipe on the dashboard, via the JS bridge). Same step as
  /// the idle-face two-finger drag in FaceNavigator.
  final void Function(bool forward) onSwipe;

  /// Dashboard interaction (tap, scroll, key) reported by the
  /// activity bridge. The app uses it only to restart the idle
  /// timer while on the HA face; it never switches faces.
  final void Function() onDashboardActivity;

  /// Dismisses the sheet (back to wherever it was opened
  /// from), from the sheet header's close button or a
  /// downward drag on it.
  final void Function() onClose;

  /// Whether the HA sheet is the uncovered destination. The
  /// Windows WebView window hides while another screen
  /// covers the sheet.
  final bool active;

  /// Called when the user chooses to change the saved address (from
  /// the load-error screen). The app clears the saved address and
  /// returns to setup, prefilled with the old address.
  final void Function() onEditAddress;

  /// Opens Settings (from the load-error screen).
  final void Function() onSettings;

  @override
  String get id => 'ha';

  @override
  String get title => 'Home Assistant';

  @override
  Widget buildWidget(BuildContext context) {
    return HaFaceView(
      baseUrl: baseUrl,
      settings: settings,
      themeController: themeController,
      timerController: timerController,
      calendarController: calendarController,
      weatherController: weatherController,
      homeModularController: homeModularController,
      homeCameraController: homeCameraController,
      mediaController: mediaController,
      todoController: todoController,
      findMyController: findMyController,
      doorbellController: doorbellController,
      safetyController: safetyController,
      onEditAddress: onEditAddress,
      onSettings: onSettings,
      contextEntityIdsProvider: contextEntityIdsProvider,
      onContextSample: onContextSample,
      cameraDashboardNavigator: cameraDashboardNavigator,
      onLongPress: onLongPress,
      onSwipe: onSwipe,
      onDashboardActivity: onDashboardActivity,
      onClose: onClose,
      active: active,
    );
  }
}

class HaFaceView extends StatefulWidget {
  const HaFaceView({
    super.key,
    required this.baseUrl,
    required this.settings,
    required this.themeController,
    required this.timerController,
    required this.calendarController,
    required this.weatherController,
    required this.homeModularController,
    required this.homeCameraController,
    required this.mediaController,
    required this.todoController,
    required this.findMyController,
    required this.doorbellController,
    required this.safetyController,
    required this.onEditAddress,
    required this.onSettings,
    required this.contextEntityIdsProvider,
    required this.onContextSample,
    required this.cameraDashboardNavigator,
    required this.onLongPress,
    required this.onSwipe,
    required this.onDashboardActivity,
    required this.onClose,
    required this.active,
  });

  final String baseUrl;
  final SettingsStore settings;
  final ThemeController themeController;
  final TimerController timerController;
  final CalendarController calendarController;
  final WeatherController weatherController;
  final HomeModularController homeModularController;
  final HomeCameraController homeCameraController;
  final MediaController mediaController;
  final TodoController todoController;
  final FindMyController findMyController;
  final DoorbellController doorbellController;
  final SafetyController safetyController;
  final void Function() onEditAddress;
  final void Function() onSettings;
  final List<String> Function() contextEntityIdsProvider;
  final void Function(Map<String, String> sample) onContextSample;
  final CameraDashboardNavigator cameraDashboardNavigator;
  final void Function() onLongPress;

  /// See [HaFace.onSwipe].
  final void Function(bool forward) onSwipe;

  /// See [HaFace.onDashboardActivity].
  final void Function() onDashboardActivity;

  /// See [HaFace.onClose].
  final void Function() onClose;

  /// See [HaFace.active].
  final bool active;

  @override
  State<HaFaceView> createState() => _HaFaceViewState();
}

class _HaFaceViewState extends State<HaFaceView> {
  HaAuthAdapter? _authAdapter;
  HaThemeAdapter? _themeAdapter;
  HaTimerAdapter? _timerAdapter;
  HaWeatherAdapter? _weatherAdapter;
  HaCalendarAdapter? _calendarAdapter;
  HaModularAdapter? _modularAdapter;
  HaMediaAdapter? _mediaAdapter;
  HaTodoAdapter? _todoAdapter;
  HaCameraAdapter? _cameraAdapter;
  HaContextAdapter? _contextAdapter;
  HaEntityAdapter? _entityAdapter;
  final HaStatesStore _store = HaStatesStore();
  HaBridge? _bridge;
  StreamSubscription<void>? _themePushSub;
  String? _calendarRequestKey;
  String? _weatherForecastKey;
  late final HaLongPressDetector _longPressDetector;
  final TwoFingerDragFilter _swipeFilter = TwoFingerDragFilter();
  final HaActivityThrottler _activityThrottler = HaActivityThrottler();

  @override
  void initState() {
    super.initState();
    _longPressDetector = HaLongPressDetector(
      onLongPress: () {
        if (mounted) widget.onLongPress();
      },
    );
    // Keep-awake and immersive mode are app-wide kiosk
    // duties owned by the shell, not this face.
  }

  @override
  void dispose() {
    _longPressDetector.dispose();
    _authAdapter?.dispose();
    _themeAdapter?.dispose();
    _timerAdapter?.dispose();
    _weatherAdapter?.dispose();
    _calendarAdapter?.dispose();
    _modularAdapter?.dispose();
    _mediaAdapter?.dispose();
    _todoAdapter?.dispose();
    _cameraAdapter?.dispose();
    _contextAdapter?.dispose();
    _entityAdapter?.dispose();
    _themePushSub?.cancel();
    _bridge?.detach();
    _store.dispose();
    widget.homeCameraController.removeListener(_onCameraVisibilityChanged);
    widget.cameraDashboardNavigator.unbind();
    widget.calendarController.removeListener(_onCalendarRequestChanged);
    widget.themeController.onManualModeChanged = null;
    widget.timerController.onControl = null;
    widget.timerController.onStartTimer = null;
    widget.homeModularController.onControl = null;
    widget.mediaController.onControl = null;
    widget.todoController.onControl = null;
    widget.todoController.onRefreshRequest = null;
    widget.calendarController.onControl = null;
    widget.calendarController.onRefreshRequest = null;
    super.dispose();
  }


  /// A new calendar range (month navigation, or switching to
  /// Upcoming) triggers an immediate fetch instead of waiting for
  /// the 60-second poll. Entity-only notifications do not retrigger
  /// because the request key is unchanged.
  void _onCalendarRequestChanged() {
    final key = widget.calendarController.request?.key;
    if (key == null || key == _calendarRequestKey) return;
    _calendarRequestKey = key;
    _calendarAdapter?.checkNow();
  }

  /// Snapshot visibility follows the camera face's lifecycle: the
  /// face sets snapshotsEnabled when it mounts and clears it when
  /// it unmounts. When it turns on, kick an immediate fetch instead
  /// of waiting for the next 30-second entity poll.
  void _onCameraVisibilityChanged() {
    final adapter = _cameraAdapter;
    if (adapter == null) return;
    final enabled = widget.homeCameraController.snapshotsEnabled;
    adapter.snapshotsEnabled = enabled;
    adapter.setSnapshotTargets(
      _cameraPictures(widget.homeCameraController.cameras),
    );
    if (enabled) unawaited(adapter.kickSnapshots());
  }

  Map<String, String> _cameraPictures(List<CameraEntity> cameras) {
    final pictures = <String, String>{};
    for (final camera in cameras) {
      final picture = camera.entityPicture;
      if (picture != null) pictures[camera.entityId] = picture;
    }
    return pictures;
  }

  void _onWebViewCreated(InAppWebViewController controller) {
    // Long-press bridge: the handler is registered once per
    // WebView; the install script runs on every full page load
    // (see onLoadStop) and guards against double-install within
    // one document, so SPA navigation keeps working.
    controller.addJavaScriptHandler(
      handlerName: HaLongPressBridge.handlerName,
      callback: (args) => HaLongPressBridge.handle(_longPressDetector, args),
    );
    // Two-finger swipe bridge: same passive observation as the
    // long-press bridge, feeding the shared two-finger filter.
    controller.addJavaScriptHandler(
      handlerName: HaSwipeBridge.handlerName,
      callback: (args) {
        final forward = HaSwipeBridge.handle(_swipeFilter, args);
        if (forward != null && mounted) widget.onSwipe(forward);
      },
    );
    // Horizontal wheel swipe (desktop trackpad / tilt wheel):
    // the pointer bridge is touch-only, so this is the desktop
    // HA-face exit. Double-click on a non-interactive area
    // opens the chooser, so a mouse-only user is never stuck.
    controller.addJavaScriptHandler(
      handlerName: HaWheelSwipeBridge.handlerName,
      callback: (args) {
        final forward = args.isEmpty
            ? null
            : HaWheelSwipeBridge().handleDirection(
                args.first is String ? args.first as String : '',
              );
        if (forward != null && mounted) widget.onSwipe(forward);
      },
    );
    controller.addJavaScriptHandler(
      handlerName: 'haViewHaDoubleClick',
      callback: (_) {
        if (mounted) widget.onLongPress();
      },
    );
    // Dashboard-activity bridge: a throttled ping per second at
    // most (JS side) and again on the Dart side, so a scroll or
    // drag cannot spam idle-timer resets.
    controller.addJavaScriptHandler(
      handlerName: HaActivityBridge.handlerName,
      callback: (_) {
        if (mounted && _activityThrottler.shouldReport()) {
          widget.onDashboardActivity();
        }
      },
    );
    // One bridge per WebView session: it feeds the shared
    // states store (snapshot + state_changed pushes) and
    // carries every face's requests and controls. A fresh
    // WebView (retry, address change) gets a fresh bridge;
    // the store keeps last-good states until the new
    // snapshot lands.
    _bridge?.detach();
    final bridge = HaBridge(
      store: _store,
      transport: WebViewBridgeTransport(controller),
    );
    _bridge = bridge;
    unawaited(bridge.attach());

    _authAdapter?.dispose();
    _authAdapter = HaAuthAdapter(store: _store);
    // The auth state is the auth-gate foundation for post-MVP
    // faces. Nothing gates on it yet: the dashboard itself
    // shows the login page when unauthenticated and the
    // dashboard when signed in.
    _authAdapter!.stream.listen((authenticated) {
      debugPrint('HA face authenticated: $authenticated');
    });
    _authAdapter!.start();

    // Theme sync, HA -> app: the store reports
    // hass.themes.darkMode, which the controller resolves
    // (manual choice wins; see ThemeController).
    _themeAdapter?.dispose();
    _themeAdapter = HaThemeAdapter(store: _store, bridge: bridge);
    _themeAdapter!.stream.listen((darkMode) {
      widget.themeController.setHaDarkMode(darkMode);
    });
    _themeAdapter!.start();

    // Timer data from the store, controls back through the
    // bridge.
    _timerAdapter?.dispose();
    _timerAdapter = HaTimerAdapter(store: _store, bridge: bridge);
    _timerAdapter!.stream.listen((timers) {
      widget.timerController.setTimers(timers);
    });
    _timerAdapter!.start();
    widget.timerController.onControl = (service, entityId) {
      unawaited(_timerAdapter!.control(service, entityId));
    };
    widget.timerController.onStartTimer = (entityId, durationSeconds) {
      unawaited(_timerAdapter!.startTimer(entityId, durationSeconds));
    };

    // Weather data: current conditions from the store,
    // forecasts via bridge subscriptions.
    _weatherAdapter?.dispose();
    _weatherAdapter = HaWeatherAdapter(store: _store, bridge: bridge);
    _weatherAdapter!.currentStream.listen((entities) {
      widget.weatherController.setEntities(entities);
      // Forecast subscription follows the selected entity, but
      // only when the selection changes — otherwise this would
      // loop, because checkNow re-emits the current stream.
      final selected = widget.weatherController.current;
      final key = selected == null || selected.forecastType == null
          ? null
          : '${selected.entityId}|${selected.forecastType}';
      if (key != null && key != _weatherForecastKey) {
        _weatherForecastKey = key;
        final supportsDaily = (selected!.supportedFeatures ?? 0) & 1 != 0;
        unawaited(
          _weatherAdapter!.checkNow(
            forecastEntityId: selected.entityId,
            forecastType: selected.forecastType,
            dailyForecastEntityId:
                selected.forecastType == 'hourly' && supportsDaily
                ? selected.entityId
                : null,
          ),
        );
      }
    });
    _weatherAdapter!.forecastStream.listen((json) {
      widget.weatherController.setForecast(
        json,
        type: widget.weatherController.forecastType,
      );
    });
    _weatherAdapter!.dailyForecastStream.listen((json) {
      widget.weatherController.setDailyForecast(json);
    });
    _weatherAdapter!.start();

    // Calendar data: entities from the store (merged with
    // the calendars API list), events for the range the
    // currently shown calendar face requested.
    _calendarAdapter?.dispose();
    widget.calendarController.removeListener(_onCalendarRequestChanged);
    _calendarAdapter = HaCalendarAdapter(
      store: _store,
      bridge: bridge,
      requestProvider: () => widget.calendarController.request,
    );
    _calendarAdapter!.entitiesStream.listen((entities) {
      widget.calendarController.setEntities(entities);
    });
    _calendarAdapter!.eventsStream.listen((events) {
      widget.calendarController.setEvents(events);
    });
    _calendarAdapter!.errorStream.listen((error) {
      widget.calendarController.setError(error);
    });
    widget.calendarController.addListener(_onCalendarRequestChanged);
    widget.calendarController.onControl = (control) {
      unawaited(_calendarAdapter!.control(control));
    };
    widget.calendarController.onRefreshRequest = () {
      unawaited(_calendarAdapter!.checkNow(force: true));
    };
    _calendarAdapter!.start();

    // Home Modular data: one store slice for climate,
    // accessories, and the camera tile, controls through the
    // bridge.
    _modularAdapter?.dispose();
    _modularAdapter = HaModularAdapter(store: _store, bridge: bridge);
    _modularAdapter!.stream.listen((snapshot) {
      widget.homeModularController.setSnapshot(snapshot);
    });
    _modularAdapter!.start();
    widget.homeModularController.onControl = (control) {
      unawaited(_modularAdapter!.control(control));
    };

    // Media data: media_player entities from the store, for
    // the Media face and its chooser gating.
    _mediaAdapter?.dispose();
    _mediaAdapter = HaMediaAdapter(store: _store, bridge: bridge);
    _mediaAdapter!.stream.listen((players) {
      widget.mediaController.setPlayers(players);
    });
    _mediaAdapter!.start();
    widget.mediaController.onControl = (control) {
      unawaited(_mediaAdapter!.control(control));
    };

    // Todo data: lists from the store, items through the
    // bridge.
    _todoAdapter?.dispose();
    _todoAdapter = HaTodoAdapter(store: _store, bridge: bridge);
    _todoAdapter!.listsStream.listen((lists) {
      widget.todoController.setLists(lists);
    });
    _todoAdapter!.itemsStream.listen((items) {
      widget.todoController.setItems(items);
    });
    _todoAdapter!.start();
    widget.todoController.onControl = (control) {
      unawaited(_todoAdapter!.control(control));
    };
    widget.todoController.onRefreshRequest = () {
      unawaited(_todoAdapter!.checkNow());
    };

    // Home Camera data: camera entities from the store, for
    // the face grid and its chooser gating. No controls: a
    // camera tile tap only enlarges the tile locally. Live
    // thumbnails fetch through the bridge (same-origin
    // session) only while the camera face is visible, and
    // only for the cameras currently listed.
    _cameraAdapter?.dispose();
    widget.homeCameraController.removeListener(_onCameraVisibilityChanged);
    _cameraAdapter = HaCameraAdapter(store: _store, bridge: bridge);
    _cameraAdapter!.stream.listen((cameras) {
      widget.homeCameraController.setCameras(cameras);
      _cameraAdapter!.setSnapshotTargets(_cameraPictures(cameras));
    });
    _cameraAdapter!.snapshotStream.listen((thumbnails) {
      widget.homeCameraController.setThumbnails(thumbnails);
    });
    widget.homeCameraController.addListener(_onCameraVisibilityChanged);
    _onCameraVisibilityChanged();
    _cameraAdapter!.start();

    // State-based face rules: entity states sampled from the
    // store for the app's context evaluator. The sampler
    // reads the current rule entity ids fresh each time, so
    // a policy edit applies without recreating the WebView.
    _contextAdapter?.dispose();
    _contextAdapter = HaContextAdapter(
      store: _store,
      idsProvider: widget.contextEntityIdsProvider,
    );
    _contextAdapter!.stream.listen(widget.onContextSample);
    _contextAdapter!.start();

    // Generic entity states for the moonshot HA faces (Find
    // My, Doorbell, Safety): one store slice, fed to each
    // controller.
    _entityAdapter?.dispose();
    _entityAdapter = HaEntityAdapter(store: _store);
    _entityAdapter!.stream.listen((states) {
      widget.findMyController.setStates(states);
      widget.doorbellController.setStates(states);
      widget.safetyController.setStates(states);
    });
    _entityAdapter!.start();

    // Camera dashboard shortcut: a request from a camera
    // face lands here once the WebView exists; a pending
    // path (saved while this face was not shown) loads
    // immediately on bind.
    widget.cameraDashboardNavigator.bind((path) {
      // The saved address may end with a slash; the stored
      // path always starts with one, so strip one to avoid a
      // double slash.
      final base = widget.baseUrl.endsWith('/')
          ? widget.baseUrl.substring(0, widget.baseUrl.length - 1)
          : widget.baseUrl;
      controller.loadUrl(urlRequest: URLRequest(url: WebUri('$base$path')));
    });

    // Theme sync, app -> HA: only on a user manual change,
    // never on a HA read, so there is no loop. A stored
    // manual choice is also pushed once the bridge first
    // connects: the callback above is cleared when this face
    // unmounts (see dispose), so a theme change made in
    // Settings — while this face is not built — otherwise
    // never reaches HA at all.
    widget.themeController.onManualModeChanged = (mode) {
      unawaited(_themeAdapter!.pushTheme(dark: mode == AppThemeMode.dark));
    };
    _themePushSub?.cancel();
    final stored = widget.themeController;
    if (stored.syncWithHa && stored.mode != AppThemeMode.automatic) {
      _themePushSub = _store.changes.listen((_) {
        if (_store.connected) {
          _themePushSub?.cancel();
          _themePushSub = null;
          unawaited(
            _themeAdapter!.pushTheme(dark: stored.mode == AppThemeMode.dark),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return WebViewHost(
      url: widget.baseUrl,
      title: 'Home Assistant',
      settings: widget.settings,
      active: widget.active,
      onClose: widget.onClose,
      // The HA dashboard shows its own splash while loading.
      showLoading: false,
      onWebViewCreated: _onWebViewCreated,
      onLoadStop: (controller, url) {
        // Install (or re-install after a full reload) the
        // long-press bridge into the dashboard page.
        controller.evaluateJavascript(
          source: HaLongPressBridge.installSource,
        );
        controller.evaluateJavascript(
          source: HaActivityBridge.installSource,
        );
        controller.evaluateJavascript(
          source: HaSwipeBridge.installSource,
        );
        controller.evaluateJavascript(
          source: HaWheelSwipeBridge.installSource,
        );
        // Re-inject the data bridge after a full reload
        // (it guards against double-install).
        unawaited(_bridge?.onPageLoaded() ?? Future.value());
      },
      errorActions: (retry) => [
        FilledButton(onPressed: retry, child: const Text('Retry')),
        const SizedBox(height: 8),
        TextButton(
          onPressed: widget.onSettings,
          child: const Text('Settings'),
        ),
        TextButton(
          onPressed: widget.onEditAddress,
          child: const Text('Change address'),
        ),
      ],
    );
  }
}
