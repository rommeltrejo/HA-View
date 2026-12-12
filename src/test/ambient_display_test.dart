import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/services/ambient_controller.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/home_modular_controller.dart';
import 'package:ha_view/services/home_modular_data.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/media_data.dart';
import 'package:ha_view/screens/settings_screen.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/theme_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/weather_data.dart';
import 'package:ha_view/widgets/dimmed_clock_aod.dart';
import 'package:ha_view/widgets/far_face_view.dart';
import 'package:ha_view/widgets/live_activity_chips.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'fake_face_settings.dart';

/// The Home swipe list, as main() builds it: every face
/// EXCEPT live-activities, which is
/// chips now, not a face.
const _homeIds = [
  'clock1',
  'clock2',
  'flow',
  'timer',
  'weather',
  'calendar',
  'home-modular',
  'home-camera',
  'media',
  'reminders',
  'doorbell',
  'safety',
  'world-clock',
  'alarms',
  'photos',
];

TimerController _timersWithPaused() {
  final controller = TimerController();
  controller.setTimers([
    const TimerEntity(
      entityId: 'timer.pasta',
      name: 'Pasta',
      state: 'paused',
      durationSeconds: 600,
      remainingSeconds: 300,
      finishesAtMs: null,
    ),
  ]);
  return controller;
}

MediaController _mediaPlaying() {
  final controller = MediaController();
  controller.setPlayers([
    const MediaPlayerEntity(
      entityId: 'media_player.living',
      name: 'Living Room',
      state: 'playing',
      mediaTitle: 'Song',
      sourceList: [],
    ),
  ]);
  return controller;
}

CalendarController _calendarWithEvent(DateTime now) {
  final controller = CalendarController();
  controller.setEntities([
    const CalendarEntity(entityId: 'calendar.home', name: 'Home'),
  ]);
  // All-day spanning today, not now+1h: after 23:00 a
  // now+1h event lands tomorrow (23:00 + 1h is the next
  // day), which breaks today/upcoming expectations nightly.
  final today = DateTime(now.year, now.month, now.day);
  controller.setEvents([
    CalendarEvent(
      id: 'e1',
      calendarEntity: 'calendar.home',
      summary: 'Dentist',
      start: today,
      end: today.add(const Duration(days: 1)),
      allDay: true,
      location: '',
    ),
  ]);
  return controller;
}

({
  TimerController timers,
  MediaController media,
  CalendarController calendar,
  WeatherController weather,
  HomeModularController homeModular,
  TodoController todos,
  AlarmController alarms,
}) _allControllers(DateTime now) {
  final weather = WeatherController();
  weather.setEntities([
    const WeatherEntity(
      entityId: 'weather.home',
      name: 'Home',
      condition: 'sunny',
      temperature: 21,
      temperatureUnit: '°C',
      feelsLike: null,
      humidity: null,
      windSpeed: null,
      windUnit: '',
      supportedFeatures: 0,
    ),
  ]);
  final homeModular = HomeModularController();
  homeModular.setSnapshot(
    const ModularSnapshot(
      climate: ClimateEntity(
        entityId: 'climate.living',
        name: 'Living Room',
        state: 'heat',
        currentTemperature: 21,
        targetTemperature: 22,
        minTemperature: 5,
        maxTemperature: 35,
        temperatureUnit: '°C',
      ),
      accessories: [
        AccessoryEntity(
          entityId: 'light.kitchen',
          domain: 'light',
          name: 'Kitchen',
          state: 'on',
          stateLabel: 'On',
        ),
      ],
      camera: null,
    ),
  );
  return (
    timers: _timersWithPaused(),
    media: _mediaPlaying(),
    calendar: _calendarWithEvent(now),
    weather: weather,
    homeModular: homeModular,
    todos: TodoController(),
    alarms: AlarmController(),
  );
}

List<String> _essentials(
  String faceId,
  ({
    TimerController timers,
    MediaController media,
    CalendarController calendar,
    WeatherController weather,
    HomeModularController homeModular,
    TodoController todos,
    AlarmController alarms,
  }) controllers,
  DateTime now,
) =>
    farEssentialsFor(
      faceId,
      timers: controllers.timers,
      media: controllers.media,
      calendar: controllers.calendar,
      weather: controllers.weather,
      homeModular: controllers.homeModular,
      todos: controllers.todos,
      alarms: controllers.alarms,
      now: now,
    );

void main() {
  // ---- Ambient modes: two states from idle time only ----
  test('ambient: near on activity, far after 2 min, AOD after 10 min', () {
    final start = DateTime(2026, 10, 29, 20, 0);
    final ambient = AmbientController(initialActivity: start);
    expect(ambient.modeAt(start), AmbientMode.near);
    expect(
      ambient.modeAt(start.add(const Duration(minutes: 1, seconds: 59))),
      AmbientMode.near,
    );
    expect(
      ambient.modeAt(start.add(const Duration(minutes: 2))),
      AmbientMode.far,
    );
    expect(
      ambient.modeAt(start.add(const Duration(minutes: 9, seconds: 59))),
      AmbientMode.far,
    );
    expect(
      ambient.modeAt(start.add(const Duration(minutes: 10))),
      AmbientMode.aod,
    );
  });

  test('ambient: any activity returns to near, from far and from AOD', () {
    final start = DateTime(2026, 10, 29, 20, 0);
    final ambient = AmbientController(initialActivity: start);
    final aodTime = start.add(const Duration(minutes: 30));
    expect(ambient.modeAt(aodTime), AmbientMode.aod);
    ambient.recordActivity(aodTime);
    expect(ambient.modeAt(aodTime), AmbientMode.near);
    expect(
      ambient.modeAt(aodTime.add(const Duration(minutes: 2))),
      AmbientMode.far,
    );
  });

  test('ambient: activity while near does not notify (no shell rebuild)',
      () {
    final ambient = AmbientController();
    var notifications = 0;
    ambient.addListener(() => notifications++);
    ambient.recordActivity();
    ambient.recordActivity();
    expect(notifications, 0);
    // Waking from far still notifies exactly once.
    final far = AmbientController(
      initialActivity:
          DateTime.now().subtract(const Duration(minutes: 5)),
    );
    var farNotifications = 0;
    far.addListener(() => farNotifications++);
    far.tick();
    expect(far.mode, AmbientMode.far);
    farNotifications = 0;
    far.recordActivity();
    expect(farNotifications, 1);
    expect(far.mode, AmbientMode.near);
  });

  test('ambient: AOD drift steps every minute and stays within a few percent',
      () {
    final start = DateTime(2026, 10, 29, 20, 0);
    final ambient = AmbientController(initialActivity: start);
    final aodStart = start.add(const Duration(minutes: 10));
    expect(ambient.driftAt(aodStart), Offset.zero);
    final oneMinute = ambient.driftAt(
      aodStart.add(const Duration(minutes: 1)),
    );
    expect(oneMinute, isNot(Offset.zero));
    for (var minutes = 0; minutes < 60; minutes++) {
      final drift = aodDriftForMinutes(minutes);
      expect(drift.dx.abs(), lessThanOrEqualTo(0.02));
      expect(drift.dy.abs(), lessThanOrEqualTo(0.02));
    }
    // The drift cycles rather than wandering away from centre.
    expect(aodDriftForMinutes(0), aodDriftForMinutes(9));
    expect(aodDriftForMinutes(1), isNot(aodDriftForMinutes(2)));
  });

  // ---- AOD night hours ----
  test('aod night hours: default 22-7, wrap handled, end exclusive', () {
    const hours = AodNightHours.defaults;
    expect(hours.startHour, 22);
    expect(hours.endHour, 7);
    expect(hours.isNightAt(DateTime(2026, 10, 29, 23)), isTrue);
    expect(hours.isNightAt(DateTime(2026, 10, 29, 3)), isTrue);
    expect(hours.isNightAt(DateTime(2026, 10, 29, 22)), isTrue);
    expect(hours.isNightAt(DateTime(2026, 10, 29, 7)), isFalse);
    expect(hours.isNightAt(DateTime(2026, 10, 29, 12)), isFalse);
    expect(hours.toStorage(), '22-7');
    expect(AodNightHours.fromStorage('22-7'), hours);
    expect(AodNightHours.fromStorage('bogus'), hours);
    expect(AodNightHours.fromStorage('25-7'), hours);
    expect(AodNightHours.fromStorage(null), hours);
    // Start == end is an empty window, never all-day night.
    const empty = AodNightHours(startHour: 8, endHour: 8);
    expect(empty.isNightAt(DateTime(2026, 10, 29, 8)), isFalse);
    expect(empty.isNightAt(DateTime(2026, 10, 29, 20)), isFalse);
  });

  test('aod night hours: the one new key round-trips in SettingsStore',
      () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    expect(await settings.getAodNightHours(), AodNightHours.defaults);
    await settings.setAodNightHours(
      const AodNightHours(startHour: 21, endHour: 6),
    );
    expect(
      await settings.getAodNightHours(),
      const AodNightHours(startHour: 21, endHour: 6),
    );
  });

  // ---- Far view essentials: big clock/title + at most 2 ----
  test('far essentials: one short essential per face, none invented', () {
    final now = DateTime(2026, 10, 29, 20, 0);
    final controllers = _allControllers(now);
    expect(_essentials('timer', controllers, now), ['Pasta · 5:00']);
    expect(_essentials('media', controllers, now), ['Song']);
    expect(_essentials('calendar', controllers, now), ['Dentist']);
    expect(_essentials('weather', controllers, now).single, contains('21°C'));
    // Home Modular: climate temp + "1 on" — exactly 2, the cap.
    expect(
      _essentials('home-modular', controllers, now),
      ['Living Room · 21°C', '1 on'],
    );
    // Faces with no short essential show clock + title only.
    expect(_essentials('clock1', controllers, now), isEmpty);
    expect(_essentials('flow', controllers, now), isEmpty);
    expect(_essentials('photos', controllers, now), isEmpty);
    // Every face's list respects the cap.
    for (final id in _homeIds) {
      expect(_essentials(id, controllers, now).length, lessThanOrEqualTo(2));
    }
  });

  testWidgets('far view: shows title + at most 2 essentials, tap wakes',
      (tester) async {
    var woke = false;
    await tester.pumpWidget(
      MaterialApp(
        home: FarFaceView(
          title: 'Weather',
          essentials: const ['21°C Sunny', 'Second', 'Third dropped'],
          onWake: () => woke = true,
        ),
      ),
    );
    expect(find.text('Weather'), findsOneWidget);
    expect(find.text('21°C Sunny'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    // The third essential is dropped, never shown.
    expect(find.text('Third dropped'), findsNothing);
    await tester.tap(find.byType(FarFaceView));
    expect(woke, isTrue);
  });

  // ---- Dimmed Clock AOD ----
  testWidgets('AOD: clock only, no date, no essentials, no buttons',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.expand(
          child: DimmedClockAod(
            drift: Offset.zero,
            isNight: true,
            onWake: () {},
          ),
        ),
      ),
    );
    // Exactly one Text widget: the clock. Nothing else renders.
    expect(find.byType(Text), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('AOD: drift moves the clock a few percent of screen size',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.expand(
          child: DimmedClockAod(
            drift: const Offset(0.02, 0),
            isNight: false,
            onWake: () {},
          ),
        ),
      ),
    );
    // Default test surface is 800x600, so 2% of width is 16px.
    final transform = tester.widget<Transform>(find.byType(Transform));
    expect(transform.transform.getTranslation().x, 16.0);
    expect(transform.transform.getTranslation().y, 0.0);
  });

  testWidgets('AOD: wake tap is consumed, never presses a button underneath',
      (tester) async {
    var woke = false;
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Center(
              child: TextButton(
                onPressed: () => pressed = true,
                child: const Text('Underneath'),
              ),
            ),
            Positioned.fill(
              child: DimmedClockAod(
                drift: Offset.zero,
                isNight: true,
                onWake: () => woke = true,
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(DimmedClockAod));
    await tester.pump();
    expect(woke, isTrue);
    expect(pressed, isFalse);
  });

  // ---- Live Activities chips, not a face ----
  test('live activities: no longer in Home swipe order', () async {
    final faces = FaceController(
      settings: FakeFaceSettings(),
      idleFaces: [
        for (final id in _homeIds) IdleFaceInfo(id: id, title: id),
      ],
    );
    await faces.load();
    expect(faces.homeFaces.map((f) => f.id), isNot(contains('live-activities')));
    expect(faces.orderedIdleFaces.map((f) => f.id),
        isNot(contains('live-activities')));
  });

  testWidgets('live chips: one chip per live activity, tap opens its app',
      (tester) async {
    final now = DateTime.now();
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: LiveActivityChips(
          timerController: _timersWithPaused(),
          mediaController: _mediaPlaying(),
          calendarController: _calendarWithEvent(now),
          onOpenApp: opened.add,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Pasta · 5:00'), findsOneWidget);
    expect(find.text('Song'), findsOneWidget);
    expect(find.text('Dentist'), findsOneWidget);
    await tester.tap(find.text('Pasta · 5:00'));
    await tester.tap(find.text('Song'));
    await tester.tap(find.text('Dentist'));
    expect(opened, ['timer', 'media', 'calendar']);
  });

  testWidgets('settings AOD section: night-hours pickers save the key',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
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
    expect(find.text('Always-on display'), findsOneWidget);
    expect(find.text('Dimmed Clock'), findsOneWidget);
    expect(find.text('Night hours start'), findsOneWidget);
    expect(find.text('Night hours end'), findsOneWidget);
    // The old placeholder is gone: there IS a setting now.
    expect(find.text('There is no always-on setting yet.'), findsNothing);
    expect(
      await settings.getAodNightHours(),
      AodNightHours.defaults,
    );
    await tester.tap(find.byKey(const ValueKey('aod-night-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9 PM').last);
    await tester.pumpAndSettle();
    expect(
      (await settings.getAodNightHours()).startHour,
      21,
    );
  });

  testWidgets('live chips: nothing live renders nothing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LiveActivityChips(
          timerController: TimerController(),
          mediaController: MediaController(),
          calendarController: CalendarController(),
          onOpenApp: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ActionChip), findsNothing);
  });
}
