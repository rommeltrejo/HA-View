import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/shell_navigation.dart';

void main() {
  group('shell navigation', () {
    test('starts on Home with nothing open', () {
      final nav = ShellNavigation();
      expect(nav.currentDest, 'home');
      expect(nav.anyScreenOpen, isFalse);
    });

    test('exactly one screen shows at a time', () {
      final nav = ShellNavigation();
      nav.openDrawer();
      expect(nav.showDrawer, isTrue);
      nav.openApp('timer');
      expect(nav.showDrawer, isFalse);
      expect(nav.openAppId, 'timer');
      expect(nav.currentDest, 'app:timer');
      nav.openWebApp('hermes');
      expect(nav.openAppId, isNull);
      expect(nav.openWebAppId, 'hermes');
      nav.openHa();
      expect(nav.openWebAppId, isNull);
      expect(nav.showHa, isTrue);
      nav.openSettings();
      expect(nav.showHa, isFalse);
      expect(nav.showSettings, isTrue);
    });

    test('navigating to the current destination is a no-op', () {
      final nav = ShellNavigation();
      nav.openDrawer();
      expect(nav.navigateTo('drawer'), isFalse);
      // The no-op must not stack a return entry: back still
      // lands on Home, where the drawer was opened from.
      expect(nav.backTarget(hasUrl: true), 'home');
    });

    test('back returns to the face the app was opened from', () {
      final nav = ShellNavigation();
      nav.openApp('weather');
      expect(nav.backTarget(hasUrl: true), 'home');
    });

    test('back returns to the drawer when opened from the menu', () {
      final nav = ShellNavigation();
      nav.openDrawer();
      nav.openApp('timer');
      expect(nav.backTarget(hasUrl: true), 'drawer');
    });

    test('back returns to the app that opened another app', () {
      final nav = ShellNavigation();
      nav.openApp('home-modular');
      nav.openApp('home-camera');
      expect(nav.backTarget(hasUrl: true), 'app:home-modular');
    });

    test('goHome forgets the return stack', () {
      final nav = ShellNavigation();
      nav.openDrawer();
      nav.openSettings();
      nav.goHome();
      expect(nav.currentDest, 'home');
      expect(nav.anyScreenOpen, isFalse);
      // Nothing remembered: falls back to the drawer with a
      // saved address, Home without one.
      expect(nav.backTarget(hasUrl: true), 'drawer');
      expect(nav.backTarget(hasUrl: false), 'home');
    });

    test('resetForSetup closes every screen and forgets returns', () {
      final nav = ShellNavigation();
      nav.openHa();
      nav.resetForSetup();
      expect(nav.currentDest, 'home');
      expect(nav.anyScreenOpen, isFalse);
      expect(nav.backTarget(hasUrl: false), 'home');
    });
  });
}
