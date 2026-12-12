import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/home_camera_data.dart';

Map<String, dynamic> raw(String id, String state, {String? name}) => {
      'entity_id': id,
      'state': state,
      'attributes': {
        'friendly_name': name,
        'entity_picture': '/api/camera_proxy/$id?token=abc',
      },
    };

void main() {
  test('normalizeCamera keeps name, state label, and picture', () {
    final camera = normalizeCamera(
      raw('camera.front_door', 'streaming', name: 'Front Door'),
    );
    expect(camera?.entityId, 'camera.front_door');
    expect(camera?.name, 'Front Door');
    expect(camera?.stateLabel, 'Streaming');
    expect(
      camera?.entityPicture,
      '/api/camera_proxy/camera.front_door?token=abc',
    );
  });

  test('normalizeCamera falls back to entity id and rejects non-cameras',
      () {
    expect(normalizeCamera(raw('camera.porch', 'idle'))?.name,
        'camera.porch');
    expect(normalizeCamera(raw('light.kitchen', 'on')), isNull);
    expect(normalizeCamera(raw('camera.Bad Name', 'idle')), isNull);
    expect(normalizeCamera({'entity_id': 'camera.porch'}), isNull);
  });

  test('parseCameraStates sorts by id, caps at 9, drops bad input', () {
    final entries = List.generate(
      11,
      (i) => raw('camera.cam${(10 - i).toString().padLeft(2, '0')}', 'idle'),
    );
    final json =
        '[${entries.map((e) => '{"entity_id":"${e['entity_id']}","state":"idle","attributes":{}}').join(',')}]';
    final cameras = parseCameraStates(json);
    expect(cameras.length, 9);
    expect(cameras.first.entityId, 'camera.cam00');
    expect(cameras.last.entityId, 'camera.cam08');
    expect(parseCameraStates(null), isEmpty);
    expect(parseCameraStates('not json'), isEmpty);
    expect(parseCameraStates('{"entity_id":"camera.x"}'), isEmpty);
  });

  test('parseSnapshotDataUrl accepts only canvas JPEG data URLs', () {
    const bytes = [1, 2, 3, 4];
    final url = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    expect(parseSnapshotDataUrl(url), bytes);
    expect(parseSnapshotDataUrl('data:image/png;base64,${base64Encode(bytes)}'),
        isNull);
    expect(parseSnapshotDataUrl('data:image/jpeg;base64,'), isNull);
    expect(parseSnapshotDataUrl('data:image/jpeg;base64,!!!'), isNull);
    expect(parseSnapshotDataUrl(null), isNull);
    expect(parseSnapshotDataUrl('not a data url'), isNull);
    // Oversize payloads are rejected, never held in memory as tiles.
    final big = 'data:image/jpeg;base64,${'QUJD' * 400000}';
    expect(parseSnapshotDataUrl(big), isNull);
  });

  test('parseSnapshotMap skips bad entries, never throws', () {
    final good = base64Encode([9, 8, 7]);
    final map = parseSnapshotMap(
      '{"camera.a":"data:image/jpeg;base64,$good",'
      '"camera.b":"bogus","camera.c":42}',
    );
    expect(map.keys, ['camera.a']);
    expect(map['camera.a'], [9, 8, 7]);
    expect(parseSnapshotMap('not json'), isEmpty);
    expect(parseSnapshotMap(null), isEmpty);
    expect(parseSnapshotMap('[]'), isEmpty);
  });

  test('gridColumnsFor follows the old home-camera grid', () {
    expect(gridColumnsFor(0), 1);
    expect(gridColumnsFor(1), 1);
    expect(gridColumnsFor(2), 2);
    expect(gridColumnsFor(4), 2);
    expect(gridColumnsFor(5), 3);
    expect(gridColumnsFor(9), 3);
  });

  test('CameraSelection toggles and collapses when the feed vanishes',
      () {
    final cameras = [
      normalizeCamera(raw('camera.a', 'idle'))!,
      normalizeCamera(raw('camera.b', 'idle'))!,
    ];
    var selection = const CameraSelection();
    selection = selection.toggle('camera.a', cameras);
    expect(selection.expandedId, 'camera.a');
    selection = selection.toggle('camera.a', cameras);
    expect(selection.expandedId, isNull);
    selection = selection.toggle('camera.b', cameras);
    selection = selection.prune([cameras.first]);
    expect(selection.expandedId, isNull);
    selection = selection.toggle('camera.a', cameras);
    selection = selection.prune(cameras);
    expect(selection.expandedId, 'camera.a');
    selection = selection.toggle('camera.missing', cameras);
    expect(selection.expandedId, isNull);
  });
}
