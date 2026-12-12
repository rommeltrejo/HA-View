import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/home_camera_face.dart';
import 'package:ha_view/services/home_camera_controller.dart';
import 'package:ha_view/services/home_camera_data.dart';
import 'package:flutter/material.dart';

CameraEntity _camera(String id) => CameraEntity(
      entityId: id,
      name: id,
      state: 'idle',
      stateLabel: 'Idle',
      entityPicture: '/api/camera_proxy/$id',
    );

void main() {
  test('thumbnails merge and prune with the camera list', () {
    final controller = HomeCameraController();
    controller.setCameras([_camera('camera.a'), _camera('camera.b')]);
    controller.setThumbnails({
      'camera.a': Uint8List.fromList([1, 2]),
      'camera.b': Uint8List.fromList([3, 4]),
    });
    expect(controller.thumbnailFor('camera.a'), [1, 2]);
    // A later update without camera.b keeps its last thumbnail.
    controller.setThumbnails({'camera.a': Uint8List.fromList([5, 6])});
    expect(controller.thumbnailFor('camera.a'), [5, 6]);
    expect(controller.thumbnailFor('camera.b'), [3, 4]);
    // A vanished camera prunes its thumbnail.
    controller.setCameras([_camera('camera.a')]);
    expect(controller.thumbnailFor('camera.b'), isNull);
    expect(controller.thumbnailFor('camera.a'), [5, 6]);
  });

  test('snapshotsEnabled only notifies on change', () {
    final controller = HomeCameraController();
    var notifications = 0;
    controller.addListener(() => notifications++);
    controller.snapshotsEnabled = true;
    controller.snapshotsEnabled = true;
    expect(notifications, 1);
    controller.snapshotsEnabled = false;
    expect(notifications, 2);
  });

  testWidgets('face shows the thumbnail when present, named tile when not',
      (tester) async {
    // A 1x1 transparent PNG, valid image bytes for Image.memory.
    const pngBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
    final controller = HomeCameraController();
    controller.setCameras([_camera('camera.a'), _camera('camera.b')]);
    controller.setThumbnails({
      'camera.a': Uint8List.fromList(base64Decode(pngBase64)),
    });
    await tester.pumpWidget(
      MaterialApp(home: HomeCameraView(controller: controller)),
    );
    await tester.pump();
    // One thumbnail image, one named tile (camera.b has no thumbnail).
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.videocam_outlined), findsOneWidget);
    expect(find.text('camera.a'), findsOneWidget);
    expect(find.text('camera.b'), findsOneWidget);
    // Mounting the face enables snapshots; unmounting disables them.
    expect(controller.snapshotsEnabled, isTrue);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    expect(controller.snapshotsEnabled, isFalse);
  });
}
