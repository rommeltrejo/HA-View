import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/heartbeat.dart';

void main() {
  group('HeartbeatWriter', () {
    test('beats immediately and then on the interval', () async {
      var beats = 0;
      final writer = HeartbeatWriter(
        beat: () async => beats++,
        interval: const Duration(milliseconds: 20),
      );
      writer.start();
      await Future<void>.delayed(const Duration(milliseconds: 75));
      writer.dispose();
      expect(beats, greaterThanOrEqualTo(3));
    });

    test('a missing channel disables the writer quietly', () async {
      var beats = 0;
      final writer = HeartbeatWriter(
        beat: () async {
          beats++;
          throw MissingPluginException('no channel');
        },
        interval: const Duration(milliseconds: 10),
      );
      writer.start();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      writer.dispose();
      expect(beats, 1);
    });

    test('a failing beat is logged and retried next interval', () async {
      var beats = 0;
      final writer = HeartbeatWriter(
        beat: () async {
          beats++;
          throw StateError('disk full');
        },
        interval: const Duration(milliseconds: 15),
      );
      writer.start();
      await Future<void>.delayed(const Duration(milliseconds: 55));
      writer.dispose();
      expect(beats, greaterThanOrEqualTo(3));
    });
  });
}
