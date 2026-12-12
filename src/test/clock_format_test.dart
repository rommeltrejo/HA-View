import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/clock_format.dart';

void main() {
  test('time formats as 24-hour HH:MM', () {
    expect(formatTime(DateTime(2026, 10, 28, 14, 5)), '14:05');
    expect(formatTime(DateTime(2026, 10, 28, 0, 0)), '00:00');
  });

  test('12-hour time and period match the old Clock 1 face', () {
    expect(formatTime12h(DateTime(2026, 10, 28, 14, 5)), '2:05');
    expect(formatTime12h(DateTime(2026, 10, 28, 0, 5)), '12:05');
  });

  test('hour labels are 12-hour, as the desktop weather face showed', () {
    expect(formatHour12h(DateTime(2026, 10, 29, 11, 0)), '11 AM');
    expect(formatHour12h(DateTime(2026, 10, 29, 12, 0)), '12 PM');
    expect(formatHour12h(DateTime(2026, 10, 29, 13, 0)), '1 PM');
    expect(formatHour12h(DateTime(2026, 10, 29, 0, 0)), '12 AM');
    expect(formatPeriod(DateTime(2026, 10, 28, 14, 5)), 'PM');
    expect(formatPeriod(DateTime(2026, 10, 28, 9, 5)), 'AM');
  });

  test('month day year matches the old Clock 2 date line', () {
    expect(
      formatMonthDayYear(DateTime(2026, 10, 28)),
      'Oct 28, 2026',
    );
  });

  test('date formats as weekday, month day', () {
    expect(
      formatDate(DateTime(2026, 10, 28)),
      'Wednesday, October 28',
    );
  });

  test('flow hour is zero-padded like its minutes', () {
    expect(flowHourText(DateTime(2026, 12, 6, 19, 47)), '07');
    expect(flowHourText(DateTime(2026, 12, 6, 9, 5)), '09');
    expect(flowHourText(DateTime(2026, 12, 6, 12, 0)), '12');
    expect(flowHourText(DateTime(2026, 12, 6, 0, 0)), '12');
    expect(flowHourText(DateTime(2026, 12, 6, 23, 59)), '11');
  });

  test('flow hue sweeps midnight to midnight', () {
    expect(flowHueFor(DateTime(2026, 1, 1, 0, 0)), 0);
    expect(flowHueFor(DateTime(2026, 1, 1, 12, 0)), 180);
    expect(flowHueFor(DateTime(2026, 1, 1, 6, 0)), 90);
  });
}

