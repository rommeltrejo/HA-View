part of 'main.dart';

/// The shell's screen builders: Home faces, Face + App pair
/// apps, the HA app, and web apps. Split out of main.dart so
/// the shell file reads as state and wiring; same library,
/// the builders use the shell state directly.
extension _ShellScreens on _HaViewAppState {
  /// Builds a Home face. [preview] is kept for the legacy chooser
  /// screen's preview builder (unused by the app shell since
  /// shell): calendar previews must not set a fetch
  /// range (see CalendarDetailView.preview), and the camera dashboard
  /// button is omitted in previews.
  ///
  /// Complications: every glance tile taps to its
  /// own app — Weather to the Weather app, the Calendar
  /// glance's next event to the Calendar app (Agenda tab),
  /// Timer's countdown to the Timer app, and so on. Safety
  /// still taps to the HA app (it is not a face/app pair).
  /// No glance tile taps to an app that does not exist yet.
  Widget _idleFaceWidget(String id, {bool preview = false}) {
    switch (id) {
      case 'clock1':
        return const Clock1View();
      case 'clock2':
        return const Clock2View();
      case 'flow':
        return const FlowView();
      case 'timer':
        return TimerView(
          timerController: widget.timerController,
          glance: true,
          onOpenApp: () => _openApp('timer'),
        );
      case 'weather':
        return WeatherView(
          weatherController: widget.weatherController,
          onOpenApp: () => _openApp('weather'),
        );
      case 'calendar':
        return CalendarView(
          calendarController: widget.calendarController,
          preview: preview,
          onShowUpcoming: () => _openApp('calendar'),
        );
      case 'home-camera':
        // The dashboard shortcut only appears when a path is saved
        // for the current Home Assistant address; otherwise the
        // enlarged view has no dashboard button to press.
        final cameraUsable =
            _cameraDashboard.isConfigured &&
            _currentUrl != null &&
            _cameraDashboard.matchesOrigin(_currentUrl!);
        return HomeCameraView(
          controller: widget.homeCameraController,
          onOpenCameraDashboard: !preview && cameraUsable
              ? () {
                  _cameraNavigator.request(_cameraDashboard.path);
                  _openHaApp();
                }
              : null,
          // Face grid: tapping a tile opens the app with that
          // camera enlarged; the grid itself never expands.
          onTileTap: preview
              ? null
              : (camera) {
                  widget.homeCameraController.toggleExpanded(camera.entityId);
                  _openApp('home-camera');
                },
        );
      case 'reminders':
        return RemindersFaceView(
          controller: widget.todoController,
          onOpenApp: () => _openApp('reminders'),
        );
      // No 'find-my' case: Find My moved out of
      // Home entirely — it is a drawer app (see _appWidget).
      case 'doorbell':
        return DoorbellView(
          controller: widget.doorbellController,
          glance: true,
          // No Doorbell app: a ring alert opens the Home Camera
          // app, where the feeds live.
          onOpenApp: () => _openApp('home-camera'),
        );
      case 'safety':
        return SafetyView(
          controller: widget.safetyController,
          onOpenHaApp: _openHaApp,
        );
      case 'world-clock':
        return WorldClockView(
          controller: widget.worldClockController,
          onOpenApp: () => _openApp('world-clock'),
        );
      case 'alarms':
        return AlarmFaceView(
          controller: widget.alarmController,
          onOpenApp: () => _openApp('alarms'),
        );
      // No 'live-activities' case: Live
      // Activities chips on the current face, not a face.
      // An unknown id still falls through to the default
      // Clock below, so a stale stored face id never crashes.
      case 'photos':
        return PhotosView(
          controller: widget.homeCameraController,
          onOpenApp: () => _openApp('photos'),
        );
      case 'media':
        return MediaFaceView(
          controller: widget.mediaController,
          haUrl: _currentUrl,
          onOpenApp: () => _openApp('media'),
        );
      case 'home-modular':
        return HomeModularFaceView(
          controller: widget.homeModularController,
          onOpenApp: () => _openApp('home-modular'),
        );
      default:
        return const Clock1View();
    }
  }

  /// Builds a Face + App pair app screen for [id]. Every app here is
  /// the full view its Home face glances at: Timer's other
  /// timers + manage controls, Weather's forecast grid, the
  /// Calendar month grid + Agenda tab, Home's full grid, the
  /// Cameras enlarge view (with the Doorbell ring banner above
  /// the feeds — there is no Doorbell app), Media's full
  /// list/controls, the full Reminders list, Alarms management,
  /// and Photos choose/browse. The dashboard shortcut behaviour
  /// on the Cameras app is unchanged from the face.
  Widget _appWidget(String id) {
    switch (id) {
      case 'timer':
        return TimerView(
          timerController: widget.timerController,
          onBack: _backFromApp,
        );
      case 'weather':
        return WeatherAppView(
          weatherController: widget.weatherController,
          onBack: _backFromApp,
          backController: _appBackController,
        );
      case 'calendar':
        return CalendarAppView(
          calendarController: widget.calendarController,
          showCalendarName: _showCalendarName,
          onBack: _backFromApp,
        );
      case 'home-modular':
        return HomeModularView(
          controller: widget.homeModularController,
          // The camera tile lands on the Home Camera face; it falls
          // back to the HA app only if that id is ever removed.
          onCameraTileTap: () {
            final faces = widget.faceController;
            if (faces.idleFaces.any((face) => face.id == 'home-camera')) {
              faces.goToFace('home-camera');
            } else {
              _openHaApp();
            }
          },
          onBack: _backFromApp,
        );
      case 'home-camera':
        final cameraUsable =
            _cameraDashboard.isConfigured &&
            _currentUrl != null &&
            _cameraDashboard.matchesOrigin(_currentUrl!);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DoorbellAlertBanner(controller: widget.doorbellController),
            Expanded(
              child: HomeCameraView(
                controller: widget.homeCameraController,
                onOpenCameraDashboard: cameraUsable
                    ? () {
                        _cameraNavigator.request(_cameraDashboard.path);
                        _openHaApp();
                      }
                    : null,
                onBack: _backFromApp,
                backController: _appBackController,
              ),
            ),
          ],
        );
      case 'media':
        return MediaView(
          controller: widget.mediaController,
          haUrl: _currentUrl,
          onBack: _backFromApp,
        );
      case 'reminders':
        // Every open starts in the default list (stored
        // default, else first list); back arrow in the
        // list view returns to the lists view.
        return RemindersView(
          controller: widget.todoController,
          defaultListId: _defaultReminderListId,
          haUrl: _currentUrl,
          onBack: _backFromApp,
          backController: _appBackController,
        );
      case 'alarms':
        return AlarmView(controller: widget.alarmController, onBack: _backFromApp);
      case 'photos':
        return PhotosAppView(
          controller: widget.homeCameraController,
          onBack: _backFromApp,
        );
      case 'world-clock':
        // World Clock is now a Face + App pair —
        // the face is the 3-zone glance, the app is the full
        // list with day/night and add/remove/reorder.
        return WorldClockAppView(
          controller: widget.worldClockController,
          onBack: _backFromApp,
        );
      case 'find-my':
        // Find My is a drawer app only, showing
        // the same view the Home face used to show — HA
        // person/device_tracker rows, no map, zone name only —
        // wrapped in the app back gestures by the caller, like
        // every other app. It is gated in the drawer (see the
        // drawer list) until a person/device_tracker exists.
        return FindMyView(controller: widget.findMyController, onBack: _backFromApp);
      default:
        return const Clock1View();
    }
  }

  /// Builds the HA app widget. Unlike Home faces, this widget is
  /// kept mounted for the whole session once a URL exists (see
  /// build): the dashboard WebView stays loaded underneath Home
  /// faces, the drawer, and settings, so returning to HA is
  /// instant instead of a seconds-long Lovelace reload. The
  /// foreground widget always covers it fully (see Stack in
  /// build), so it never shows through or receives touches
  /// while another screen is on top.
  ///
  /// HA-app exits, because the WebView swallows Flutter gestures
  /// (so the drawer/settings swipe-down and edge-back wrappers
  /// cannot see touches over the dashboard):
  /// - The dashboard's long-press / non-interactive double-click
  ///   bridge ([onLongPress]) opens the Apps Drawer — the
  ///   successor to the old chooser exit, not the chooser itself.
  /// - The dashboard's two-finger / horizontal-wheel swipe bridge
  ///   ([onSwipe]) returns to Home (the current face) instead of
  ///   stepping faces invisibly underneath the app.
  Widget _haFaceWidget(ThemeController theme, {required bool active}) {
    final face = FaceRegistry.build(
      haUrl: _currentUrl!,
      settings: widget.settings,
      themeController: theme,
      timerController: widget.timerController,
      calendarController: widget.calendarController,
      weatherController: widget.weatherController,
      homeModularController: widget.homeModularController,
      homeCameraController: widget.homeCameraController,
      mediaController: widget.mediaController,
      todoController: widget.todoController,
      findMyController: widget.findMyController,
      doorbellController: widget.doorbellController,
      safetyController: widget.safetyController,
      onEditAddress: _editAddress,
      onSettings: _openSettingsApp,
      contextEntityIdsProvider: () => _contextEvaluator.policy.ids(),
      onContextSample: _applyContextSample,
      cameraDashboardNavigator: _cameraNavigator,
      onLongPress: _openDrawer,
      onSwipe: (_) => _goHome(),
      onDashboardActivity: _onDashboardActivity,
      onClose: _backFromApp,
      active: active,
    ).first;
    return face.buildWidget(context);
  }

  /// Builds a web app widget. Like the HA app, a web app with
  /// a saved address stays mounted in the Stack for the whole
  /// session, so returning to it is instant and its session
  /// stays alive. Double-tap on an empty area goes back to
  /// wherever it was opened from.
  Widget _webAppWidget(WebAppSpec spec, {bool active = false}) {
    return WebAppView(
      key: ValueKey('webapp-${spec.id}'),
      spec: spec,
      active: active,
      url: _webApps[spec.id]?.url,
      setupInitialUrl: _webAppSetupInitialUrl[spec.id],
      settings: widget.settings,
      onBack: _backFromApp,
      onActivity: _onDashboardActivity,
      onUrlSaved: (_) {
        _webAppSetupInitialUrl.remove(spec.id);
        _loadWebApps();
      },
      onEditAddress: () => _editWebAppAddress(spec),
      onSettings: _openSettingsApp,
    );
  }
}
