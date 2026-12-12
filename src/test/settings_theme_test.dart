import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/settings_screen.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/theme_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_seize.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('Settings theme', () {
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

    Future<void> pumpSettings(WidgetTester tester, ThemeMode mode) async {
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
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

    ThemeData themeSeen(WidgetTester tester) {
      final ctx = tester.element(find.byType(SettingsScreen));
      return Theme.of(ctx);
    }

    testWidgets('Settings is fully light in Light mode', (tester) async {
      await pumpSettings(tester, ThemeMode.light);
      final theme = themeSeen(tester);
      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, AppPalette.light.ground);
      expect(theme.colorScheme.surface, AppPalette.light.surface);
      expect(theme.colorScheme.onSurface, AppPalette.light.text);
      // The theme picker itself renders in light mode.
      expect(find.byType(SegmentedButton<AppThemeMode>), findsOneWidget);
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('Settings is fully dark in Dark mode', (tester) async {
      await pumpSettings(tester, ThemeMode.dark);
      final theme = themeSeen(tester);
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AppPalette.dark.ground);
      expect(theme.colorScheme.surface, AppPalette.dark.surface);
      expect(theme.colorScheme.onSurface, AppPalette.dark.text);
      expect(find.byType(SegmentedButton<AppThemeMode>), findsOneWidget);
      expect(find.text('Settings'), findsWidgets);
    });
  });
}
