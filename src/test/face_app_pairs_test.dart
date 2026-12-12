import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/alarm_face.dart';
import 'package:ha_view/faces/calendar_app.dart';
import 'package:ha_view/faces/upcoming_face.dart';
import 'package:ha_view/faces/doorbell_face.dart';
import 'package:ha_view/faces/home_camera_face.dart';
import 'package:ha_view/faces/home_modular_face.dart';
import 'package:ha_view/faces/home_modular_app.dart';
import 'package:ha_view/faces/media_face.dart';
import 'package:ha_view/faces/photos_face.dart';
import 'package:ha_view/faces/reminders_face.dart';
import 'package:ha_view/faces/reminders_app.dart';
import 'package:ha_view/faces/timer_face.dart';
import 'package:ha_view/faces/weather_face.dart';
import 'package:ha_view/faces/weather_app.dart';
import 'package:ha_view/screens/apps_drawer_screen.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/services/alarm_schedule.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/doorbell_controller.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/home_camera_controller.dart';
import 'package:ha_view/services/home_camera_data.dart';
import 'package:ha_view/services/home_modular_controller.dart';
import 'package:ha_view/services/home_modular_data.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/media_data.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/todo_data.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/weather_data.dart';
import 'package:ha_view/widgets/complication_tile.dart';
import 'fake_face_settings.dart';

TimerController _timerController() {
  final controller = TimerController();
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  controller.setTimers([
    TimerEntity(
      entityId: 'timer.pasta',
      name: 'Pasta',
      state: 'active',
      durationSeconds: 600,
      remainingSeconds: 300,
      finishesAtMs: nowMs + 300000,
    ),
    TimerEntity(
      entityId: 'timer.tea',
      name: 'Tea',
      state: 'paused',
      durationSeconds: 180,
      remainingSeconds: 90,
      finishesAtMs: null,
    ),
  ]);
  return controller;
}

WeatherController _weatherController() {
  final controller = WeatherController();
  controller.setEntities([
    const WeatherEntity(
      entityId: 'weather.home',
      name: 'Home',
      condition: 'sunny',
      temperature: 20,
      temperatureUnit: '°C',
      feelsLike: 19,
      humidity: 40,
      windSpeed: 5,
      windUnit: 'km/h',
      supportedFeatures: 3,
    ),
  ]);
  controller.setForecast(
    jsonEncode([
      for (var i = 0; i < 4; i++)
        {
          'datetime': DateTime.now()
              .add(Duration(hours: i + 1))
              .toIso8601String(),
          'temperature': 20.0 + i,
          'condition': 'sunny',
          'precipitation_probability': 10,
        },
    ]),
    type: 'hourly',
  );
  controller.setDailyForecast(
    jsonEncode([
      {
        'datetime': DateTime.now().toIso8601String(),
        'temperature': 24,
        'templow': 16,
        'condition': 'sunny',
      },
      {
        'datetime': DateTime.now()
            .add(const Duration(days: 1))
            .toIso8601String(),
        'temperature': 22,
        'templow': 14,
        'condition': 'cloudy',
      },
    ]),
  );
  return controller;
}

CalendarController _calendarController() {
  final controller = CalendarController();
  final now = DateTime.now();
  controller.setEntities([
    const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
  ]);
  // All-day spanning events, not now+2h: a now+2h event lands
  // tomorrow after 22:00 and broke the today/tomorrow
  // expectations nightly. All-day events belong to their day
  // at any hour, and their ends stay after now, so upcoming
  // still includes them.
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));
  controller.setEvents([
    CalendarEvent(
      id: '1',
      calendarEntity: 'calendar.family',
      summary: 'Next meeting',
      start: today,
      end: tomorrow,
      allDay: true,
      location: '',
    ),
    CalendarEvent(
      id: '2',
      calendarEntity: 'calendar.family',
      summary: 'Later event',
      start: tomorrow,
      end: tomorrow.add(const Duration(days: 1)),
      allDay: true,
      location: '',
    ),
  ]);
  return controller;
}

HomeModularController _modularController() {
  final controller = HomeModularController();
  controller.setSnapshot(
    normalizeModular([
      {
        'entity_id': 'climate.living_room',
        'state': 'heat',
        'attributes': {
          'friendly_name': 'Living Room',
          'current_temperature': 20.4,
          'temperature': 21,
          'min_temp': 15,
          'max_temp': 25,
          'temperature_unit': '°C',
        },
      },
      for (var i = 0; i < 6; i++)
        {
          'entity_id': 'light.room$i',
          'state': 'on',
          'attributes': {'friendly_name': 'Room $i'},
        },
      {
        'entity_id': 'scene.movie',
        'state': 'scening',
        'attributes': {'friendly_name': 'Movie'},
      },
      {
        'entity_id': 'cover.blind',
        'state': 'open',
        'attributes': {'friendly_name': 'Blind', 'current_position': 50},
      },
    ]),
  );
  return controller;
}

MediaPlayerEntity _player(String id, String state, {String? title}) =>
    MediaPlayerEntity(
      entityId: id,
      name: id.replaceFirst('media_player.', 'Player '),
      state: state,
      mediaTitle: title,
      mediaArtist: 'Artist',
      sourceList: const [],
    );

MediaController _mediaController() {
  final controller = MediaController();
  controller.setPlayers([
    _player('media_player.a', 'playing', title: 'Song A'),
    _player('media_player.b', 'playing', title: 'Song B'),
    _player('media_player.c', 'idle', title: 'Song C'),
  ]);
  return controller;
}

TodoController _todoController() {
  final controller = TodoController();
  controller.setLists([
    const TodoListEntity(
      entityId: 'todo.shopping',
      name: 'Shopping',
      incompleteCount: 2,
    ),
  ]);
  controller.setItems([
    const TodoItem(
      listId: 'todo.shopping',
      uid: '1',
      summary: 'Buy milk',
      status: 'needs_action',
      due: '2026-10-30',
    ),
    const TodoItem(
      listId: 'todo.shopping',
      uid: '2',
      summary: 'Buy bread',
      status: 'needs_action',
      due: '2026-11-02',
    ),
    const TodoItem(
      listId: 'todo.shopping',
      uid: '3',
      summary: 'Done thing',
      status: 'completed',
    ),
  ]);
  return controller;
}

DoorbellController _doorbellController() {
  final controller = DoorbellController();
  controller.setStates([
    {
      'entity_id': 'binary_sensor.front_doorbell',
      'state': 'on',
      'attributes': {
        'friendly_name': 'Front Doorbell',
        'device_class': 'doorbell',
      },
    },
    {
      'entity_id': 'binary_sensor.hall_motion',
      'state': 'off',
      'attributes': {'friendly_name': 'Hall Motion', 'device_class': 'motion'},
    },
  ]);
  return controller;
}

HomeCameraController _cameraController() {
  final controller = HomeCameraController();
  controller.setCameras([
    const CameraEntity(
      entityId: 'camera.front_door',
      name: 'Front Door',
      state: 'streaming',
      stateLabel: 'Streaming',
      entityPicture: null,
    ),
    const CameraEntity(
      entityId: 'camera.album_slideshow',
      name: 'Album Slideshow',
      state: 'streaming',
      stateLabel: 'Streaming',
      entityPicture: null,
    ),
  ]);
  return controller;
}

void main() {
  group('Face + App pairs', () {
    testWidgets('Timer face shows the single primary countdown only', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: TimerView(
                timerController: _timerController(),
                glance: true,
                onOpenApp: () => tapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Tea'), findsNothing);
      expect(find.byType(ComplicationTile), findsOneWidget);
      await tester.tap(find.text('Pasta'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Timer app shows other timers with manage controls', (
      tester,
    ) async {
      final controller = _timerController();
      // Show-others defaults off (Roadmap 4); this test
      // exercises the others list, so it turns it on.
      controller.setShowOthers(true);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: TimerView(timerController: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Pasta'), findsOneWidget);
      expect(find.text('Tea'), findsOneWidget);
      // Manage an other timer from the app: cancel Tea. The
      // other timers' Cancel buttons come before the primary
      // timer's pills in the Stack, so the first Cancel is Tea's.
      await tester.tap(find.text('Cancel').first);
      await tester.pump();
      expect(controller.timers.map((t) => t.entityId), ['timer.pasta']);
    });

    testWidgets('Weather face keeps the glance; app shows the grid', (
      tester,
    ) async {
      final controller = _weatherController();
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeatherView(
              weatherController: controller,
              onOpenApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Conditions'), findsNothing);
      expect(find.text('Daily'), findsNothing);
      await tester.tap(find.text('Sunny'));
      await tester.pump();
      expect(tapped, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WeatherAppView(weatherController: controller)),
        ),
      );
      await tester.pump();
      // Roadmap 2 recheck: Conditions hourly strip, not a
      // vertical Hourly list; Daily stays a list below it.
      expect(find.text('Conditions'), findsOneWidget);
      expect(find.text('Now'), findsOneWidget);
      // Taller top + Conditions push Daily below the fold
      // in the 800px test viewport: scroll to it.
      await tester.scrollUntilVisible(
        find.text('Daily'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text('Daily'), findsOneWidget);
      // Daily row shows low / high, hourly cells show one temp.
      expect(find.text('16° / 24°'), findsOneWidget);
    });

    testWidgets('Calendar app is grid + selected day, not a forward list',
        (tester) async {
      final controller = _calendarController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 700,
              child: CalendarAppView(calendarController: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // the app is a month grid with the
      // selected day's events below it. It opens on today,
      // so only today's event shows — tomorrow's event is
      // not in a forward list here (that is Upcoming now).
      // App mode has no big red today digit: today is only
      // the small circle cell, so the huge-digit text style
      // must not appear on the app.
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Add'), findsAtLeastNWidgets(1));
      expect(find.text('S'), findsNWidgets(2));
      expect(find.text('Next meeting'), findsOneWidget);
      expect(find.text('Later event'), findsNothing);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      expect(find.text(fullDayHeader(today)), findsOneWidget);
    });

    testWidgets('Upcoming is the forward date-grouped list', (tester) async {
      final controller = _calendarController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 700,
              child: UpcomingView(calendarController: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // the slim white list that used to
      // be the Calendar app is now Upcoming. Both days show,
      // grouped under full dates, never Today/Tomorrow.
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text(fullDayHeader(today)), findsOneWidget);
      expect(
        find.text(fullDayHeader(today.add(const Duration(days: 1)))),
        findsOneWidget,
      );
      expect(find.text('Next meeting'), findsOneWidget);
      expect(find.text('Later event'), findsOneWidget);
    });

    test(
      'Upcoming is not a Home face but its agenda lives in the app',
      () async {
        final controller = FaceController(
          settings: FakeFaceSettings(),
          idleFaces: const [
            IdleFaceInfo(id: 'clock1', title: 'Clock'),
            IdleFaceInfo(id: 'calendar', title: 'Calendar'),
            IdleFaceInfo(id: 'timer', title: 'Timer'),
            IdleFaceInfo(id: 'home-modular', title: 'Home'),
            IdleFaceInfo(id: 'home-camera', title: 'Cameras'),
            IdleFaceInfo(id: 'media', title: 'Media'),
            IdleFaceInfo(id: 'reminders', title: 'Reminders'),
            IdleFaceInfo(id: 'doorbell', title: 'Doorbell'),
            IdleFaceInfo(id: 'alarms', title: 'Alarms'),
            IdleFaceInfo(id: 'photos', title: 'Photos'),
          ],
        );
        await controller.load();
        controller.goToFace('clock1');
        expect(
          controller.homeFaces.map((face) => face.id),
          isNot(contains('upcoming')),
        );
        controller.goToFace('upcoming');
        expect(controller.currentId, 'clock1');
      },
    );

    testWidgets('Home face shows favourites only; app shows the grid', (
      tester,
    ) async {
      // Tall viewport: the full view's wide layout fixes the
      // top row to 62% of the height, and the thermostat tile
      // overflows that at the default 800x600 test surface
      // (pre-existing full-view layout, untouched here).
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = _modularController();
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 900,
              child: HomeModularFaceView(
                controller: controller,
                onOpenApp: () => tapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // Documented default: climate + first 3 accessories of 6.
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.text('Room 0'), findsOneWidget);
      expect(find.text('Room 2'), findsOneWidget);
      expect(find.text('Room 3'), findsNothing);
      expect(find.text('Room 5'), findsNothing);
      // Scenes and covers live only in the app.
      expect(find.text('Movie'), findsNothing);
      expect(find.text('Blind'), findsNothing);
      await tester.tap(find.text('Open Home app'));
      await tester.pump();
      expect(tapped, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 1200,
              child: HomeModularView(
                controller: controller,
                onCameraTileTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Room 5'), findsOneWidget);
      expect(find.text('Movie'), findsOneWidget);
      expect(find.text('Blind'), findsOneWidget);
    });

    test('Home favourites default is climate + first accessories, capped', () {
      final favourites = modularFavourites(_modularController().snapshot);
      expect(favourites.climate, isTrue);
      expect(favourites.accessories.map((a) => a.name).toList(), [
        'Room 0',
        'Room 1',
        'Room 2',
      ]);
    });

    testWidgets('Home Camera face grid tile opens the app enlarged', (
      tester,
    ) async {
      final controller = _cameraController();
      var openedId = '';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeCameraView(
              controller: controller,
              onTileTap: (camera) {
                controller.toggleExpanded(camera.entityId);
                openedId = camera.entityId;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      // Face is the grid even after a tile is tapped elsewhere:
      // the enlarged view belongs to the app.
      await tester.tap(find.text('Front Door'));
      await tester.pump();
      expect(openedId, 'camera.front_door');
      expect(controller.expanded?.entityId, 'camera.front_door');
      expect(find.text('Front Door'), findsOneWidget);
      expect(find.text('Album Slideshow'), findsOneWidget);
    });

    testWidgets('Home Camera app shows the enlarged view + dashboard-free', (
      tester,
    ) async {
      final controller = _cameraController();
      controller.toggleExpanded('camera.front_door');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HomeCameraView(controller: controller)),
        ),
      );
      await tester.pump();
      // Enlarged: the grid's second camera is not shown.
      expect(find.text('Album Slideshow'), findsNothing);
      expect(find.text('Front Door'), findsOneWidget);
      // Tap again returns to the grid inside the app.
      await tester.tap(find.text('Front Door'));
      await tester.pump();
      expect(find.text('Album Slideshow'), findsOneWidget);
    });

    testWidgets('Media face shows one playing player; name cycles it', (
      tester,
    ) async {
      final controller = _mediaController();
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaFaceView(
              controller: controller,
              onOpenApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      // Single now-playing player: no list, no controls.
      expect(find.text('Song A'), findsOneWidget);
      expect(find.text('Song B'), findsNothing);
      expect(find.text('Song C'), findsNothing);
      expect(find.byIcon(Icons.play_circle), findsNothing);
      expect(find.byType(Slider), findsNothing);
      // Tap the player name: cycles to the next playing player.
      await tester.tap(find.text('Player a'));
      await tester.pump();
      expect(find.text('Song B'), findsOneWidget);
      expect(find.text('Song A'), findsNothing);
      // Idle players are never cycled to: next cycle wraps.
      await tester.tap(find.text('Player b'));
      await tester.pump();
      expect(find.text('Song A'), findsOneWidget);
      // Tap art/title opens the app.
      await tester.tap(find.text('Song A'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Media app shows the full list, controls act on selected', (
      tester,
    ) async {
      final controller = _mediaController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 900,
              child: MediaView(controller: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      // Song A appears twice: the now-playing title and its own
      // list-row subtitle. The other players appear once each.
      expect(find.text('Song A'), findsWidgets);
      expect(find.text('Song B'), findsOneWidget);
      expect(find.text('Song C'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
    });

    test(
      'Media last-chosen player is transient: a fresh controller resets',
      () {
        final first = _mediaController();
        first.selectPlayer('media_player.b');
        expect(first.lastChosenId, 'media_player.b');
        final fresh = _mediaController();
        expect(fresh.lastChosenId, isNull);
        expect(fresh.selected?.entityId, 'media_player.a');
      },
    );

    test('Media cycle skips idle players and wraps', () {
      final controller = _mediaController();
      // Displayed player is a; the first cycle advances to b.
      controller.cyclePlayingPlayer();
      expect(controller.selected?.entityId, 'media_player.b');
      controller.cyclePlayingPlayer();
      expect(controller.selected?.entityId, 'media_player.a');
      controller.cyclePlayingPlayer();
      expect(controller.selected?.entityId, 'media_player.b');
      // Nothing playing: no-op, selection untouched.
      final idleOnly = MediaController();
      idleOnly.setPlayers([_player('media_player.c', 'idle')]);
      idleOnly.cyclePlayingPlayer();
      expect(idleOnly.selected?.entityId, 'media_player.c');
    });

    testWidgets('Reminders face shows next due + count only', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RemindersFaceView(
              controller: _todoController(),
              onOpenApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('2 to do'), findsOneWidget);
      expect(find.text('Buy milk'), findsOneWidget);
      expect(find.text('Due 2026-10-30'), findsOneWidget);
      // The later item, the completed item, and the add field
      // live only in the app.
      expect(find.text('Buy bread'), findsNothing);
      expect(find.text('Done thing'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Buy milk'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Reminders app shows the full list with add field', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RemindersView(controller: _todoController())),
        ),
      );
      await tester.pump();
      // The app opens in the default list (here the only
      // list, Shopping) every time, not in the overview.
      expect(find.text('Shopping'), findsOneWidget);
      expect(find.text('Buy milk'), findsOneWidget);
      expect(find.text('Buy bread'), findsOneWidget);
      expect(find.text('Done thing'), findsOneWidget);
      // Apple pattern: no text box until the floating
      // plus is tapped.
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.byTooltip('New Reminder'));
      await tester.pump();
      // Name field, plus the description field and a
      // due-date control (this list supports both).
      expect(find.text('Add a reminder'), findsOneWidget);
      expect(find.text('Description'), findsOneWidget);
      expect(find.text('Due date'), findsOneWidget);
      // Cancel, then back to the overview with the arrow.
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.tap(find.byTooltip('Back to lists'));
      await tester.pump();
      expect(find.text('Shopping'), findsOneWidget);
      expect(find.text('Buy milk'), findsNothing);
    });

    testWidgets('Doorbell face shows ring alerts only, tap opens Cameras', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DoorbellView(
              controller: _doorbellController(),
              glance: true,
              onOpenApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Front Doorbell'), findsOneWidget);
      expect(find.text('Hall Motion'), findsNothing);
      await tester.tap(find.text('Front Doorbell'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Doorbell face with no ring shows quiet state, no tap', (
      tester,
    ) async {
      final controller = DoorbellController();
      controller.setStates([
        {
          'entity_id': 'binary_sensor.hall_motion',
          'state': 'off',
          'attributes': {
            'friendly_name': 'Hall Motion',
            'device_class': 'motion',
          },
        },
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DoorbellView(controller: controller, glance: true),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('No doorbell ring'), findsOneWidget);
      expect(find.byType(ComplicationTile), findsNothing);
    });

    testWidgets('Doorbell ring banner sits above the Camera app feeds', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                DoorbellAlertBanner(controller: _doorbellController()),
                Expanded(
                  child: HomeCameraView(controller: _cameraController()),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Front Doorbell'), findsWidgets);
      expect(find.text('Front Door'), findsOneWidget);
    });

    testWidgets('Alarms face shows the active alarm only, tap opens app', (
      tester,
    ) async {
      final controller = AlarmController();
      final now = DateTime.now();
      controller.addAlarm(
        timeMinutes: now.hour * 60 + now.minute,
        label: 'Wake up',
      );
      // Three hours out, wrapping past midnight: a fixed
      // 23:00 alarm changes sides at 23:00 (23:00 + 1h is
      // the next day), so its relation to now must not be
      // baked into the fixture.
      controller.addAlarm(
        timeMinutes: (now.hour * 60 + now.minute + 180) % 1440,
        label: 'Later alarm',
      );
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AlarmFaceView(
              controller: controller,
              onOpenApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      // The face shows one alarm: the firing one, or (if
      // the minute ticked past during setup) the next one.
      // Derive the expectation from the controller instead
      // of assuming the wall minute held still.
      final active = controller.activeAlarmAt(DateTime.now());
      final shownLabel = active?.label ??
          controller.alarms
              .map(
                (a) => (
                  alarm: a,
                  fire: nextAlarmFireTime(a.timeMinutes, DateTime.now()),
                ),
              )
              .reduce((a, b) => a.fire.isBefore(b.fire) ? a : b)
              .alarm
              .label;
      expect(find.text(shownLabel), findsOneWidget);
      // The management list and add form live only in the app.
      expect(find.byKey(const ValueKey('alarms-add')), findsNothing);
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text(shownLabel));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Alarms app shows management (list + add + toggles)', (
      tester,
    ) async {
      final controller = AlarmController();
      // Two hours out, wrapping past midnight: a fixed
      // 07:30 alarm fires at 07:30 and the app shows the
      // alert instead of the management list.
      final now = DateTime.now();
      controller.addAlarm(
        timeMinutes: (now.hour * 60 + now.minute + 120) % 1440,
        label: 'Morning',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AlarmView(controller: controller)),
        ),
      );
      await tester.pump();
      expect(find.text('Morning'), findsOneWidget);
      // The add form is a + button opening a picker sheet, not
      // typed Hour/Min boxes.
      expect(find.byKey(const ValueKey('alarms-add')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets('Photos face feed taps to the Photos app', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PhotosView(
              controller: _cameraController(),
              onOpenApp: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Album Slideshow'), findsOneWidget);
      await tester.tap(find.text('Album Slideshow'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Photos app browses photo cameras only', (tester) async {
      final controller = _cameraController();
      controller.setCameras([
        const CameraEntity(
          entityId: 'camera.front_door',
          name: 'Front Door',
          state: 'streaming',
          stateLabel: 'Streaming',
          entityPicture: null,
        ),
        const CameraEntity(
          entityId: 'camera.album_slideshow',
          name: 'Album Slideshow',
          state: 'streaming',
          stateLabel: 'Streaming',
          entityPicture: null,
        ),
        const CameraEntity(
          entityId: 'camera.immich_feed',
          name: 'Immich Feed',
          state: 'streaming',
          stateLabel: 'Streaming',
          entityPicture: null,
        ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PhotosAppView(controller: controller)),
        ),
      );
      await tester.pump();
      // The app's feed defaults to the first photo camera, and
      // the chooser offers only photo cameras — no security cam.
      expect(find.text('Album Slideshow'), findsWidgets);
      expect(find.text('Immich Feed'), findsOneWidget);
      expect(find.text('Front Door'), findsNothing);
      await tester.tap(find.text('Immich Feed'));
      await tester.pump();
      expect(find.text('Immich Feed'), findsWidgets);
    });

    testWidgets('Photos app with no photo feed is gated out', (tester) async {
      final controller = HomeCameraController();
      controller.setCameras([
        const CameraEntity(
          entityId: 'camera.front_door',
          name: 'Front Door',
          state: 'streaming',
          stateLabel: 'Streaming',
          entityPicture: null,
        ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PhotosAppView(controller: controller)),
        ),
      );
      await tester.pump();
      expect(find.text('No photo feed found'), findsOneWidget);
    });

    testWidgets('Drawer lists face/app pair apps, no Doorbell entry', (
      tester,
    ) async {
      var opened = '';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppsDrawerScreen(
              onOpenHa: () {},
              onOpenSettings: () {},
              onBackToHome: () {},
              apps: [
                AppDrawerEntry(
                  id: 'timer',
                  label: 'Timer',
                  icon: Icons.timer,
                  onTap: () => opened = 'timer',
                ),
                AppDrawerEntry(
                  id: 'weather',
                  label: 'Weather',
                  icon: Icons.wb_sunny,
                  onTap: () => opened = 'weather',
                ),
                AppDrawerEntry(
                  id: 'home-camera',
                  label: 'Cameras',
                  icon: Icons.videocam,
                  onTap: () => opened = 'home-camera',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Home Assistant'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Timer'), findsOneWidget);
      expect(find.text('Cameras'), findsOneWidget);
      expect(find.text('Doorbell'), findsNothing);
      await tester.tap(find.text('Timer'));
      await tester.pump();
      expect(opened, 'timer');
    });
  });
}
