import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/photos_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/home_camera_controller.dart';
import 'package:ha_view/services/home_camera_data.dart';

// A 1x1 transparent PNG, valid image bytes for Image.memory.
const _pngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

CameraEntity _camera(String entityId, String name) => CameraEntity(
  entityId: entityId,
  name: name,
  state: 'streaming',
  stateLabel: 'Streaming',
  entityPicture: null,
);

HomeCameraController _controllerWithPhotoCameras() {
  final controller = HomeCameraController();
  controller.setCameras([
    _camera('camera.front_door', 'Front Door'),
    _camera('camera.album_slideshow', 'Album Slideshow'),
    _camera('camera.immich_feed', 'Immich Feed'),
  ]);
  return controller;
}

void main() {
  group('Photos theme', () {
    Future<void> pumpFace(
      WidgetTester tester,
      ThemeMode mode,
      HomeCameraController controller,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(body: PhotosView(controller: controller)),
        ),
      );
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> pumpApp(
      WidgetTester tester,
      ThemeMode mode,
      HomeCameraController controller,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(body: PhotosAppView(controller: controller)),
        ),
      );
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    ThemeData themeSeen(WidgetTester tester, Type type) {
      final ctx = tester.element(find.byType(type));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    Color? textColorOf(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style?.color;

    testWidgets('Photos face is fully light in Light mode', (tester) async {
      await pumpFace(tester, ThemeMode.light, HomeCameraController());
      expectFullPalette(themeSeen(tester, PhotosView), AppPalette.light);
      // No-feed empty state renders on the light ground.
      expect(find.text('No photo feed found'), findsOneWidget);
      expect(
        textColorOf(tester, 'No photo feed found'),
        AppPalette.light.secondary,
      );
    });

    testWidgets('Photos face is fully dark in Dark mode', (tester) async {
      await pumpFace(tester, ThemeMode.dark, HomeCameraController());
      expectFullPalette(themeSeen(tester, PhotosView), AppPalette.dark);
      expect(find.text('No photo feed found'), findsOneWidget);
      expect(
        textColorOf(tester, 'No photo feed found'),
        AppPalette.dark.secondary,
      );
    });

    testWidgets('Photos face placeholder follows the palette', (
      tester,
    ) async {
      // Photo camera present, no thumbnail yet: named placeholder.
      await pumpFace(
        tester,
        ThemeMode.light,
        _controllerWithPhotoCameras(),
      );
      expect(find.text('◉'), findsOneWidget);
      expect(find.text('Album Slideshow'), findsOneWidget);
      expect(textColorOf(tester, 'Album Slideshow'), AppPalette.light.text);

      await pumpFace(tester, ThemeMode.dark, _controllerWithPhotoCameras());
      expect(find.text('◉'), findsOneWidget);
      expect(find.text('Album Slideshow'), findsOneWidget);
      expect(textColorOf(tester, 'Album Slideshow'), AppPalette.dark.text);
    });

    testWidgets('Photos face feed renders in both modes', (tester) async {
      final lightController = _controllerWithPhotoCameras();
      lightController.setThumbnails({
        'camera.album_slideshow': Uint8List.fromList(
          base64Decode(_pngBase64),
        ),
      });
      await pumpFace(tester, ThemeMode.light, lightController);
      await tester.pump();
      expectFullPalette(themeSeen(tester, PhotosView), AppPalette.light);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Album Slideshow'), findsOneWidget);
      expect(find.text('Latest image'), findsOneWidget);

      final darkController = _controllerWithPhotoCameras();
      darkController.setThumbnails({
        'camera.album_slideshow': Uint8List.fromList(
          base64Decode(_pngBase64),
        ),
      });
      await pumpFace(tester, ThemeMode.dark, darkController);
      await tester.pump();
      expectFullPalette(themeSeen(tester, PhotosView), AppPalette.dark);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Latest image'), findsOneWidget);
    });

    testWidgets('Photos app is fully light in Light mode', (tester) async {
      await pumpApp(tester, ThemeMode.light, HomeCameraController());
      expectFullPalette(themeSeen(tester, PhotosAppView), AppPalette.light);
      expect(find.text('No photo feed found'), findsOneWidget);
      expect(
        textColorOf(tester, 'No photo feed found'),
        AppPalette.light.secondary,
      );
    });

    testWidgets('Photos app is fully dark in Dark mode', (tester) async {
      await pumpApp(tester, ThemeMode.dark, HomeCameraController());
      expectFullPalette(themeSeen(tester, PhotosAppView), AppPalette.dark);
      expect(find.text('No photo feed found'), findsOneWidget);
      expect(
        textColorOf(tester, 'No photo feed found'),
        AppPalette.dark.secondary,
      );
    });

    testWidgets('Photos app chooser renders in both modes', (tester) async {
      await pumpApp(
        tester,
        ThemeMode.light,
        _controllerWithPhotoCameras(),
      );
      expectFullPalette(themeSeen(tester, PhotosAppView), AppPalette.light);
      // The chooser offers only photo cameras — no security cam.
      expect(find.byType(ChoiceChip), findsNWidgets(2));
      expect(find.text('Album Slideshow'), findsWidgets);
      expect(find.text('Immich Feed'), findsOneWidget);
      expect(find.text('Front Door'), findsNothing);
      await tester.tap(find.text('Immich Feed'));
      await tester.pump();
      expect(find.text('Immich Feed'), findsWidgets);

      await pumpApp(tester, ThemeMode.dark, _controllerWithPhotoCameras());
      expectFullPalette(themeSeen(tester, PhotosAppView), AppPalette.dark);
      expect(find.byType(ChoiceChip), findsNWidgets(2));
      expect(find.text('Album Slideshow'), findsWidgets);
      expect(find.text('Front Door'), findsNothing);
    });

    testWidgets('Photos app feed renders in both modes', (tester) async {
      final lightController = _controllerWithPhotoCameras();
      lightController.setThumbnails({
        'camera.album_slideshow': Uint8List.fromList(
          base64Decode(_pngBase64),
        ),
      });
      await pumpApp(tester, ThemeMode.light, lightController);
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Latest image'), findsOneWidget);

      final darkController = _controllerWithPhotoCameras();
      darkController.setThumbnails({
        'camera.album_slideshow': Uint8List.fromList(
          base64Decode(_pngBase64),
        ),
      });
      await pumpApp(tester, ThemeMode.dark, darkController);
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Latest image'), findsOneWidget);
    });
  });
}
