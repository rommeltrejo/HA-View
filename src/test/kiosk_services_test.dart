import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ambient_controller.dart';
import 'package:ha_view/services/brightness_controller.dart';
import 'package:ha_view/services/kiosk_platform.dart';

class FakeKioskPlatform implements KioskPlatform {
  double? brightness = 0.8;
  bool setWorks = true;
  final List<double> sets = [];
  int restores = 0;

  @override
  Future<double?> getBrightness() async => brightness;

  @override
  Future<bool> setBrightness(double level) async {
    if (!setWorks) return false;
    sets.add(level);
    brightness = level;
    return true;
  }

  @override
  Future<bool> restoreBrightness() async {
    restores++;
    return true;
  }

  @override
  Future<bool> get proximityAvailable async => true;

  @override
  Stream<bool> get proximityNear => const Stream.empty();

  int heartbeats = 0;

  @override
  Future<bool> heartbeat() async {
    heartbeats++;
    return true;
  }

  @override
  Future<bool> get batteryExempt async => true;

  @override
  Future<void> requestBatteryExemption() async {}
}

void main() {
  group('AmbientController proximity', () {
    test('proximity near holds near past the AOD boundary', () {
      final ambient = AmbientController(
        initialActivity: DateTime(2026, 10, 29, 20, 0),
      );
      ambient.setProximityNear(true, DateTime(2026, 10, 29, 20, 0));
      expect(
        ambient.modeAt(DateTime(2026, 10, 29, 21, 0)),
        AmbientMode.near,
      );
      ambient.dispose();
    });

    test('flip to far restarts the idle clock from the flip', () {
      final ambient = AmbientController(
        initialActivity: DateTime(2026, 10, 29, 20, 0),
      );
      ambient.setProximityNear(true, DateTime(2026, 10, 29, 20, 0));
      ambient.setProximityNear(false, DateTime(2026, 10, 29, 21, 0));
      // One minute after the flip: still near (idle clock
      // restarted), not AOD from the stale 20:00 activity.
      expect(
        ambient.modeAt(DateTime(2026, 10, 29, 21, 1)),
        AmbientMode.near,
      );
      expect(
        ambient.modeAt(DateTime(2026, 10, 29, 21, 2)),
        AmbientMode.far,
      );
      expect(
        ambient.modeAt(DateTime(2026, 10, 29, 21, 10)),
        AmbientMode.aod,
      );
      ambient.dispose();
    });
  });

  group('BrightnessController', () {
    test('AOD dims to day level and saves the previous level', () async {
      final platform = FakeKioskPlatform();
      final controller = BrightnessController(platform);
      await controller.applyMode(AmbientMode.aod, isNight: false);
      expect(platform.sets, [0.15]);
      expect(controller.isDimmed, isTrue);

      await controller.applyMode(AmbientMode.near, isNight: false);
      expect(platform.sets, [0.15, 0.8]);
      expect(controller.isDimmed, isFalse);
    });

    test('night AOD dims lower; day/night switch re-dims', () async {
      final platform = FakeKioskPlatform();
      final controller = BrightnessController(platform);
      await controller.applyMode(AmbientMode.aod, isNight: false);
      await controller.applyMode(AmbientMode.aod, isNight: true);
      expect(platform.sets, [0.15, 0.05]);
      await controller.applyMode(AmbientMode.far, isNight: true);
      expect(platform.sets, [0.15, 0.05, 0.8]);
    });

    test('unavailable hardware falls back silently, no retry storm',
        () async {
      final platform = FakeKioskPlatform()..setWorks = false;
      final controller = BrightnessController(platform);
      await controller.applyMode(AmbientMode.aod, isNight: false);
      expect(controller.isDimmed, isFalse);
      // A second AOD entry does not keep hammering setBrightness.
      await controller.applyMode(AmbientMode.near, isNight: false);
      await controller.applyMode(AmbientMode.aod, isNight: false);
      expect(platform.sets, isEmpty);
    });

    test('disabled restores and never dims', () async {
      final platform = FakeKioskPlatform();
      final controller = BrightnessController(platform);
      await controller.applyMode(AmbientMode.aod, isNight: false);
      controller.enabled = false;
      await controller.applyMode(AmbientMode.aod, isNight: false);
      expect(controller.isDimmed, isFalse);
      expect(platform.sets, [0.15, 0.8]);
    });

    test('restore uses platform restore when no level was readable',
        () async {
      final platform = FakeKioskPlatform()..brightness = null;
      final controller = BrightnessController(platform);
      await controller.applyMode(AmbientMode.aod, isNight: false);
      await controller.applyMode(AmbientMode.near, isNight: false);
      expect(platform.restores, 1);
    });
  });
}
