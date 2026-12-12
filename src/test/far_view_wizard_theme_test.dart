import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/first_run_wizard.dart';
import 'package:ha_view/screens/setup_screen.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/home_modular_controller.dart';
import 'package:ha_view/services/home_modular_data.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/widgets/dimmed_clock_aod.dart';
import 'package:ha_view/widgets/far_face_view.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'fake_face_settings.dart';

Future<FaceController> _faces() async {
  final controller = FaceController(
    settings: FakeFaceSettings(),
    idleFaces: const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
    ],
  );
  await controller.load();
  return controller;
}

HomeModularController _modular() {
  final controller = HomeModularController();
  controller.setSnapshot(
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
  return controller;
}

void main() {
  group('Far view + wizard + setup theme', () {
    late FaceController faces;
    late HomeModularController modular;

    setUp(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      faces = await _faces();
      modular = _modular();
    });

    Widget app(ThemeMode mode, Widget home) {
      return MaterialApp(
        theme: AppPalette.light.themeData,
        darkTheme: AppPalette.dark.themeData,
        themeMode: mode,
        home: home,
      );
    }

    AppPalette paletteFor(ThemeMode mode) =>
        mode == ThemeMode.dark ? AppPalette.dark : AppPalette.light;

    void expectFullPalette(WidgetTester tester, Finder scope, ThemeMode mode) {
      final palette = paletteFor(mode);
      final theme = Theme.of(tester.element(scope));
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    TextStyle styleOf(WidgetTester tester, String text) {
      final widget = tester.widget<Text>(find.text(text));
      return widget.style!;
    }

    // ---- Far view ----
    // FarFaceView ticks every second, so pump (not pumpAndSettle).
    Future<void> pumpFar(WidgetTester tester, ThemeMode mode) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        app(
          mode,
          FarFaceView(
            title: 'Weather',
            essentials: const ['21°C Sunny'],
            onWake: () {},
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('Far view is fully light in Light mode', (tester) async {
      await pumpFar(tester, ThemeMode.light);
      expectFullPalette(tester, find.byType(FarFaceView), ThemeMode.light);
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(FarFaceView),
          matching: find.byType(Container),
        ),
      );
      expect(container.color, AppPalette.light.ground);
      // The big clock is the 96pt text; title + essential are secondary.
      final styles = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.style)
          .toList();
      expect(
        styles.firstWhere((s) => s?.fontSize == 96)?.color,
        AppPalette.light.text,
      );
      expect(styleOf(tester, 'Weather').color, AppPalette.light.secondary);
      expect(styleOf(tester, '21°C Sunny').color, AppPalette.light.secondary);
      expect(find.text('Weather'), findsOneWidget);
      expect(find.text('21°C Sunny'), findsOneWidget);
    });

    testWidgets('Far view is fully dark in Dark mode', (tester) async {
      await pumpFar(tester, ThemeMode.dark);
      expectFullPalette(tester, find.byType(FarFaceView), ThemeMode.dark);
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(FarFaceView),
          matching: find.byType(Container),
        ),
      );
      expect(container.color, AppPalette.dark.ground);
      final styles = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.style)
          .toList();
      expect(
        styles.firstWhere((s) => s?.fontSize == 96)?.color,
        AppPalette.dark.text,
      );
      expect(styleOf(tester, 'Weather').color, AppPalette.dark.secondary);
      expect(styleOf(tester, '21°C Sunny').color, AppPalette.dark.secondary);
    });

    // ---- Dimmed Clock AOD: verify only, stays dark by design ----
    // Same ticking rule as the far view: pump, not pumpAndSettle.
    Future<void> pumpAod(WidgetTester tester, ThemeMode mode) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        app(
          mode,
          SizedBox.expand(
            child: DimmedClockAod(
              drift: Offset.zero,
              isNight: true,
              onWake: () {},
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('AOD stays dark in Light mode (designed exception)',
        (tester) async {
      await pumpAod(tester, ThemeMode.light);
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(DimmedClockAod),
          matching: find.byType(Container),
        ),
      );
      expect(container.color, Colors.black);
      final clock = tester.widget<Text>(find.byType(Text));
      expect(clock.style!.color, const Color(0xFFB07A45).withValues(alpha: 0.35));
    });

    testWidgets('AOD stays dark in Dark mode (designed exception)',
        (tester) async {
      await pumpAod(tester, ThemeMode.dark);
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(DimmedClockAod),
          matching: find.byType(Container),
        ),
      );
      expect(container.color, Colors.black);
      final clock = tester.widget<Text>(find.byType(Text));
      expect(clock.style!.color, const Color(0xFFB07A45).withValues(alpha: 0.35));
    });

    // ---- First-run wizard ----
    Future<void> pumpWizard(
      WidgetTester tester,
      ThemeMode mode,
      int initialStep,
    ) async {
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        app(
          mode,
          FirstRunWizard(
            settings: SettingsStore(),
            faceController: faces,
            homeModularController: modular,
            onUrlSaved: (_) {},
            onDone: () {},
            initialStep: initialStep,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Wizard step 1 (login) is fully light in Light mode',
        (tester) async {
      await pumpWizard(tester, ThemeMode.light, 0);
      expectFullPalette(tester, find.byType(FirstRunWizard), ThemeMode.light);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.light.ground,
      );
      expect(
        styleOf(tester, 'Connect to Home Assistant').color,
        AppPalette.light.text,
      );
      expect(find.text('Save and continue'), findsOneWidget);
    });

    testWidgets('Wizard step 1 (login) is fully dark in Dark mode',
        (tester) async {
      await pumpWizard(tester, ThemeMode.dark, 0);
      expectFullPalette(tester, find.byType(FirstRunWizard), ThemeMode.dark);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.dark.ground,
      );
      expect(
        styleOf(tester, 'Connect to Home Assistant').color,
        AppPalette.dark.text,
      );
      expect(find.text('Save and continue'), findsOneWidget);
    });

    testWidgets('Wizard step 2 (faces) is fully light in Light mode',
        (tester) async {
      await pumpWizard(tester, ThemeMode.light, 1);
      expectFullPalette(tester, find.byType(FirstRunWizard), ThemeMode.light);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.light.ground,
      );
      expect(
        styleOf(tester, 'Step 2 of 3 — Pick faces').color,
        AppPalette.light.text,
      );
      expect(find.text('Clock'), findsOneWidget);
      expect(find.text('Flow'), findsOneWidget);
      expect(find.byType(Switch), findsWidgets);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
    });

    testWidgets('Wizard step 2 (faces) is fully dark in Dark mode',
        (tester) async {
      await pumpWizard(tester, ThemeMode.dark, 1);
      expectFullPalette(tester, find.byType(FirstRunWizard), ThemeMode.dark);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.dark.ground,
      );
      expect(
        styleOf(tester, 'Step 2 of 3 — Pick faces').color,
        AppPalette.dark.text,
      );
      expect(find.text('Clock'), findsOneWidget);
      expect(find.text('Flow'), findsOneWidget);
    });

    testWidgets('Wizard step 3 (favourites) is fully light in Light mode',
        (tester) async {
      await pumpWizard(tester, ThemeMode.light, 2);
      expectFullPalette(tester, find.byType(FirstRunWizard), ThemeMode.light);
      expect(
        styleOf(tester, 'Step 3 of 3 — Pick favourites').color,
        AppPalette.light.text,
      );
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.byKey(const ValueKey('wizard-favourites-search')),
          findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('Wizard step 3 (favourites) is fully dark in Dark mode',
        (tester) async {
      await pumpWizard(tester, ThemeMode.dark, 2);
      expectFullPalette(tester, find.byType(FirstRunWizard), ThemeMode.dark);
      expect(
        styleOf(tester, 'Step 3 of 3 — Pick favourites').color,
        AppPalette.dark.text,
      );
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    // ---- Setup screen ----
    Future<void> pumpSetup(
      WidgetTester tester,
      ThemeMode mode, {
      String? initialUrl,
    }) async {
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        app(
          mode,
          SetupScreen(
            settings: SettingsStore(),
            onSaved: (_) {},
            initialUrl: initialUrl,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Setup screen is fully light in Light mode', (tester) async {
      await pumpSetup(tester, ThemeMode.light);
      expectFullPalette(tester, find.byType(SetupScreen), ThemeMode.light);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.light.ground,
      );
      expect(
        styleOf(tester, 'Connect to Home Assistant').color,
        AppPalette.light.text,
      );
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Save and continue'), findsOneWidget);
    });

    testWidgets('Setup screen is fully dark in Dark mode', (tester) async {
      await pumpSetup(tester, ThemeMode.dark);
      expectFullPalette(tester, find.byType(SetupScreen), ThemeMode.dark);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.dark.ground,
      );
      expect(
        styleOf(tester, 'Connect to Home Assistant').color,
        AppPalette.dark.text,
      );
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Save and continue'), findsOneWidget);
    });

    testWidgets('Setup screen shows the validation error', (tester) async {
      await pumpSetup(tester, ThemeMode.dark);
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a Home Assistant URL.'), findsOneWidget);
    });

    // ---- Setup certificate confirm dialog ----
    // A plain-HTTP server on an https:// URL fails the TLS
    // handshake, which the probe reports as certificateUntrusted
    // — the only path that shows the confirm dialog.
    // The certificate dialog is a stock AlertDialog with no
    // custom colours, so its theme is the app theme. The dialog
    // is pumped directly, with the exact title, content, and
    // actions the setup screen builds: driving it through the
    // real probe is not possible in a widget test here —
    // loopback HTTP(S) inside testWidgets is intercepted by
    // the VM's egress proxy (a plain GET to a local HttpServer
    // returns the proxy's 400), so the probe never sees a
    // handshake failure. The probe's cert classification is
    // covered by the ha_probe unit tests instead.
    Future<void> pumpSetupCertDialog(
      WidgetTester tester,
      ThemeMode mode,
    ) async {
      await pumpSetup(tester, mode);
      final context = tester.element(find.byType(SetupScreen));
      showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Certificate not trusted'),
          content: const Text(
            'The certificate for 127.0.0.1 is not trusted. Allow this host?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Allow'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Certificate not trusted'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Allow'), findsOneWidget);
    }

    testWidgets('Certificate dialog is fully light in Light mode',
        (tester) async {
      await pumpSetupCertDialog(tester, ThemeMode.light);
      expectFullPalette(
        tester,
        find.byType(AlertDialog),
        ThemeMode.light,
      );
    });

    testWidgets('Certificate dialog is fully dark in Dark mode',
        (tester) async {
      await pumpSetupCertDialog(tester, ThemeMode.dark);
      expectFullPalette(
        tester,
        find.byType(AlertDialog),
        ThemeMode.dark,
      );
      // Declining closes the dialog and leaves the setup
      // screen underneath.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Certificate not trusted'), findsNothing);
      expect(find.text('Save and continue'), findsOneWidget);
    });
  });
}
