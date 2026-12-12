import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/calendar_data.dart';

void main() {
  test('sunday-first grid: Oct 2026 starts Sunday Sep 27', () {
    // Oct 1 2026 is a Thursday, so 4 leading days.
    expect(sundayFirstLeading(2026, 10), 4);
    expect(
      sundayFirstGridStart(2026, 10),
      DateTime(2026, 9, 27),
    );
    // Nov 1 2026 is a Sunday, so no leading days.
    expect(sundayFirstLeading(2026, 11), 0);
    expect(
      sundayFirstGridStart(2026, 11),
      DateTime(2026, 11, 1),
    );
  });

  test('DST end: Oct 2026 grid last row is Nov 1-7, no duplicates', () {
    // Regression: Nov 1 2026 is US DST end (a 25-hour day).
    // Building cells as gridStart.add(Duration(days: index))
    // lands at 23:00 the previous day after the fall-back, so
    // the last row read 1, 1, 2, 3, 4, 5, 6 — Nov 1 duplicated,
    // Nov 7 missing. gridDate uses calendar arithmetic, so it
    // cannot duplicate or skip a date at any DST transition.
    // Note: this only reproduces the old bug under a DST
    // timezone (e.g. TZ=America/New_York); under UTC the old
    // code happened to give the same answer.
    final start = sundayFirstGridStart(2026, 10);
    expect(start, DateTime(2026, 9, 27));
    final lastRow = [for (var i = 35; i < 42; i++) gridDate(start, i)];
    expect(lastRow.map((d) => d.day).toList(), [1, 2, 3, 4, 5, 6, 7]);
    expect(lastRow.every((d) => d.month == 11 && d.year == 2026), isTrue);
    // The whole 42-cell grid must be 42 consecutive days.
    final all = [for (var i = 0; i < 42; i++) gridDate(start, i)];
    expect(all.toSet().length, 42);
    for (var i = 1; i < all.length; i++) {
      final prev = all[i - 1];
      final expected = DateTime(prev.year, prev.month, prev.day + 1);
      expect(all[i], expected);
    }
  });

  test('DST start: Mar 2027 grid is 42 consecutive days', () {
    // Mar 14 2027 is US DST start (a 23-hour day). The grid
    // must still run day by day through it with no duplicate
    // or skipped date. Mar 1 2027 is a Monday, so 1 leading day.
    final start = sundayFirstGridStart(2027, 3);
    expect(start, DateTime(2027, 2, 28));
    final all = [for (var i = 0; i < 42; i++) gridDate(start, i)];
    expect(all.toSet().length, 42);
    // Mar 14 itself is present exactly once, in position 14.
    expect(all[14], DateTime(2027, 3, 14));
    expect(all[15], DateTime(2027, 3, 15));
    for (var i = 1; i < all.length; i++) {
      final prev = all[i - 1];
      expect(all[i], DateTime(prev.year, prev.month, prev.day + 1));
    }
  });
}
