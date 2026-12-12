import 'package:flutter/foundation.dart';

/// The app's one logging door. Every failure that used to vanish
/// into a bare `catch (_)` reports here instead, tagged by area,
/// so a kiosk problem is diagnosable from the log rather than
/// invisible. Phase 2 routes this to the Windows Event Log /
/// Android logcat alongside the watchdog; the call sites do not
/// change when that lands.
abstract final class AppLog {
  static void warn(String tag, String message, [Object? error]) {
    debugPrint('[ha-view/$tag] $message${error == null ? '' : ': $error'}');
  }

  static void error(String tag, String message, [Object? error]) {
    debugPrint('[ha-view/$tag] ERROR $message${error == null ? '' : ': $error'}');
  }
}
