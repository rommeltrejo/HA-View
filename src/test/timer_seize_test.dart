import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';
import 'package:ha_view/services/timer_seize.dart';
import 'fake_face_settings.dart';

TimerEntity _activeTimer() {
  return TimerEntity(
    entityId: 'timer.eggs',
    name: 'Eggs',
    state: 'active',
    durationSeconds: 600,
    remainingSeconds: null,
    finishesAtMs: DateTime.now().millisecondsSinceEpoch + 600000,
  );
}

void main() {
  test('a timer start seizes after 3 seconds, and ending returns',
      () async {
    final faces = FaceController(
      settings: FakeFaceSettings(),
      idleFaces: const [
        IdleFaceInfo(id: 'clock1', title: 'Clock'),
        IdleFaceInfo(id: 'timer', title: 'Timer'),
      ],
    );
    await faces.load();
    faces.goToHa();
    final timers = TimerController();
    final seize = TimerSeize(faces: faces, timers: timers);
    timers.setTimers([_activeTimer()]);
    // Before the 3-second delay, still on the dashboard.
    expect(faces.currentId, 'ha');
    await Future<void>.delayed(const Duration(seconds: 4));
    expect(faces.currentId, 'timer');
    expect(seize.seized, isTrue);
    timers.setTimers([]);
    expect(faces.currentId, 'ha');
    expect(seize.seized, isFalse);
    seize.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));
}
