import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/apps_drawer_screen.dart';
import 'package:ha_view/screens/settings_screen.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/home_camera_controller.dart';
import 'package:ha_view/services/home_camera_data.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/theme_controller.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('drawer backgrounds', () {
    Future<void> pumpDrawer(
      WidgetTester tester,
      ThemeMode mode, {
      String? backgroundModeId,
      String? builtInImageId,
      HomeCameraController? cameraController,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: AppsDrawerScreen(
            onOpenHa: () {},
            onOpenSettings: () {},
            onBackToHome: () {},
            backgroundModeId: backgroundModeId,
            builtInImageId: builtInImageId,
            cameraController: cameraController,
          ),
        ),
      );
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Color labelColorSeen(WidgetTester tester, String label) {
      final text = tester.widget<Text>(find.text(label));
      return text.style!.color!;
    }

    bool hasPastelGradient(WidgetTester tester) {
      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration &&
            decoration.gradient is LinearGradient) {
          final colors = (decoration.gradient as LinearGradient).colors;
          if (colors.contains(const Color(0xFFD9F2E3))) return true;
        }
      }
      return false;
    }

    bool hasScrim(WidgetTester tester) {
      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration &&
            decoration.gradient is LinearGradient) {
          final colors = (decoration.gradient as LinearGradient).colors;
          if (colors.contains(const Color.fromRGBO(0, 0, 0, 0.45))) {
            return true;
          }
        }
      }
      return false;
    }

    String? assetImageSeen(WidgetTester tester) {
      final images = tester.widgetList<Image>(find.byType(Image));
      for (final image in images) {
        final provider = image.image;
        if (provider is AssetImage) return provider.assetName;
      }
      return null;
    }

    bool hasMemoryImage(WidgetTester tester) {
      final images = tester.widgetList<Image>(find.byType(Image));
      return images.any((image) => image.image is MemoryImage);
    }

    HomeCameraController camerasWithFeed() {
      final controller = HomeCameraController();
      controller.setCameras([
        const CameraEntity(
          entityId: 'camera.album_slideshow',
          name: 'Album Slideshow',
          state: 'idle',
          stateLabel: 'Idle',
          entityPicture: null,
        ),
      ]);
      return controller;
    }

    test('mode defaults to Color: pastel, palette text', () async {
      // Pure-model check: unknown ids fall back to Color.
      expect(DrawerBackgroundMode.fromId(null).id, 'color');
      expect(DrawerBackgroundMode.fromId('nope').id, 'color');
      expect(DrawerBuiltInImage.fromId(null).id, 'gradient7');
      expect(DrawerBuiltInImage.fromId('nope').id, 'gradient7');
      // The real HomeView wallpapers ship in light and dark
      // variants; the drawer shows the variant for the theme.
      final image = DrawerBuiltInImage.fromId('gradient7');
      expect(image.assetFor(Brightness.light),
          'assets/drawer_backgrounds/gradient7-light.jpg');
      expect(image.assetFor(Brightness.dark),
          'assets/drawer_backgrounds/gradient7-dark.jpg');
      expect(DrawerBuiltInImage.options.length, 20);
    });

    testWidgets('Color mode shows the mint pastel in Light mode',
        (tester) async {
      await pumpDrawer(tester, ThemeMode.light);
      expect(hasPastelGradient(tester), isTrue);
      expect(hasScrim(tester), isFalse);
      expect(assetImageSeen(tester), isNull);
      expect(hasMemoryImage(tester), isFalse);
      expect(labelColorSeen(tester, 'Home Assistant'),
          AppPalette.light.text);
    });

    testWidgets('Built-in mode shows the picked image with white text',
        (tester) async {
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'builtin',
        builtInImageId: 'gradient6',
      );
      await tester.pumpAndSettle();
      expect(assetImageSeen(tester),
          'assets/drawer_backgrounds/gradient6-light.jpg');
      expect(hasScrim(tester), isTrue);
      expect(hasPastelGradient(tester), isFalse);
      expect(labelColorSeen(tester, 'Home Assistant'), Colors.white);
    });

    testWidgets('Built-in mode shows the dark variant in Dark mode',
        (tester) async {
      await pumpDrawer(
        tester,
        ThemeMode.dark,
        backgroundModeId: 'builtin',
        builtInImageId: 'gradient5',
      );
      await tester.pumpAndSettle();
      expect(assetImageSeen(tester),
          'assets/drawer_backgrounds/gradient5-dark.jpg');
      expect(hasScrim(tester), isTrue);
      expect(labelColorSeen(tester, 'Home Assistant'), Colors.white);
    });

    testWidgets('Built-in square wallpaper fills a wide drawer',
        (tester) async {
      // The real HomeView wallpapers are square (1088x1088) on a
      // wide drawer: the background image must fill the whole
      // 1280x800 screen, not sit as a square band with black bars.
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'builtin',
        builtInImageId: 'gradient7',
      );
      await tester.pumpAndSettle();
      expect(assetImageSeen(tester),
          'assets/drawer_backgrounds/gradient7-light.jpg');
      expect(tester.getSize(find.byType(Image)), const Size(1280, 800));
    });

    testWidgets('Built-in tiles stay solid opaque over the photo',
        (tester) async {
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'builtin',
        builtInImageId: 'gradient7',
      );
      await tester.pumpAndSettle();
      // The app icon tiles are 96px squircles with a solid
      // saturated colour: the photo never bleeds through them.
      final tiles = tester.widgetList<Container>(find.byType(Container));
      var foundTile = false;
      for (final tile in tiles) {
        final decoration = tile.decoration;
        if (decoration is BoxDecoration &&
            decoration.borderRadius == BorderRadius.circular(26)) {
          foundTile = true;
          expect(decoration.color, isNotNull);
          expect((decoration.color!.a * 255.0).round(), 0xFF);
        }
      }
      expect(foundTile, isTrue);
    });

    testWidgets('Album mode with a thumbnail shows the photo',
        (tester) async {
      final controller = camerasWithFeed();
      final bytes = (await rootBundle.load(
        'assets/drawer_backgrounds/gradient7-light.jpg',
      ))
          .buffer
          .asUint8List();
      controller.setThumbnails({'camera.album_slideshow': bytes});
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'album',
        cameraController: controller,
      );
      await tester.pumpAndSettle();
      expect(hasMemoryImage(tester), isTrue);
      expect(hasScrim(tester), isTrue);
      expect(hasPastelGradient(tester), isFalse);
      expect(labelColorSeen(tester, 'Home Assistant'), Colors.white);
      // The drawer starts snapshot fetches while open, like
      // the Photos face, and stops them when it closes.
      expect(controller.snapshotsEnabled, isTrue);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      expect(controller.snapshotsEnabled, isFalse);
    });

    testWidgets('Album mode without a thumbnail falls back to pastel',
        (tester) async {
      final controller = camerasWithFeed();
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'album',
        cameraController: controller,
      );
      expect(hasMemoryImage(tester), isFalse);
      expect(hasPastelGradient(tester), isTrue);
      expect(hasScrim(tester), isFalse);
      expect(labelColorSeen(tester, 'Home Assistant'),
          AppPalette.light.text);
    });

    testWidgets('Album mode with no feed falls back to pastel',
        (tester) async {
      final controller = HomeCameraController();
      controller.setCameras([]);
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'album',
        cameraController: controller,
      );
      expect(hasPastelGradient(tester), isTrue);
      expect(hasScrim(tester), isFalse);
    });

    testWidgets('Album mode with no controller falls back to pastel',
        (tester) async {
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'album',
      );
      expect(hasPastelGradient(tester), isTrue);
      expect(hasScrim(tester), isFalse);
    });

    testWidgets('Album photo survives a drawer rebuild (no re-fetch)',
        (tester) async {
      final controller = camerasWithFeed();
      final bytes = (await rootBundle.load(
        'assets/drawer_backgrounds/gradient5-light.jpg',
      ))
          .buffer
          .asUint8List();
      controller.setThumbnails({'camera.album_slideshow': bytes});
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'album',
        cameraController: controller,
      );
      await tester.pumpAndSettle();
      expect(hasMemoryImage(tester), isTrue);
      // Rebuild the drawer with the same controller: the kept
      // thumbnail shows again, no flash back to pastel.
      await pumpDrawer(
        tester,
        ThemeMode.light,
        backgroundModeId: 'album',
        cameraController: controller,
      );
      await tester.pumpAndSettle();
      expect(hasMemoryImage(tester), isTrue);
      expect(controller.thumbnailFor('camera.album_slideshow'), bytes);
    });
  });

  group('drawer background settings', () {
    late SettingsStore settings;
    late HomeCameraController cameras;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      settings = SettingsStore();
      cameras = HomeCameraController();
      cameras.setCameras([
        const CameraEntity(
          entityId: 'camera.album_slideshow',
          name: 'Album Slideshow',
          state: 'idle',
          stateLabel: 'Idle',
          entityPicture: null,
        ),
        const CameraEntity(
          entityId: 'camera.immich_feed',
          name: 'Immich',
          state: 'idle',
          stateLabel: 'Idle',
          entityPicture: null,
        ),
      ]);
    });

    test('mode and built-in image persist, unknown falls back', () async {
      expect(await settings.getAppsDrawerBackgroundMode(), 'color');
      expect(await settings.getAppsDrawerBuiltInImage(), 'gradient7');
      await settings.setAppsDrawerBackgroundMode('album');
      await settings.setAppsDrawerBuiltInImage('gradient5');
      expect(await settings.getAppsDrawerBackgroundMode(), 'album');
      expect(await settings.getAppsDrawerBuiltInImage(), 'gradient5');
      await settings.setAppsDrawerBackgroundMode('nope');
      await settings.setAppsDrawerBuiltInImage('nope');
      expect(await settings.getAppsDrawerBackgroundMode(), 'color');
      expect(await settings.getAppsDrawerBuiltInImage(), 'gradient7');
    });

    Future<void> pumpSettings(WidgetTester tester) async {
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
            cameraController: cameras,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> pickMode(WidgetTester tester, String label) async {
      await tester.tap(find.byKey(const ValueKey('drawer-background-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    testWidgets('Built-in picker shows twenty thumbnails and saves a pick',
        (tester) async {
      await pumpSettings(tester);
      expect(find.byKey(const ValueKey('drawer-background-mode')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-builtin-gradient7')),
          findsNothing);
      await pickMode(tester, 'Built-in images');
      expect(find.byKey(const ValueKey('drawer-builtin-gradient7')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-builtin-gradient6')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-builtin-environment3')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-builtin-material1')),
          findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('drawer-builtin-gradient6')));
      await tester.pumpAndSettle();
      expect(await settings.getAppsDrawerBuiltInImage(), 'gradient6');
      expect(await settings.getAppsDrawerBackgroundMode(), 'builtin');
    });

    testWidgets('Album note names the first photo feed', (tester) async {
      await pumpSettings(tester);
      await pickMode(tester, 'Album');
      expect(find.text('First photo feed: Album Slideshow.'),
          findsOneWidget);
    });

    testWidgets('Album note says so when no feed exists', (tester) async {
      cameras.setCameras([]);
      await pumpSettings(tester);
      await pickMode(tester, 'Album');
      expect(
        find.text(
          'No photo feed found in Home Assistant — the pastel shows instead.',
        ),
        findsOneWidget,
      );
    });
  });
}
