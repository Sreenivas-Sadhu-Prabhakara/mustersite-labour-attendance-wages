import 'package:flutter_test/flutter_test.dart';
import 'package:mustersite/domain/day.dart';

void main() {
  group('a calendar day', () {
    test('parses and prints ISO', () {
      expect(Day.parse('2026-12-01'), const Day(2026, 12, 1));
      expect(const Day(2026, 12, 1).iso, '2026-12-01');
      expect(const Day(2026, 2, 9).iso, '2026-02-09');
    });

    test('refuses a date that does not exist', () {
      expect(Day.parse('2026-02-30'), isNull);
      expect(Day.parse('2026-13-01'), isNull);
      expect(Day.parse('01-12-2026'), isNull);
      expect(Day.parse(''), isNull);
    });

    test('orders by date', () {
      expect(const Day(2026, 12, 1) < const Day(2026, 12, 2), isTrue);
      expect(const Day(2026, 11, 30) < const Day(2026, 12, 1), isTrue);
      expect(const Day(2025, 12, 31) < const Day(2026, 1, 1), isTrue);
      expect(const Day(2026, 12, 1) >= const Day(2026, 12, 1), isTrue);
    });

    test('adds days across a month and a year boundary', () {
      expect(const Day(2026, 11, 30).addDays(1), const Day(2026, 12, 1));
      expect(const Day(2026, 12, 31).addDays(1), const Day(2027, 1, 1));
      expect(const Day(2026, 3, 1).addDays(-1), const Day(2026, 2, 28));
      expect(const Day(2024, 3, 1).addDays(-1), const Day(2024, 2, 29));
    });

    test('counts days between two dates', () {
      expect(const Day(2026, 11, 30).daysUntil(const Day(2026, 12, 6)), 6);
      expect(const Day(2026, 12, 6).daysUntil(const Day(2026, 11, 30)), -6);
    });

    test('a label is ASCII and readable at arm\'s length', () {
      final label = const Day(2026, 12, 1).label;
      expect(label, 'Tue 01 Dec 2026');
      expect(label.codeUnits.every((c) => c < 128), isTrue);
    });
  });

  group('a payout period', () {
    test('seven days from any start day', () {
      final week = DayRange.lengthFrom(const Day(2026, 11, 30), 7);
      expect(week.end, const Day(2026, 12, 6));
      expect(week.lengthInDays, 7);
      expect(week.days, hasLength(7));
      expect(week.contains(const Day(2026, 12, 6)), isTrue);
      expect(week.contains(const Day(2026, 12, 7)), isFalse);
      expect(week.contains(const Day(2026, 11, 29)), isFalse);
    });

    test('a fortnight is just a longer period', () {
      expect(
        DayRange.lengthFrom(const Day(2026, 12, 1), 14).end,
        const Day(2026, 12, 14),
      );
    });

    test('one day is a valid period', () {
      final one = DayRange.lengthFrom(const Day(2026, 12, 1), 1);
      expect(one.lengthInDays, 1);
      expect(one.start, one.end);
    });
  });
}
