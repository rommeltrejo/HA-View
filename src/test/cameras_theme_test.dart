import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/home_camera_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/home_camera_controller.dart';
import 'package:ha_view/services/home_camera_data.dart';

void main() {
  group('Cameras theme', () {
    const frontDoor = CameraEntity(
      entityId: 'camera.front_door',
      name: 'Front Door',
      state: 'idle',
      stateLabel: 'Idle',
      entityPicture: null,
    );
    const backyard = CameraEntity(
      entityId: 'camera.backyard',
      name: 'Backyard',
      state: 'streaming',
      stateLabel: 'Streaming',
      entityPicture: null,
    );

    HomeCameraController controllerWith(List<CameraEntity> cameras) {
      final controller = HomeCameraController();
      controller.setCameras(cameras);
      return controller;
    }

    Future<void> pumpCameras(
      WidgetTester tester,
      ThemeMode mode,
      HomeCameraController controller, {
      void Function()? onOpenCameraDashboard,
      void Function(CameraEntity)? onTileTap,
    }) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: HomeCameraView(
            controller: controller,
            onOpenCameraDashboard: onOpenCameraDashboard,
            onTileTap: onTileTap,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    ThemeData themeSeen(WidgetTester tester) {
      final ctx = tester.element(find.byType(HomeCameraView));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    Color scaffoldGround(WidgetTester tester) {
      return tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor!;
    }

    /// The tile container behind a named tile (no thumbnail yet).
    BoxDecoration tileDecoration(WidgetTester tester, String name) {
      final container = tester.widget<Container>(
        find.ancestor(
          of: find.text(name),
          matching: find.byType(Container),
        ).first,
      );
      return container.decoration! as BoxDecoration;
    }

    testWidgets('Empty state is fully light in Light mode', (tester) async {
      await pumpCameras(
        tester,
        ThemeMode.light,
        controllerWith(const []),
      );
      expectFullPalette(themeSeen(tester), AppPalette.light);
      expect(scaffoldGround(tester), AppPalette.light.ground);
      expect(find.text('No cameras found'), findsOneWidget);
      final text = tester.widget<Text>(find.text('No cameras found'));
      expect(text.style!.color, AppPalette.light.secondary);
    });

    testWidgets('Empty state is fully dark in Dark mode', (tester) async {
      await pumpCameras(
        tester,
        ThemeMode.dark,
        controllerWith(const []),
      );
      expectFullPalette(themeSeen(tester), AppPalette.dark);
      expect(scaffoldGround(tester), AppPalette.dark.ground);
      expect(find.text('No cameras found'), findsOneWidget);
      final text = tester.widget<Text>(find.text('No cameras found'));
      expect(text.style!.color, AppPalette.dark.secondary);
    });

    testWidgets('Grid tiles are fully light in Light mode', (tester) async {
      await pumpCameras(
        tester,
        ThemeMode.light,
        controllerWith(const [frontDoor, backyard]),
      );
      expectFullPalette(themeSeen(tester), AppPalette.light);
      expect(scaffoldGround(tester), AppPalette.light.ground);
      expect(find.text('Front Door'), findsOneWidget);
      expect(find.text('Backyard'), findsOneWidget);
      expect(find.text('Idle'), findsOneWidget);
      expect(find.text('Streaming'), findsOneWidget);
      expect(find.byIcon(Icons.videocam_outlined), findsNWidgets(2));
      final decoration = tileDecoration(tester, 'Front Door');
      expect(decoration.color, AppPalette.light.surface);
      expect((decoration.border! as Border).top.color,
          AppPalette.light.divider);
      // Named-tile icon and name sit on the tile surface, so they
      // follow the palette (white would vanish on light surface).
      final icon = tester.widget<Icon>(find.byIcon(Icons.videocam_outlined).first);
      expect(icon.color, AppPalette.light.secondary);
      final name = tester.widget<Text>(find.text('Front Door'));
      expect(name.style!.color, AppPalette.light.text);
      final state = tester.widget<Text>(find.text('Idle'));
      expect(state.style!.color, AppPalette.light.secondary);
    });

    testWidgets('Grid tiles are fully dark in Dark mode', (tester) async {
      await pumpCameras(
        tester,
        ThemeMode.dark,
        controllerWith(const [frontDoor, backyard]),
      );
      expectFullPalette(themeSeen(tester), AppPalette.dark);
      expect(scaffoldGround(tester), AppPalette.dark.ground);
      expect(find.text('Front Door'), findsOneWidget);
      expect(find.text('Backyard'), findsOneWidget);
      expect(find.byIcon(Icons.videocam_outlined), findsNWidgets(2));
      final decoration = tileDecoration(tester, 'Front Door');
      expect(decoration.color, AppPalette.dark.surface);
      expect((decoration.border! as Border).top.color,
          AppPalette.dark.divider);
      final icon = tester.widget<Icon>(find.byIcon(Icons.videocam_outlined).first);
      expect(icon.color, AppPalette.dark.secondary);
      final name = tester.widget<Text>(find.text('Front Door'));
      expect(name.style!.color, AppPalette.dark.text);
      final state = tester.widget<Text>(find.text('Idle'));
      expect(state.style!.color, AppPalette.dark.secondary);
    });

    testWidgets('Enlarged view is fully light in Light mode',
        (tester) async {
      final controller = controllerWith(const [frontDoor, backyard]);
      controller.toggleExpanded('camera.front_door');
      await pumpCameras(
        tester,
        ThemeMode.light,
        controller,
        onOpenCameraDashboard: () {},
      );
      expectFullPalette(themeSeen(tester), AppPalette.light);
      expect(scaffoldGround(tester), AppPalette.light.ground);
      expect(find.text('Front Door'), findsOneWidget);
      expect(find.text('Open camera dashboard'), findsOneWidget);
      expect(find.byIcon(Icons.videocam_outlined), findsOneWidget);
    });

    testWidgets('Enlarged view is fully dark in Dark mode', (tester) async {
      final controller = controllerWith(const [frontDoor, backyard]);
      controller.toggleExpanded('camera.backyard');
      await pumpCameras(tester, ThemeMode.dark, controller);
      expectFullPalette(themeSeen(tester), AppPalette.dark);
      expect(scaffoldGround(tester), AppPalette.dark.ground);
      expect(find.text('Backyard'), findsOneWidget);
      expect(find.text('Open camera dashboard'), findsNothing);
      expect(find.byIcon(Icons.videocam_outlined), findsOneWidget);
    });

    testWidgets('Face mode stays on the grid and reports the tap',
        (tester) async {
      CameraEntity? tapped;
      await pumpCameras(
        tester,
        ThemeMode.light,
        controllerWith(const [frontDoor, backyard]),
        onTileTap: (camera) => tapped = camera,
      );
      expectFullPalette(themeSeen(tester), AppPalette.light);
      await tester.tap(find.text('Backyard'));
      await tester.pumpAndSettle();
      expect(tapped?.entityId, 'camera.backyard');
      // Still the grid, not the enlarged view.
      expect(find.text('Front Door'), findsOneWidget);
      expect(find.text('Backyard'), findsOneWidget);
    });
  });
}
