import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/face_schedule.dart';
import 'fake_face_settings.dart';

FaceController _controller({FakeFaceSettings? settings}) {
  return FaceController(
    settings: settings ?? FakeFaceSettings(),
    idleFaces: const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'clock2', title: 'Analog Clock'),
      IdleFaceInfo(id: 'weather', title: 'Weather'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
      IdleFaceInfo(id: 'timer', title: 'Timer'),
    ],
  );
}

void main() {
  test('rotation faces exclude weather and hidden faces, in order',
      () async {
    final controller = _controller();
    await controller.load();
    expect(
      controller.rotationFaces.map((face) => face.id).toList(),
      ['clock1', 'clock2', 'flow'],
    );
    await controller.toggleHidden('clock2');
    expect(
      controller.rotationFaces.map((face) => face.id).toList(),
      ['clock1', 'flow'],
    );
  });

  test('step wraps around rotation faces, forward and back', () async {
    final controller = _controller();
    await controller.load();
    controller.goToFace('clock1');
    expect(controller.step(forward: true), 'clock2');
    expect(controller.step(forward: true), 'flow');
    expect(controller.step(forward: true), 'clock1');
    expect(controller.step(forward: false), 'flow');
  });

  test('step from the HA face starts at the first rotation face',
      () async {
    final controller = _controller();
    await controller.load();
    controller.goToHa();
    expect(controller.step(forward: true), 'clock1');
    expect(controller.step(forward: false), 'flow');
  });

  test('pin stops rotation and shows the face immediately', () async {
    final controller = _controller();
    await controller.load();
    await controller.setPinned('flow');
    expect(controller.pinnedId, 'flow');
    expect(controller.currentId, 'flow');
    expect(controller.step(forward: true), isNull);
    expect(controller.currentId, 'flow');
    await controller.setPinned(null);
    expect(controller.pinnedId, isNull);
    expect(controller.step(forward: true), 'clock1');
  });

  test('a dropped pinned face is cleared', () async {
    final controller = _controller(
      settings: FakeFaceSettings(
        pinned: 'gone',
        hidden: {'clock2'},
      ),
    );
    await controller.load();
    expect(controller.pinnedId, isNull);
    expect(controller.hidden, {'clock2'});
  });

  test('unknown face ids are ignored', () async {
    final controller = _controller();
    await controller.load();
    controller.goToFace('nope');
    expect(controller.currentId, isNull);
    await controller.setPinned('nope');
    expect(controller.pinnedId, isNull);
  });

  test('rotation order follows the stored schedule, not registry order',
      () async {
    final settings = FakeFaceSettings.withSchedule(
      const FaceSchedule(
        enabled: true,
        strategy: ScheduleStrategy.rotation,
        rules: [],
        idleMs: 120000,
        rotationMs: 300000,
        rotationFaces: ['flow', 'clock1', 'clock2'],
        pinnedFace: null,
      ),
    );
    final controller = _controller(settings: settings);
    await controller.load();
    expect(
      controller.rotationFaces.map((face) => face.id).toList(),
      ['flow', 'clock1', 'clock2'],
    );
    expect(settings.savedSchedule.rotationFaces,
        ['flow', 'clock1', 'clock2']);
    // Weather can be added back by the user; the default only
    // excludes it, it is not banned from rotation. It still only
    // rotates once a weather entity exists (gating).
    final weatherSettings = FakeFaceSettings.withSchedule(
      const FaceSchedule(
        enabled: true,
        strategy: ScheduleStrategy.rotation,
        rules: [],
        idleMs: 120000,
        rotationMs: 300000,
        rotationFaces: ['weather', 'clock1'],
        pinnedFace: null,
      ),
    );
    final weatherController = _controller(settings: weatherSettings);
    await weatherController.load();
    expect(
      weatherController.rotationFaces.map((face) => face.id).toList(),
      ['clock1'],
    );
    weatherController.setAvailable('weather', true);
    expect(
      weatherController.rotationFaces.map((face) => face.id).toList(),
      ['weather', 'clock1'],
    );
  });

  test('setPinned persists and shows the face; None resumes rotation',
      () async {
    final settings = FakeFaceSettings();
    final controller = _controller(settings: settings);
    await controller.load();
    await controller.setPinned('flow');
    expect(controller.pinnedId, 'flow');
    expect(controller.currentId, 'flow');
    expect(settings.savedSchedule.pinnedFace, 'flow');
    await controller.setPinned(null);
    expect(controller.pinnedId, isNull);
    expect(controller.step(forward: true), 'clock1');
  });

  test('timer starts unavailable and only shows when marked available', () async {
    final controller = _controller();
    await controller.load();
    expect(controller.isAvailable('timer'), isFalse);
    controller.setAvailable('timer', true);
    expect(controller.isAvailable('timer'), isTrue);
    controller.goToFace('timer');
    controller.setAvailable('timer', false);
    expect(controller.currentId, isNot('timer'));
    expect(controller.isAvailable('timer'), isFalse);
  });
}
