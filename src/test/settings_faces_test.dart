import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/find_my_face.dart';
import 'package:ha_view/faces/home_modular_face.dart';
import 'package:ha_view/screens/apps_drawer_screen.dart';
import 'package:ha_view/screens/first_run_wizard.dart';
import 'package:ha_view/screens/settings_screen.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/find_my_controller.dart';
import 'package:ha_view/services/home_modular_controller.dart';
import 'package:ha_view/services/home_modular_data.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/theme_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_seize.dart';
import 'package:ha_view/services/world_clock_controller.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'fake_face_settings.dart';

Future<FaceController> _faces(List<IdleFaceInfo> infos) async {
  final controller = FaceController(
    settings: FakeFaceSettings(),
    idleFaces: infos,
  );
  await controller.load();
  return controller;
}

ModularSnapshot _modularSnapshot() => ModularSnapshot(
      climate: const ClimateEntity(
        entityId: 'climate.living',
        name: 'Living Room',
        state: 'heat',
        currentTemperature: 21,
        targetTemperature: 22,
        minTemperature: 5,
        maxTemperature: 35,
        temperatureUnit: '°C',
      ),
      accessories: const [
        AccessoryEntity(
          entityId: 'light.kitchen',
          domain: 'light',
          name: 'Kitchen',
          state: 'on',
          stateLabel: 'On',
        ),
        AccessoryEntity(
          entityId: 'light.bedroom',
          domain: 'light',
          name: 'Bedroom',
          state: 'off',
          stateLabel: 'Off',
        ),
        AccessoryEntity(
          entityId: 'fan.office',
          domain: 'fan',
          name: 'Office Fan',
          state: 'on',
          stateLabel: 'On',
        ),
        AccessoryEntity(
          entityId: 'lock.front',
          domain: 'lock',
          name: 'Front Door',
          state: 'locked',
          stateLabel: 'Locked',
        ),
      ],
      camera: null,
    );

Map<String, dynamic> _person(String id, String state) => {
      'entity_id': id,
      'state': state,
      'attributes': {'friendly_name': id.split('.').last},
      'last_changed': '2026-10-29T10:00:00Z',
    };

void main() {
  // ---- Find My: app only, never a Home face ----
  test('Find My is gated for the drawer but never a Home face', () async {
    final faces = await _faces(const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
    ]);
    // The app shell wires the controller into setAvailable, as
    // before — only now that availability lists the drawer app.
    faces.setAvailable('find-my', true);
    expect(faces.isAvailable('find-my'), isTrue);
    expect(
      faces.homeFaces.map((f) => f.id),
      isNot(contains('find-my')),
    );
    expect(
      faces.orderedIdleFaces.map((f) => f.id),
      isNot(contains('find-my')),
    );
  });

  testWidgets('Find My app view shows people, no map, empty states',
      (tester) async {
    final controller = FindMyController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FindMyView(controller: controller)),
      ),
    );
    expect(find.text('No people found'), findsOneWidget);
    expect(find.text('Map'), findsNothing);
    controller.setStates([
      {
        ..._person('person.alex', 'home'),
        'attributes': {
          'friendly_name': 'Alex',
          'battery_level': 80,
        },
      },
      _person('device_tracker.phone', 'work'),
    ]);
    await tester.pump();
    expect(find.text('Alex'), findsOneWidget);
    expect(find.textContaining('Home'), findsOneWidget);
    expect(find.textContaining('80% battery'), findsOneWidget);
    expect(find.textContaining('work'), findsOneWidget);
    expect(find.text('Map'), findsNothing);
  });

  testWidgets('Drawer lists Find My when passed as an app entry',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppsDrawerScreen(
          onOpenHa: () {},
          onOpenSettings: () {},
          onBackToHome: () {},
          apps: [
            AppDrawerEntry(
              id: 'find-my',
              label: 'Find My',
              icon: Icons.person_search,
              onTap: () {},
            ),
          ],
        ),
      ),
    );
    expect(find.text('Find My'), findsOneWidget);
  });

  // ---- Face show/hide + order in Settings ----
  test('hidden face leaves Home swipe but stays in Settings, reversible',
      () async {
    final faces = await _faces(const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
    ]);
    await faces.toggleHidden('flow');
    expect(faces.homeFaces.map((f) => f.id), ['clock1']);
    expect(faces.orderedIdleFaces.map((f) => f.id), ['clock1', 'flow']);
    await faces.toggleHidden('flow');
    expect(faces.homeFaces.map((f) => f.id), ['clock1', 'flow']);
  });

  test('Home swipe order follows the Settings order, not registry',
      () async {
    final faces = await _faces(const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'clock2', title: 'Analog Clock'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
    ]);
    expect(faces.homeOrder, ['clock1', 'clock2', 'flow']);
    await faces.setHomeOrder(['flow', 'clock1', 'clock2']);
    expect(faces.homeOrder, ['flow', 'clock1', 'clock2']);
    expect(
      faces.homeFaces.map((f) => f.id),
      ['flow', 'clock1', 'clock2'],
    );
  });

  test('setHomeOrder drops unknown/duplicate ids, appends missing faces',
      () async {
    final faces = await _faces(const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
    ]);
    await faces.setHomeOrder(['flow', 'nope', 'flow']);
    expect(faces.homeOrder, ['flow', 'clock1']);
  });

  test('old stored rotation order without every face falls back to registry',
      () async {
    final settings = FakeFaceSettings();
    final faces = FaceController(
      settings: settings,
      idleFaces: const [
        IdleFaceInfo(id: 'clock1', title: 'Clock'),
        IdleFaceInfo(id: 'weather', title: 'Weather'),
        IdleFaceInfo(id: 'flow', title: 'Flow'),
      ],
    );
    // The old default excluded weather: not a full order, so
    // Home swipes in registry order instead of weather-last.
    await faces.load();
    expect(faces.homeOrder, ['clock1', 'weather', 'flow']);
  });

  // ---- Favourites ----
  test('explicit favourites use pick order, capped at 4', () {
    final snapshot = _modularSnapshot();
    final favourites = modularFavourites(
      snapshot,
      selectedIds: const [
        'light.bedroom',
        'climate.living',
        'light.kitchen',
        'fan.office',
        'lock.front',
      ],
    );
    expect(favourites.climate, isTrue);
    // Climate counts as one tile, so only 3 accessories fit.
    expect(
      favourites.accessories.map((a) => a.entityId),
      ['light.bedroom', 'light.kitchen', 'fan.office'],
    );
  });

  test('empty favourites mean the default, stale ids are dropped', () {
    final snapshot = _modularSnapshot();
    final defaults = modularFavourites(snapshot);
    expect(defaults.climate, isTrue);
    expect(defaults.accessories.length, 3);
    final stale = modularFavourites(
      snapshot,
      selectedIds: const ['light.gone', 'light.kitchen'],
    );
    expect(stale.climate, isFalse);
    expect(
      stale.accessories.map((a) => a.entityId),
      ['light.kitchen'],
    );
  });

  test('favourite ids dedupe and keep pick order', () {
    final controller = HomeModularController();
    controller.setFavouriteIds(['light.b', 'light.a', 'light.b']);
    expect(controller.favouriteIds, ['light.b', 'light.a']);
  });

  // ---- Settings screen + wizard (widget tests) ----
  group('Settings app', () {
    late SettingsStore settings;
    late FaceController faces;
    late CalendarController calendars;
    late TimerController timers;
    late TimerSeize seize;
    late HomeModularController modular;
    late WorldClockController worldClock;

    setUp(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      settings = SettingsStore();
      faces = await _faces(const [
        IdleFaceInfo(id: 'clock1', title: 'Clock'),
        IdleFaceInfo(id: 'flow', title: 'Flow'),
        IdleFaceInfo(id: 'calendar', title: 'Calendar'),
      ]);
      calendars = CalendarController();
      calendars.setEntities([
        const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
        const CalendarEntity(entityId: 'calendar.work', name: 'Work'),
      ]);
      timers = TimerController();
      seize = TimerSeize(faces: faces, timers: timers);
      modular = HomeModularController();
      modular.setSnapshot(_modularSnapshot());
      worldClock = WorldClockController();
    });

    tearDown(() {
      seize.dispose();
    });

    Future<void> pumpSettings(WidgetTester tester) async {
      // The Settings list is long; a tall viewport builds the
      // whole ListView at once instead of lazily below the fold,
      // so finders see the Faces, favourites, and Apps rows
      // without scrolling the list in every test.
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            settings: settings,
            themeController: ThemeController(settings: settings),
            haUrl: 'http://homeassistant.local:8123',
            onClose: () {},
            onEditAddress: () {},
            faceController: faces,
            calendarController: calendars,
            timerController: timers,
            timerSeize: seize,
            homeModularController: modular,
            worldClockController: worldClock,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Simple sections group by Home/Apps/AOD, obsolete UI gone',
        (tester) async {
      await pumpSettings(tester);
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Faces in Home'), findsOneWidget);
      expect(find.text('Home favourites'), findsOneWidget);
      expect(find.text('Apps'), findsOneWidget);
      expect(find.text('Find My'), findsOneWidget);
      expect(find.text('Always-on display'), findsOneWidget);
      expect(find.text('Dimmed Clock'), findsOneWidget);
      expect(find.text('Advanced'), findsOneWidget);
      expect(find.text('Rotation interval (minutes)'), findsNothing);
      expect(find.text('Time-of-day rules'), findsNothing);
      expect(find.text('State-based face rules'), findsNothing);
      expect(find.text('Rotate idle faces'), findsNothing);
      expect(find.text('Face Settings'), findsNothing);
    });

    testWidgets('Faces list hide/show is reversible from Settings',
        (tester) async {
      await pumpSettings(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('face-show-flow')));
      await tester.tap(find.byKey(const ValueKey('face-show-flow')));
      await tester.pumpAndSettle();
      expect(faces.hidden, contains('flow'));
      expect(faces.homeFaces.map((f) => f.id), isNot(contains('flow')));
      expect(
        faces.orderedIdleFaces.map((f) => f.id),
        contains('flow'),
      );
      await tester.tap(find.byKey(const ValueKey('face-show-flow')));
      await tester.pumpAndSettle();
      expect(faces.hidden, isNot(contains('flow')));
      expect(faces.homeFaces.map((f) => f.id), contains('flow'));
    });

    testWidgets('Faces list Up/Down reorders Home swipe', (tester) async {
      await pumpSettings(tester);
      expect(faces.homeOrder, ['clock1', 'flow', 'calendar']);
      await tester.tap(find.byKey(const ValueKey('face-down-clock1')));
      await tester.pumpAndSettle();
      expect(faces.homeOrder, ['flow', 'clock1', 'calendar']);
      await tester.tap(find.byKey(const ValueKey('face-up-clock1')));
      await tester.pumpAndSettle();
      expect(faces.homeOrder, ['clock1', 'flow', 'calendar']);
    });

    testWidgets('gated face is distinct from a hidden face', (tester) async {
      await pumpSettings(tester);
      // Calendar has no events/entities loaded beyond its entity
      // list, but its face is gated: it is unavailable until the
      // adapter reports it, yet it still appears in Settings.
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text('No matching devices yet'), findsOneWidget);
      expect(faces.homeFaces.map((f) => f.id), isNot(contains('calendar')));
    });

    testWidgets('calendar picker searches and saves the existing format',
        (tester) async {
      await pumpSettings(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('advanced-settings')));
      await tester.tap(find.byKey(const ValueKey('advanced-settings')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('calendar-search')));
      await tester.enterText(
        find.byKey(const ValueKey('calendar-search')),
        'fam',
      );
      await tester.pumpAndSettle();
      expect(find.text('Family'), findsOneWidget);
      expect(find.text('Work'), findsNothing);
      await tester.ensureVisible(find.text('Family'));
      await tester.tap(find.text('Family'));
      await tester.pumpAndSettle();
      expect(calendars.selectedCalendarIds, contains('calendar.family'));
      expect(
        await settings.getSelectedCalendarIds(),
        contains('calendar.family'),
      );
    });

    testWidgets('favourites picker saves the one new key', (tester) async {
      await pumpSettings(tester);
      await tester.ensureVisible(find.text('Kitchen'));
      await tester.tap(find.text('Kitchen'));
      await tester.pumpAndSettle();
      expect(modular.favouriteIds, contains('light.kitchen'));
      expect(
        await settings.getHomeFavourites(),
        contains('light.kitchen'),
      );
    });

    testWidgets('zone picker searches the curated zones', (tester) async {
      await pumpSettings(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('advanced-settings')));
      await tester.tap(find.byKey(const ValueKey('advanced-settings')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('zone-search')));
      await tester.enterText(
        find.byKey(const ValueKey('zone-search')),
        'salvador',
      );
      await tester.pumpAndSettle();
      expect(find.text('El Salvador'), findsOneWidget);
      expect(find.text('Tokyo'), findsNothing);
      await tester.ensureVisible(find.text('El Salvador'));
      await tester.tap(find.text('El Salvador'));
      await tester.pumpAndSettle();
      expect(worldClock.zones, contains('America/El_Salvador'));
    });
  });

  group('First-run wizard', () {
    late FaceController faces;
    late HomeModularController modular;

    setUp(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      faces = await _faces(const [
        IdleFaceInfo(id: 'clock1', title: 'Clock'),
        IdleFaceInfo(id: 'flow', title: 'Flow'),
      ]);
      modular = HomeModularController();
      modular.setSnapshot(_modularSnapshot());
    });

    testWidgets('login step shows setup, faces step hides, favourites done',
        (tester) async {
      var done = false;
      final savedFavourites = <List<String>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: FirstRunWizard(
            key: const ValueKey('wizard-login'),
            settings: SettingsStore(),
            faceController: faces,
            homeModularController: modular,
            onUrlSaved: (_) {},
            onFavouritesChanged: savedFavourites.add,
            onDone: () => done = true,
          ),
        ),
      );
      expect(find.text('Connect to Home Assistant'), findsOneWidget);
      // Drive the later steps directly (login needs a probe);
      // a fresh key gives the wizard fresh step state.
      await tester.pumpWidget(
        MaterialApp(
          home: FirstRunWizard(
            key: const ValueKey('wizard-faces'),
            settings: SettingsStore(),
            faceController: faces,
            homeModularController: modular,
            onUrlSaved: (_) {},
            onFavouritesChanged: savedFavourites.add,
            onDone: () => done = true,
            initialStep: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 3 — Pick faces'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('wizard-face-show-flow')));
      await tester.pumpAndSettle();
      expect(faces.hidden, contains('flow'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 3 — Pick favourites'), findsOneWidget);
      await tester.ensureVisible(find.text('Kitchen'));
      await tester.ensureVisible(find.text('Kitchen'));
      await tester.tap(find.text('Kitchen'));
      await tester.pumpAndSettle();
      expect(modular.favouriteIds, contains('light.kitchen'));
      expect(savedFavourites.last, contains('light.kitchen'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(done, isTrue);
    });

    testWidgets('favourites step with no devices keeps the default',
        (tester) async {
      var done = false;
      final emptyModular = HomeModularController();
      await tester.pumpWidget(
        MaterialApp(
          home: FirstRunWizard(
            settings: SettingsStore(),
            faceController: faces,
            homeModularController: emptyModular,
            onUrlSaved: (_) {},
            onDone: () => done = true,
            initialStep: 2,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No Home devices yet'), findsOneWidget);
      expect(emptyModular.favouriteIds, isEmpty);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(done, isTrue);
    });
  });
}
