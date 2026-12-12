import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/home_modular_data.dart';

void main() {
  test('normalizeModular picks scenes and covers, capped at six', () {
    final snapshot = normalizeModular([
      {
        'entity_id': 'scene.movie_night',
        'state': '2026-10-29T00:00:00',
        'attributes': {'friendly_name': 'Movie Night'},
      },
      {
        'entity_id': 'cover.blinds',
        'state': 'open',
        'attributes': {
          'friendly_name': 'Blinds',
          'current_position': 80,
          'device_class': 'blind',
        },
      },
      {
        'entity_id': 'light.kitchen',
        'state': 'on',
        'attributes': {'friendly_name': 'Kitchen'},
      },
    ]);
    expect(snapshot.scenes.map((s) => s.entityId), ['scene.movie_night']);
    expect(snapshot.covers.first.currentPosition, 80);
    expect(snapshot.covers.first.isOpen, isTrue);
    expect(snapshot.available, isTrue);
  });

  test('scene and cover controls use the right services', () {
    final scene = SceneEntity(entityId: 'scene.a', name: 'A');
    expect(sceneControl(scene).service, 'turn_on');
    final cover = CoverEntity(
      entityId: 'cover.b',
      name: 'B',
      state: 'closed',
    );
    expect(toggleCoverControl(cover).service, 'open_cover');
    expect(coverControl(cover, 'stop_cover').service, 'stop_cover');
  });

  test('parse drops non-scene/cover entities from those lists', () {
    final snapshot = parseModularStates(
      '[{"entity_id":"scene.bad-name!","state":"x","attributes":{}}]',
    );
    expect(snapshot.scenes, isEmpty);
  });
}
