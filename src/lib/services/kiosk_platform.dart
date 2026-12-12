import 'package:flutter/services.dart';

import 'app_log.dart';

/// The kiosk duties only the platform can do: hardware screen
/// brightness and the device proximity sensor. Implemented by
/// the Android activity and the Windows runner over method /
/// event channels; unavailable duties report so and the app
/// falls back (software dim, touch-only wake) without error.
abstract class KioskPlatform {
  /// Current hardware brightness 0..1, or null when the
  /// platform cannot report it.
  Future<double?> getBrightness();

  /// Sets hardware brightness 0..1. False when unavailable.
  Future<bool> setBrightness(double level);

  /// Returns brightness to the system/user level. False when
  /// unavailable.
  Future<bool> restoreBrightness();

  /// True when this device has a proximity sensor.
  Future<bool> get proximityAvailable;

  /// Proximity near/far events. Emits nothing on devices
  /// without a sensor.
  Stream<bool> get proximityNear;

  /// Refreshes the heartbeat file the watchdog reads.
  /// False when the platform has no heartbeat file.
  Future<bool> heartbeat();

  /// Android: true when the system lets HA View run in the
  /// background without battery limits (needed for the
  /// watchdog service to survive). True where the concept
  /// does not apply.
  Future<bool> get batteryExempt;

  /// Android: opens the system prompt to exempt HA View
  /// from battery limits. No-op elsewhere.
  Future<void> requestBatteryExemption();
}

class MethodChannelKioskPlatform implements KioskPlatform {
  static const MethodChannel _channel = MethodChannel('ha_view/kiosk');
  static const EventChannel _proximityChannel = EventChannel(
    'ha_view/proximity',
  );

  @override
  Future<double?> getBrightness() async {
    try {
      final value = await _channel.invokeMethod<num>('getBrightness');
      return value?.toDouble();
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      AppLog.warn('kiosk', 'getBrightness failed', e);
      return null;
    }
  }

  @override
  Future<bool> setBrightness(double level) async {
    try {
      final ok = await _channel.invokeMethod<bool>('setBrightness', {
        'level': level.clamp(0.0, 1.0),
      });
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      AppLog.warn('kiosk', 'setBrightness failed', e);
      return false;
    }
  }

  @override
  Future<bool> restoreBrightness() async {
    try {
      final ok = await _channel.invokeMethod<bool>('restoreBrightness');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      AppLog.warn('kiosk', 'restoreBrightness failed', e);
      return false;
    }
  }

  @override
  Future<bool> get proximityAvailable async {
    try {
      final ok = await _channel.invokeMethod<bool>('proximityAvailable');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      AppLog.warn('kiosk', 'proximityAvailable failed', e);
      return false;
    }
  }

  @override
  Future<bool> heartbeat() async {
    try {
      final ok = await _channel.invokeMethod<bool>('heartbeat');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      AppLog.warn('kiosk', 'heartbeat failed', e);
      return false;
    }
  }

  @override
  Future<bool> get batteryExempt async {
    try {
      final ok = await _channel.invokeMethod<bool>('batteryExempt');
      return ok ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException catch (e) {
      AppLog.warn('kiosk', 'batteryExempt failed', e);
      return true;
    }
  }

  @override
  Future<void> requestBatteryExemption() async {
    try {
      await _channel.invokeMethod<void>('requestBatteryExemption');
    } on MissingPluginException {
      // No battery exemption concept on this platform.
    } on PlatformException catch (e) {
      AppLog.warn('kiosk', 'requestBatteryExemption failed', e);
    }
  }

  @override
  Stream<bool> get proximityNear {
    return _proximityChannel
      .receiveBroadcastStream()
      .map((event) => event == true)
      .handleError((Object e) {
          AppLog.warn('kiosk', 'proximity stream error', e);
        });
  }
}
