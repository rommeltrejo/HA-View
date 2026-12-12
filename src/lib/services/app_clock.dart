/// The app's clock, injected into time-based controllers so
/// their logic is testable at any hour (midnight rollover,
/// DST edges) without faking the system clock. Widgets that
/// merely display the current time read the clock through
/// their controller or keep [DateTime.now] at the leaf.
abstract class AppClock {
  DateTime now();
}

class SystemClock implements AppClock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}

/// A clock tests can move by hand.
class ManualClock implements AppClock {
  ManualClock(this.current);

  DateTime current;

  @override
  DateTime now() => current;

  void advance(Duration duration) {
    current = current.add(duration);
  }
}
