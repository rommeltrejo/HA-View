import 'ambient_controller.dart';
import 'app_log.dart';
import 'kiosk_platform.dart';

/// Hardware dimming for the dimmed Clock AOD: when the AOD
/// engages, the screen itself dims (Android window brightness,
/// Windows WMI/DDC-CI); when anything wakes the kiosk, the
/// previous level returns. The AOD's own low-luminance
/// rendering stays as the fallback on hardware that cannot
/// dim — a failed dim never breaks the AOD, it just leaves
/// the software dim to do the work alone.
class BrightnessController {
  BrightnessController(this.platform);

  final KioskPlatform platform;

  /// User toggle (Settings). Off restores immediately.
  bool enabled = true;

  /// Dim levels for the AOD, outside and inside night hours.
  double dayDimLevel = 0.15;
  double nightDimLevel = 0.05;

  double? _savedLevel;
  double? _currentDimLevel;
  bool _hardwareAvailable = true;

  bool get isDimmed => _currentDimLevel != null;

  /// Applies the ambient presentation: dim in AOD, restore
  /// otherwise.
  Future<void> applyMode(AmbientMode mode, {required bool isNight}) async {
    if (!enabled || !_hardwareAvailable) {
      await restore();
      return;
    }
    if (mode == AmbientMode.aod) {
      await _dim(isNight ? nightDimLevel : dayDimLevel);
    } else {
      await restore();
    }
  }

  Future<void> _dim(double level) async {
    if (_currentDimLevel == level) return;
    if (_currentDimLevel == null) {
      _savedLevel = await platform.getBrightness();
    }
    final ok = await platform.setBrightness(level);
    if (!ok) {
      _hardwareAvailable = false;
      _currentDimLevel = null;
      AppLog.warn(
        'brightness',
        'hardware dim unavailable; software dim only',
      );
      return;
    }
    _currentDimLevel = level;
  }

  Future<void> restore() async {
    if (_currentDimLevel == null) return;
    _currentDimLevel = null;
    final saved = _savedLevel;
    _savedLevel = null;
    final ok = saved != null
        ? await platform.setBrightness(saved)
        : await platform.restoreBrightness();
    if (!ok) {
      AppLog.warn('brightness', 'brightness restore failed');
    }
  }

  void dispose() {
    // Fire-and-forget: the platform restores on process exit
    // anyway (Android window brightness is per-window), this
    // just leaves the screen correct on a clean shutdown.
    restore();
  }
}
