import '../services/camera_dashboard.dart';
import '../services/settings_store.dart';
import '../services/theme_controller.dart';
import '../services/calendar_controller.dart';
import '../services/home_camera_controller.dart';
import '../services/home_modular_controller.dart';
import '../services/media_controller.dart';
import '../services/find_my_controller.dart';
import '../services/doorbell_controller.dart';
import '../services/safety_controller.dart';
import '../services/todo_controller.dart';
import '../services/timer_controller.dart';
import '../services/weather_controller.dart';
import 'face.dart';
import 'ha_face.dart';

/// The face list, in swipe/chooser order. The HA face is first and is
/// the only dashboard face. Idle rotation (post-MVP) excludes the HA
/// face; swipe and chooser include it.
class FaceRegistry {
  static List<Face> build({
    required String haUrl,
    required SettingsStore settings,
    required ThemeController themeController,
    required TimerController timerController,
    required CalendarController calendarController,
    required WeatherController weatherController,
    required HomeModularController homeModularController,
    required HomeCameraController homeCameraController,
    required MediaController mediaController,
    required TodoController todoController,
    required FindMyController findMyController,
    required DoorbellController doorbellController,
    required SafetyController safetyController,
    required void Function() onEditAddress,
    required void Function() onSettings,
    required List<String> Function() contextEntityIdsProvider,
    required void Function(Map<String, String> sample) onContextSample,
    required CameraDashboardNavigator cameraDashboardNavigator,
    required void Function() onLongPress,
    required void Function(bool forward) onSwipe,
    required void Function() onDashboardActivity,
    required void Function() onClose,
    required bool active,
  }) {
    return [
      HaFace(
        baseUrl: haUrl,
        settings: settings,
        themeController: themeController,
        timerController: timerController,
        calendarController: calendarController,
        weatherController: weatherController,
        homeModularController: homeModularController,
        homeCameraController: homeCameraController,
        mediaController: mediaController,
        todoController: todoController,
        findMyController: findMyController,
        doorbellController: doorbellController,
        safetyController: safetyController,
        onEditAddress: onEditAddress,
        onSettings: onSettings,
        contextEntityIdsProvider: contextEntityIdsProvider,
        onContextSample: onContextSample,
        cameraDashboardNavigator: cameraDashboardNavigator,
        onLongPress: onLongPress,
        onSwipe: onSwipe,
        onDashboardActivity: onDashboardActivity,
        onClose: onClose,
        active: active,
      ),
    ];
  }
}
