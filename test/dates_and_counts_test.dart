import 'package:book_me/services/repository_support.dart';
import 'package:book_me/utils/booking_dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('day numbers', () {
    test('count days since 1970-01-01', () {
      expect(dayNumber(DateTime(1970, 1, 1)), 0);
      expect(dayNumber(DateTime(1970, 1, 2)), 1);
      expect(dayNumber(DateTime(2026, 1, 1)), 20454);
    });

    test('ignore the time of day', () {
      expect(
        dayNumber(DateTime(2026, 3, 1, 23, 59)),
        dayNumber(DateTime(2026, 3, 1, 0, 1)),
      );
    });

    test('convert back to the same calendar date', () {
      for (final date in [
        DateTime(2026, 2, 28),
        DateTime(2028, 2, 29),
        DateTime(2026, 12, 31),
      ]) {
        expect(dateFromDayNumber(dayNumber(date)), date);
      }
    });

    test('are consecutive across month and year ends', () {
      expect(
        dayNumber(DateTime(2027, 1, 1)) - dayNumber(DateTime(2026, 12, 31)),
        1,
      );
      expect(
        dayNumber(DateTime(2026, 3, 1)) - dayNumber(DateTime(2026, 2, 28)),
        1,
      );
    });

    test('Pakistan today is a plausible date', () {
      final today = pakistanToday();
      expect(today.hour, 0);
      expect(pakistanTodayNumber(), dayNumber(today));
    });
  });

  group('stay dates', () {
    test('count nights between two dates', () {
      expect(
        DateTimeRangeInput(DateTime(2026, 3, 1), DateTime(2026, 3, 4)).nights,
        3,
      );
      expect(
        DateTimeRangeInput(DateTime(2026, 2, 27), DateTime(2026, 3, 2)).nights,
        3,
      );
    });

    test('format rupees without cents', () {
      expect(rupees(4500), 'PKR 4,500');
      expect(rupees(12650), 'PKR 12,650');
    });

    test('key dates as yyyy-MM-dd', () {
      expect(dateKey(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('availability counts', () {
    test('ignore zero, negative and non-numeric values', () {
      expect(readDayCounts({'1': 2, '2': 0, '3': -1, '4': 'x'}), {'1': 2});
      expect(readDayCounts(null), isEmpty);
    });

    test('shift adds and removes nights and drops empty days', () {
      final next = shiftDayCounts(
        {'10': 1, '11': 2},
        remove: [10, 11],
        add: [12],
      );
      expect(next, {'11': 1, '12': 1});
    });

    test('lists the nights of a stay', () {
      expect(dayRange(100, 3), [100, 101, 102]);
      expect(dayRange(100, 0), isEmpty);
    });
  });
}
