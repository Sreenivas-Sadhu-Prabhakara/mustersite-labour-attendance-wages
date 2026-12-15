import 'package:flutter_test/flutter_test.dart';
import 'package:mustersite/domain/money.dart';

void main() {
  group('formatting', () {
    test('always shows two decimals, because a half day lands on paise', () {
      expect(formatMinor(62500, Currency.inr), '625.00');
      expect(formatMinor(29167, Currency.inr), '291.67');
      expect(formatMinor(0, Currency.inr), '0.00');
    });

    test('groups Indian and Philippine amounts their own way', () {
      expect(formatMinor(12345678, Currency.inr), '1,23,456.78');
      expect(formatMinor(12345678, Currency.php), '123,456.78');
    });

    test('prints the currency code rather than a symbol', () {
      // The rupee and peso signs are outside ASCII; this app ships one bundled
      // font and asks no font server for a glyph.
      expect(formatMoney(62500, Currency.inr), 'INR 625.00');
      expect(formatMoney(62500, Currency.php), 'PHP 625.00');
      expect(
        formatMoney(62500, Currency.inr).codeUnits.every((c) => c < 128),
        isTrue,
      );
    });

    test('a CSV cell is plain and ungrouped', () {
      expect(minorToDecimalString(12345678), '123456.78');
      expect(minorToDecimalString(5), '0.05');
      expect(minorToDecimalString(-5), '-0.05');
    });

    test('negative amounts keep their sign', () {
      expect(formatMinor(-62500, Currency.inr), '-625.00');
    });
  });

  group('reading a typed rate', () {
    test('accepts the shapes a rate is typed in', () {
      expect(parseMinor('625'), 62500);
      expect(parseMinor('625.50'), 62550);
      expect(parseMinor('1,230.75'), 123075);
      expect(parseMinor(' 625 '), 62500);
      expect(parseMinor('625.5'), 62550);
    });

    test('refuses anything that is not a plain amount', () {
      expect(parseMinor(''), isNull);
      expect(parseMinor('abc'), isNull);
      expect(parseMinor('-625'), isNull);
      expect(
        parseMinor('625.555'),
        isNull,
        reason: 'a third decimal is refused, not rounded away',
      );
      expect(parseMinor('99999999'), isNull, reason: 'over the cap');
    });
  });

  group('the rounding rules, stated and tested', () {
    test('a half day is rounded up, so the paise goes to the worker', () {
      expect(halfDayMinor(62500), 31250, reason: 'even, no rounding needed');
      expect(halfDayMinor(58333), 29167, reason: '291.665 rounds up');
      expect(halfDayMinor(1), 1, reason: 'half of one paise is one paise');
      expect(halfDayMinor(0), 0);
      expect(halfDayMinor(3), 2, reason: '1.5 paise rounds up to 2');
    });

    test('two half days never come to less than a full day', () {
      for (var rate = 0; rate < 2000; rate++) {
        expect(
          halfDayMinor(rate) * 2,
          greaterThanOrEqualTo(rate),
          reason: 'rate $rate',
        );
      }
    });

    test('overtime rounds up on the part-paise too', () {
      expect(overtimeMinor(60, 10000), 10000);
      expect(overtimeMinor(90, 10000), 15000);
      expect(overtimeMinor(25, 10000), 4167, reason: '41.6666 rounds up');
      expect(overtimeMinor(0, 10000), 0);
      expect(
        overtimeMinor(1, 1),
        0,
        reason: 'a sixtieth of a paise is nothing',
      );
      expect(overtimeMinor(30, 1), 1, reason: 'half a paise rounds up to one');
    });

    test('a long week of wages stays exact', () {
      // The reason for integer paise: a float would drift over a month of
      // odd half-day rates.
      var total = 0;
      for (var i = 0; i < 1000; i++) {
        total += halfDayMinor(58333);
      }
      expect(total, 29167000);
    });
  });
}
