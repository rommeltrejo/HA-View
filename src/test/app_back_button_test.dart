import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/alarm_face.dart';
import 'package:ha_view/faces/calendar_app.dart';
import 'package:ha_view/faces/find_my_face.dart';
import 'package:ha_view/faces/home_camera_face.dart';
import 'package:ha_view/faces/home_modular_app.dart';
import 'package:ha_view/faces/media_face.dart';
import 'package:ha_view/faces/photos_face.dart';
import 'package:ha_view/faces/reminders_app.dart';
import 'package:ha_view/faces/timer_face.dart';
import 'package:ha_view/faces/weather_app.dart';
import 'package:ha_view/screens/world_clock_screen.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/find_my_controller.dart';
import 'package:ha_view/services/home_camera_controller.dart';
import 'package:ha_view/services/home_modular_controller.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/todo_controller.dart';
import 'package:ha_view/services/todo_data.dart';
import 'package:ha_view/services/home_camera_data.dart';
import 'package:ha_view/services/weather_controller.dart';
import 'package:ha_view/services/world_clock_controller.dart';
import 'package:ha_view/widgets/app_back_gestures.dart';

/// Every app view shows a visible back button when given onBack,
/// and tapping it calls back. Without onBack there is no button
/// — never a dead control. The scrim form (Weather, Media,
/// Photos, Home Camera, Home Modular) uses the same 'Back'
/// tooltip as the plain form, so one finder covers both.
void main() {
  Future<void> pumpApp(WidgetTester tester, Widget view) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: view)),
    );
    await tester.pump();
  }

  TodoController todoController() {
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
      ),
    ]);
    return controller;
  }

  /// One entry per app view: name, and a builder that takes the
  /// back callback (null for the no-button case).
  final views = <({String name, Widget Function(void Function()?) build})>[
    (
      name: 'alarms',
      build: (onBack) {
        final controller = AlarmController();
        controller.addAlarm(timeMinutes: 7 * 60, label: 'Test');
        return AlarmView(controller: controller, onBack: onBack);
      },
    ),
    (
      name: 'timers',
      build: (onBack) => TimerView(
            timerController: TimerController(),
            onBack: onBack,
          ),
    ),
    (
      name: 'calendar',
      build: (onBack) => CalendarAppView(
            calendarController: CalendarController(),
            onBack: onBack,
          ),
    ),
    (
      name: 'weather',
      build: (onBack) => WeatherAppView(
            weatherController: WeatherController(),
            onBack: onBack,
          ),
    ),
    (
      name: 'media',
      build: (onBack) => MediaView(
            controller: MediaController(),
            onBack: onBack,
          ),
    ),
    (
      name: 'photos',
      build: (onBack) => PhotosAppView(
            controller: HomeCameraController(),
            onBack: onBack,
          ),
    ),
    (
      name: 'world-clock',
      build: (onBack) => WorldClockAppView(
            controller: WorldClockController(),
            onBack: onBack,
          ),
    ),
    (
      name: 'find-my',
      build: (onBack) => FindMyView(
            controller: FindMyController(),
            onBack: onBack,
          ),
    ),
    (
      name: 'home-modular',
      build: (onBack) => HomeModularView(
            controller: HomeModularController(),
            onCameraTileTap: () {},
            onBack: onBack,
          ),
    ),
    (
      name: 'reminders',
      build: (onBack) => RemindersView(
            controller: todoController(),
            startAtOverview: true,
            onBack: onBack,
          ),
    ),
    (
      name: 'home-camera',
      build: (onBack) => HomeCameraView(
            controller: HomeCameraController(),
            onBack: onBack,
          ),
    ),
  ];

  for (final view in views) {
    testWidgets('${view.name} back button calls onBack', (tester) async {
      var backed = false;
      await pumpApp(tester, view.build(() => backed = true));
      expect(find.byTooltip('Back'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(backed, isTrue);
    });

    testWidgets('${view.name} shows no back button without onBack',
        (tester) async {
      await pumpApp(tester, view.build(null));
      expect(find.byTooltip('Back'), findsNothing);
    });
  }

  testWidgets('timer glance shows no back button even with onBack',
      (tester) async {
    await pumpApp(
      tester,
      TimerView(
        timerController: TimerController(),
        glance: true,
        onBack: () {},
      ),
    );
    expect(find.byTooltip('Back'), findsNothing);
  });

  testWidgets('home camera face shows no back button even with onBack',
      (tester) async {
    await pumpApp(
      tester,
      HomeCameraView(
        controller: HomeCameraController(),
        onTileTap: (_) {},
        onBack: () {},
      ),
    );
    expect(find.byTooltip('Back'), findsNothing);
  });

  // Back is a real back button: an internal step runs first,
  // and only then does back leave the app.
  testWidgets('home camera back collapses the enlarged camera first',
      (tester) async {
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
        entityId: 'camera.backyard',
        name: 'Backyard',
        state: 'streaming',
        stateLabel: 'Streaming',
        entityPicture: null,
      ),
    ]);
    controller.toggleExpanded('camera.front_door');
    var backs = 0;
    await pumpApp(
      tester,
      HomeCameraView(
        controller: controller,
        onBack: () => backs++,
        backController: AppBackController(),
      ),
    );
    expect(controller.expanded?.entityId, 'camera.front_door');
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    // First back: grid again, app not left.
    expect(controller.expanded, isNull);
    expect(backs, 0);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    expect(backs, 1);
  });

  testWidgets('reminders back returns to the lists overview first',
      (tester) async {
    final backController = AppBackController();
    var backs = 0;
    await pumpApp(
      tester,
      RemindersView(
        controller: todoController(),
        onBack: () => backs++,
        backController: backController,
      ),
    );
    // Opens drilled into the default list.
    expect(find.byTooltip('Back to lists'), findsOneWidget);
    expect(backController.handleBack(), isTrue);
    await tester.pump();
    expect(find.text('Reminders'), findsOneWidget);
    expect(backs, 0);
    // At the overview there is no internal step left.
    expect(backController.handleBack(), isFalse);
  });

  testWidgets('weather back closes the locations menu first',
      (tester) async {
    final backController = AppBackController();
    var backs = 0;
    await pumpApp(
      tester,
      WeatherAppView(
        weatherController: WeatherController(),
        onBack: () => backs++,
        backController: backController,
      ),
    );
    await tester.tap(find.byIcon(Icons.list));
    await tester.pump();
    expect(find.text('Weather'), findsOneWidget);
    expect(backController.handleBack(), isTrue);
    await tester.pump();
    expect(find.text('Weather'), findsNothing);
    expect(backs, 0);
    expect(backController.handleBack(), isFalse);
  });
}
