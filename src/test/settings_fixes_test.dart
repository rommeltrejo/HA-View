import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/settings_screen.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/theme_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_seize.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('Settings fixes', () {
    late SettingsStore settings;
    late FaceController faces;
    late CalendarController calendars;
    late TimerController timers;
    late TimerSeize seize;

    setUp(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      settings = SettingsStore();
      faces = FaceController(
        settings: settings,
        idleFaces: const [
          IdleFaceInfo(id: 'timer', title: 'Timer'),
          IdleFaceInfo(id: 'calendar', title: 'Calendar'),
        ],
      );
      await faces.load();
      calendars = CalendarController();
      timers = TimerController();
      seize = TimerSeize(faces: faces, timers: timers);
    });

    tearDown(() {
      seize.dispose();
    });

    Future<void> pumpSettings(WidgetTester tester) async {
      // Tall viewport so the whole list builds at once,
      // including the collapsed Advanced section's rows
      // once it is expanded.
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
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> openAdvanced(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Advanced'));
      await tester.tap(find.text('Advanced'));
      await tester.pumpAndSettle();
    }

    Finder delayField(WidgetTester tester) {
      return find.descendant(
        of: find.widgetWithText(
          ListTile,
          'Show timer face after (seconds)',
        ),
        matching: find.byType(TextField),
      );
    }

    test('stored timer settings default show-others off', () async {
      final stored = await settings.getTimerSettings();
      expect(stored.enabled, isTrue);
      expect(stored.delaySeconds, 3);
      expect(stored.showOthers, isFalse);
    });

    testWidgets('enable subtitle describes the on-state', (tester) async {
      await pumpSettings(tester);
      await openAdvanced(tester);
      expect(
        find.text(
          'When on, a starting timer opens the timer face '
          'after the delay below.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('A starting timer does not open the timer face.'),
        findsNothing,
      );
    });

    testWidgets('delay saves as you type, bad input keeps stored delay',
        (tester) async {
      await pumpSettings(tester);
      await openAdvanced(tester);
      expect(find.text('Save timer'), findsNothing);
      await tester.enterText(delayField(tester), '7');
      await tester.pumpAndSettle();
      expect(
        (await settings.getTimerSettings()).delaySeconds,
        7,
      );
      expect(find.text('Enter a timer delay 0–30 seconds.'), findsNothing);
      await tester.enterText(delayField(tester), 'xx');
      await tester.pumpAndSettle();
      expect(
        (await settings.getTimerSettings()).delaySeconds,
        7,
      );
      expect(
        find.text('Enter a timer delay 0–30 seconds.'),
        findsOneWidget,
      );
    });

    testWidgets('flipping a toggle does not rewrite the delay',
        (tester) async {
      await settings.setTimerSettings(
        const TimerSettings(
          enabled: true,
          delaySeconds: 9,
          showOthers: false,
        ),
      );
      await pumpSettings(tester);
      await openAdvanced(tester);
      // The delay box holds junk; flipping Show other timers
      // must not reset the stored delay to 3.
      await tester.enterText(delayField(tester), 'xx');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show other timers'));
      await tester.pumpAndSettle();
      expect(
        (await settings.getTimerSettings()).delaySeconds,
        9,
      );
      expect(
        (await settings.getTimerSettings()).showOthers,
        isTrue,
      );
    });

    testWidgets('picker shows loading until entities arrive', (
      tester,
    ) async {
      await pumpSettings(tester);
      await openAdvanced(tester);
      expect(find.text('Loading calendars…'), findsOneWidget);
      expect(find.text('No calendars found.'), findsNothing);
      calendars.setEntities([
        const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Loading calendars…'), findsNothing);
      expect(find.text('Family'), findsOneWidget);
    });

    testWidgets('picker shows no-calendars only after an empty load', (
      tester,
    ) async {
      calendars.setEntities([]);
      await pumpSettings(tester);
      await openAdvanced(tester);
      expect(find.text('No calendars found.'), findsOneWidget);
    });

    testWidgets('eight selected calendars show the cap note', (
      tester,
    ) async {
      final ids = List.generate(9, (i) => 'calendar.c$i');
      calendars.setEntities(
        ids
            .map((id) => CalendarEntity(entityId: id, name: id))
            .toList(),
      );
      await settings.setSelectedCalendarIds(ids.take(8).toSet());
      await pumpSettings(tester);
      await openAdvanced(tester);
      expect(find.text('Maximum 8 calendars.'), findsOneWidget);
    });
  });
}
