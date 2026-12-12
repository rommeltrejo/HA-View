import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

// Keep a strong reference for the lifetime of the kiosk process.
final _kioskWindow = _KioskWindow();

class _KioskWindow extends WindowListener {
  bool _restoring = false;

  Future<void> restoreFullscreen() async {
    if (_restoring) return;
    _restoring = true;
    try {
      if (await windowManager.isMinimized()) await windowManager.restore();
      await windowManager.setFullScreen(true);
      await windowManager.show();
    } finally {
      _restoring = false;
    }
  }

  @override
  void onWindowLeaveFullScreen() {
    restoreFullscreen();
  }

  @override
  void onWindowMinimize() {
    restoreFullscreen();
  }
}

Future<void> setupDesktopWindow() async {
  if (defaultTargetPlatform != TargetPlatform.windows &&
      defaultTargetPlatform != TargetPlatform.macOS) {
    return;
  }
  await windowManager.ensureInitialized();
  windowManager.addListener(_kioskWindow);
  // Await readiness and the fullscreen/show operations instead of leaving an
  // unobserved startup callback racing the first Flutter frame.
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(center: true, titleBarStyle: TitleBarStyle.normal),
  );
  await _kioskWindow.restoreFullscreen();
  await windowManager.focus();
}
