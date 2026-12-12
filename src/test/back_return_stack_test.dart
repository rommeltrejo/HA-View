import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/widgets/app_back_gestures.dart';

/// Back remembers where an app was opened from (reported
/// 2026-12-06: an app opened by tapping a face sent back to
/// the Apps Drawer menu instead of the face). Destinations
/// are the shell's names: 'home', 'drawer', 'ha',
/// 'settings', 'app:ID'.
void main() {
  group('BackReturnStack', () {
    test('app opened from a face goes back to the face', () {
      final stack = BackReturnStack();
      stack.recordLeaving('home', entering: 'app:weather');
      expect(stack.pop(), 'home');
      expect(stack.pop(), isNull);
    });

    test('app opened from the menu goes back to the menu', () {
      final stack = BackReturnStack();
      stack.recordLeaving('home', entering: 'drawer');
      stack.recordLeaving('drawer', entering: 'app:weather');
      expect(stack.pop(), 'drawer');
      expect(stack.pop(), 'home');
    });

    test('app opened from another app goes back to that app first', () {
      final stack = BackReturnStack();
      // Face -> Home app -> Cameras (Home's camera tile).
      stack.recordLeaving('home', entering: 'app:home-modular');
      stack.recordLeaving('app:home-modular', entering: 'app:home-camera');
      expect(stack.pop(), 'app:home-modular');
      expect(stack.pop(), 'home');
    });

    test('settings opened from the menu goes back to the menu', () {
      final stack = BackReturnStack();
      stack.recordLeaving('home', entering: 'drawer');
      stack.recordLeaving('drawer', entering: 'settings');
      expect(stack.pop(), 'drawer');
    });

    test('navigating to the screen already showing records nothing', () {
      final stack = BackReturnStack();
      stack.recordLeaving('app:weather', entering: 'app:weather');
      expect(stack.isEmpty, isTrue);
      expect(stack.pop(), isNull);
    });

    test('going Home forgets every return target', () {
      final stack = BackReturnStack();
      stack.recordLeaving('home', entering: 'drawer');
      stack.recordLeaving('drawer', entering: 'app:timer');
      stack.clear();
      expect(stack.isEmpty, isTrue);
      expect(stack.pop(), isNull);
    });
  });
}
