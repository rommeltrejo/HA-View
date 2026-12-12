import 'dart:async';

import 'package:flutter/services.dart';

import 'app_log.dart';

/// The app's heartbeat: every few seconds the platform
/// refreshes a heartbeat file (Windows:
/// %LOCALAPPDATA%\HA View\heartbeat.txt; Android: the app
/// files dir). The watchdog — `ha_view.exe --watchdog` on
/// Windows, the foreground service on Android — treats a
/// heartbeat older than 30 seconds as a hung app and
/// restarts it. A heartbeat that stops because the Dart
/// isolate froze is exactly the failure it exists to catch,
/// so the beat runs on a plain timer, not on frame ticks.
class HeartbeatWriter {
  HeartbeatWriter({
    Future<void> Function()? beat,
    this.interval = const Duration(seconds: 5),
  }) : _beat = beat ?? _channelBeat;

  final Future<void> Function() _beat;
  final Duration interval;

  Timer? _timer;
  bool _disabled = false;

  static const MethodChannel _channel = MethodChannel('ha_view/kiosk');

  static Future<void> _channelBeat() async {
    await _channel.invokeMethod<bool>('heartbeat');
  }

  /// Beats once immediately, then every [interval]. On a
  /// platform without the channel (tests, desktop dev) the
  /// first miss disables the writer quietly.
  void start() {
    if (_timer != null) return;
    unawaited(_beatOnce());
    _timer = Timer.periodic(interval, (_) => unawaited(_beatOnce()));
  }

  Future<void> _beatOnce() async {
    if (_disabled) return;
    try {
      await _beat();
    } on MissingPluginException {
      _disabled = true;
      _timer?.cancel();
      _timer = null;
    } catch (e) {
      AppLog.warn('heartbeat', 'heartbeat write failed', e);
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
