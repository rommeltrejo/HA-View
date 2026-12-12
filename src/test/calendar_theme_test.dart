import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/calendar_face.dart';
import 'package:ha_view/faces/calendar_app.dart';
import 'package:ha_view/faces/upcoming_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/calendar_controller.dart';
import 'package:ha_view/services/calendar_data.dart';

void main() {
  group('Calendar theme', () {
    CalendarController seededController() {
      final controller = CalendarController();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      controller.setEntities([
        const CalendarEntity(entityId: 'calendar.family', name: 'Family'),
      ]);
      controller.setEvents([
        CalendarEvent(
          id: '1',
          calendarEntity: 'calendar.family',
          summary: 'Morning planning',
          start: DateTime(today.year, today.month, today.day, 9),
          end: DateTime(today.year, today.month, today.day, 10),
          allDay: false,
          location: '',
        ),
        CalendarEvent(
          id: '2',
          calendarEntity: 'calendar.family',
          summary: 'Birthday',
          start: DateTime(today.year, today.month, today.day),
          end: DateTime(today.year, today.month, today.day + 1),
          allDay: true,
          location: '',
        ),
      ]);
      return controller;
    }

    Future<void> pumpSurface(
      WidgetTester tester,
      ThemeMode mode,
      Widget child,
    ) async {
      // 1280x800 is the real kiosk size: the face scales its
      // type from the window's smaller side, so a tall test
      // window would inflate the headings and overflow the row.
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: SizedBox(width: 1280, height: 800, child: child),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    void expectPaletteTheme(
      WidgetTester tester,
      Finder scope,
      AppPalette palette,
    ) {
      final theme = Theme.of(tester.element(scope));
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    Finder groundContainer(AppPalette palette) => find.byWidgetPredicate(
      (widget) => widget is Container && widget.color == palette.ground,
    );

    Finder pillContainer(Color pill) => find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color == pill,
    );

    Finder dateTexts(Color color) => find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.style?.color == color &&
          (widget.style?.fontSize ?? 0) < 100,
    );

    testWidgets('Calendar face is fully light in Light mode', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.light,
        CalendarView(calendarController: controller),
      );
      expectPaletteTheme(tester, find.byType(CalendarView), AppPalette.light);
      expect(groundContainer(AppPalette.light), findsOneWidget);
      // Red header and dark-blue dates, as in the photo.
      expect(dateTexts(const Color(0xFFEF6C60)), findsWidgets);
      expect(dateTexts(const Color(0xFF1E3A5F)), findsWidgets);
      // Today: huge red digit behind the grid, white number
      // in the dark-blue circle.
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == '${today.day}' &&
              widget.style?.color ==
                  const Color(0xFFEF6C60).withValues(alpha: 0.38) &&
              (widget.style?.fontSize ?? 0) > 300,
        ),
        findsWidgets,
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == '${today.day}' &&
              widget.style?.color == Colors.white,
        ),
        findsOneWidget,
      );
      // Past dates are dimmed black at 35%, as before.
      final yesterday = today.subtract(const Duration(days: 1));
      final past = tester.widgetList<Text>(
        find.byWidgetPredicate(
          (widget) => widget is Text && widget.data == '${yesterday.day}',
        ),
      );
      expect(past, isNotEmpty);
      for (final text in past) {
        expect(text.style?.color, Colors.black.withValues(alpha: 0.35));
      }
    });

    testWidgets('Calendar face is fully dark in Dark mode', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.dark,
        CalendarView(calendarController: controller),
      );
      expectPaletteTheme(tester, find.byType(CalendarView), AppPalette.dark);
      expect(groundContainer(AppPalette.dark), findsOneWidget);
      // The photo blue is unreadable on the dark ground, so
      // dates and weekday letters use the lighter steel-blue
      // — and the old blue appears nowhere.
      expect(dateTexts(const Color(0xFF8FB8D8)), findsWidgets);
      expect(dateTexts(const Color(0xFF1E3A5F)), findsNothing);
      // Red header and huge red digit stay; the today number
      // stays white in its circle.
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      expect(dateTexts(const Color(0xFFEF6C60)), findsWidgets);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == '${today.day}' &&
              widget.style?.color ==
                  const Color(0xFFEF6C60).withValues(alpha: 0.38) &&
              (widget.style?.fontSize ?? 0) > 300,
        ),
        findsWidgets,
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == '${today.day}' &&
              widget.style?.color == Colors.white,
        ),
        findsOneWidget,
      );
      // Past dates are dimmed palette text at 35%.
      final yesterday = today.subtract(const Duration(days: 1));
      final past = tester.widgetList<Text>(
        find.byWidgetPredicate(
          (widget) => widget is Text && widget.data == '${yesterday.day}',
        ),
      );
      expect(past, isNotEmpty);
      for (final text in past) {
        expect(
          text.style?.color,
          AppPalette.dark.text.withValues(alpha: 0.35),
        );
      }
    });

    testWidgets('Calendar app is fully light in Light mode', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.light,
        CalendarAppView(calendarController: controller),
      );
      expectPaletteTheme(
        tester,
        find.byType(CalendarAppView),
        AppPalette.light,
      );
      expect(groundContainer(AppPalette.light), findsOneWidget);
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Morning planning'), findsOneWidget);
      expect(find.text('Birthday'), findsOneWidget);
      // Pale pills, dark title text, pale selected cell.
      expect(pillContainer(const Color(0xFFDCEEFF)), findsWidgets);
      expect(pillContainer(const Color(0xFFFFF3D6)), findsOneWidget);
      final title = tester.widget<Text>(find.text('Morning planning'));
      expect(title.style?.color, const Color(0xFF1C1C1E));
    });

    testWidgets('Calendar app is fully dark in Dark mode', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.dark,
        CalendarAppView(calendarController: controller),
      );
      expectPaletteTheme(
        tester,
        find.byType(CalendarAppView),
        AppPalette.dark,
      );
      expect(groundContainer(AppPalette.dark), findsOneWidget);
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Morning planning'), findsOneWidget);
      expect(find.text('Birthday'), findsOneWidget);
      // No pale panels anywhere: dark-tinted pills, light
      // title text on them.
      expect(pillContainer(const Color(0xFF1A2C44)), findsOneWidget);
      expect(pillContainer(const Color(0xFF40331A)), findsOneWidget);
      expect(pillContainer(const Color(0xFFDCEEFF)), findsNothing);
      expect(pillContainer(const Color(0xFFFFF3D6)), findsNothing);
      final title = tester.widget<Text>(find.text('Morning planning'));
      expect(title.style?.color, AppPalette.dark.text);
      // Dates use the lighter steel-blue, never the photo blue.
      expect(dateTexts(const Color(0xFF8FB8D8)), findsWidgets);
      expect(dateTexts(const Color(0xFF1E3A5F)), findsNothing);
    });

    testWidgets('Upcoming is fully light in Light mode', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.light,
        UpcomingView(calendarController: controller),
      );
      expectPaletteTheme(tester, find.byType(UpcomingView), AppPalette.light);
      expect(groundContainer(AppPalette.light), findsOneWidget);
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text('Birthday'), findsOneWidget);
      expect(pillContainer(const Color(0xFFFFF3D6)), findsOneWidget);
    });

    testWidgets('Upcoming is fully dark in Dark mode', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.dark,
        UpcomingView(calendarController: controller),
      );
      expectPaletteTheme(tester, find.byType(UpcomingView), AppPalette.dark);
      expect(groundContainer(AppPalette.dark), findsOneWidget);
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text('Birthday'), findsOneWidget);
      expect(pillContainer(const Color(0xFF40331A)), findsOneWidget);
      expect(pillContainer(const Color(0xFFFFF3D6)), findsNothing);
    });

    testWidgets('Add/edit dialog follows the light theme', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.light,
        CalendarAppView(calendarController: controller),
      );
      await tester.tap(find.byTooltip('Edit event').first);
      await tester.pumpAndSettle();
      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      final dialog = tester.widget<Dialog>(find.byType(Dialog));
      expect(dialog.backgroundColor, AppPalette.light.surface);
    });

    testWidgets('Add/edit dialog follows the dark theme', (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.dark,
        CalendarAppView(calendarController: controller),
      );
      await tester.tap(find.byTooltip('Edit event').first);
      await tester.pumpAndSettle();
      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      final dialog = tester.widget<Dialog>(find.byType(Dialog));
      expect(dialog.backgroundColor, AppPalette.dark.surface);
      // No forced-light wrapper anywhere in the dialog.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CupertinoTheme &&
              widget.data.brightness == Brightness.light,
        ),
        findsNothing,
      );
    });

    testWidgets('Delete action sheet follows the dark theme',
        (tester) async {
      final controller = seededController();
      await pumpSurface(
        tester,
        ThemeMode.dark,
        CalendarAppView(calendarController: controller),
      );
      await tester.tap(find.byTooltip('Delete event').first);
      await tester.pumpAndSettle();
      expect(find.text('Delete event?'), findsOneWidget);
      expect(find.text('Delete Event'), findsOneWidget);
      // The forced-light wrapper is gone: no light
      // CupertinoTheme anywhere in the sheet.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CupertinoTheme &&
              widget.data.brightness == Brightness.light,
        ),
        findsNothing,
      );
    });
  });
}
