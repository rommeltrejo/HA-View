import '../widgets/app_back_gestures.dart';

/// The shell's destination state machine: which screen is
/// showing (Home faces, Apps Drawer, HA app, Settings, a
/// Face + App pair's app, or a web app), and where back
/// returns to.
///
/// Every navigation records the screen it leaves in the
/// return stack, so back remembers whether the app was
/// opened from a face or from the Apps Drawer menu
/// (reported 2026-12-06: an app opened by tapping a face
/// sent back to the menu instead of the face).
///
/// The shell owns setState and the internal back step
/// (AppBackController); this class only holds destinations.
class ShellNavigation {
  final BackReturnStack _returnStack = BackReturnStack();

  bool showDrawer = false;
  bool showHa = false;
  bool showSettings = false;
  String? openAppId;
  String? openWebAppId;

  /// True while any screen covers the Home faces.
  bool get anyScreenOpen =>
      showDrawer ||
      showHa ||
      showSettings ||
      openAppId != null ||
      openWebAppId != null;

  String get currentDest {
    if (openAppId != null) return 'app:$openAppId';
    if (openWebAppId != null) return 'webapp:$openWebAppId';
    if (showSettings) return 'settings';
    if (showHa) return 'ha';
    if (showDrawer) return 'drawer';
    return 'home';
  }

  void applyDest(String dest) {
    showDrawer = dest == 'drawer';
    showHa = dest == 'ha';
    showSettings = dest == 'settings';
    openAppId = dest.startsWith('app:') ? dest.substring(4) : null;
    openWebAppId = dest.startsWith('webapp:') ? dest.substring(7) : null;
  }

  /// Navigate to [dest], remembering the current screen as
  /// back's return target. Returns false when already there.
  bool navigateTo(String dest) {
    if (dest == currentDest) return false;
    _returnStack.recordLeaving(currentDest, entering: dest);
    applyDest(dest);
    return true;
  }

  /// Home: close every app screen, leaving the current face
  /// showing, and forget the return stack.
  void goHome() {
    _returnStack.clear();
    applyDest('home');
  }

  /// Where back lands once the app's internal back step has
  /// had its chance: the screen the app was opened from —
  /// the face it was tapped on, the Apps Drawer menu, or
  /// the app that opened it. With nothing remembered
  /// (should not happen), back lands on the menu, or on
  /// setup/Home before any address is saved.
  String backTarget({required bool hasUrl}) {
    final backTo = _returnStack.pop();
    if (backTo != null) return backTo;
    return hasUrl ? 'drawer' : 'home';
  }

  /// Change-address: forget the return stack and close
  /// every screen so setup shows.
  void resetForSetup() {
    _returnStack.clear();
    applyDest('home');
  }

  /// Apps Drawer: swipe up from Home opens it; the HA
  /// long-press opens it from the dashboard.
  void openDrawer() => navigateTo('drawer');

  /// HA app, from the drawer (or a camera-dashboard shortcut).
  void openHa() => navigateTo('ha');

  /// Settings app, from the drawer, the HA error screen, or
  /// setup.
  void openSettings() => navigateTo('settings');

  /// A Face + App pair's app, from its face tile or the drawer.
  void openApp(String id) => navigateTo('app:$id');

  /// Web app (Hermes, OpenClaw), from the Apps Drawer.
  void openWebApp(String id) => navigateTo('webapp:$id');
}
