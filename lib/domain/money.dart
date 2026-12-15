/// Money for a wage register.
///
/// Every amount in this app is a whole number of **minor units** in an `int` —
/// paise for Indian rupees, centavos for Philippine pesos. Never a `double`: a
/// wage sheet is added up, halved and multiplied out, and a binary float drifts
/// while doing it. A drifting wage is a wage dispute.
///
/// The unit is explicit everywhere: the data model holds `...Minor` fields and
/// the UI prints the ISO currency code next to the number.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// How a currency groups the digits left of the decimal point.
enum DigitGrouping {
  /// Last three digits, then groups of two: `12,34,567`.
  indian,

  /// Groups of three: `1,234,567`.
  western,
}

/// The two currencies this tool supports. Both have 100 minor units.
///
/// The code is printed rather than a symbol, because the rupee and peso signs
/// are outside ASCII and this app refuses to fetch a font to draw a glyph.
enum Currency {
  inr('INR', 'paise', DigitGrouping.indian),
  php('PHP', 'centavos', DigitGrouping.western);

  const Currency(this.code, this.minorName, this.grouping);

  /// ISO 4217 code, e.g. `INR`.
  final String code;

  /// What one hundredth is called, for labels such as "rate in paise".
  final String minorName;

  final DigitGrouping grouping;

  static const int minorPerMajor = 100;

  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.inr;
  }
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  var end = digits.length;
  while (end > size) {
    out.insert(0, digits.substring(end - size, end));
    end -= size;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}

/// Groups a run of digits according to [grouping].
String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  switch (grouping) {
    case DigitGrouping.western:
      return _groupFromRight(digits, 3);
    case DigitGrouping.indian:
      final last3 = digits.substring(digits.length - 3);
      final rest = digits.substring(0, digits.length - 3);
      return '${_groupFromRight(rest, 2)},$last3';
  }
}

/// `1,234.56` — grouped, always two decimals, no currency code.
///
/// Wages are shown to the paise because that is what a half day of an odd rate
/// comes to, and because a worker checking the sheet should see the same figure
/// the register holds.
String formatMinor(int minor, Currency currency) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorPerMajor;
  final frac = (abs % Currency.minorPerMajor).toString().padLeft(2, '0');
  final body = '${groupDigits(major.toString(), currency.grouping)}.$frac';
  return negative ? '-$body' : body;
}

/// `INR 1,234.56` — the form used on screen and in exports.
String formatMoney(int minor, Currency currency) =>
    '${currency.code} ${formatMinor(minor, currency)}';

/// `1234.56` — plain, ungrouped, for a CSV cell a spreadsheet must read back.
String minorToDecimalString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorPerMajor;
  final frac = (abs % Currency.minorPerMajor).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$major.$frac';
}

/// The largest daily rate this tool will accept, in minor units: 10,00,000.00.
///
/// A daily wage larger than that is a slipped finger, not a rate. The cap also
/// keeps a week of entries from overflowing an `int` when multiplied out.
const int maxRateMinor = 100000000;

/// Reads a typed amount (`950`, `950.50`, `1,230.75`) into minor units.
///
/// Returns null for anything that is not a plain positive amount with at most
/// two decimals. A longer fraction is rejected rather than rounded away: if the
/// notification says a figure this tool cannot hold exactly, the operator
/// should see that, not a quietly altered rate.
int? parseMinor(String raw) {
  final s = raw.trim().replaceAll(',', '');
  if (s.isEmpty) return null;
  final m = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final major = int.tryParse(m.group(1)!);
  if (major == null || major > maxRateMinor ~/ Currency.minorPerMajor) {
    return null;
  }
  final fracText = m.group(2);
  final frac = fracText == null ? 0 : int.parse(fracText.padRight(2, '0'));
  return major * Currency.minorPerMajor + frac;
}

/// Half of a daily rate, in minor units, **rounded half up**.
///
/// On an odd rate the half day cannot be exact: half of 583.33 is 291.665. This
/// tool rounds the half-day wage **up**, so the extra paise goes to the worker
/// and never to the contractor. Stated here, in the UI, in the README, and
/// tested in `test/money_test.dart`.
///
/// It is a rounding rule of this tool, not a rule taken from any notification.
/// A site whose contract or notification rounds differently must say so and
/// pay from its own figure.
int halfDayMinor(int fullDayMinor) => (fullDayMinor + 1) ~/ 2;

/// Overtime pay for [minutes] at [hourlyMinor] per hour, **rounded half up**.
///
/// Same reasoning as [halfDayMinor]: the part-hour is rounded in the worker's
/// favour. Returns 0 for 0 minutes.
int overtimeMinor(int minutes, int hourlyMinor) =>
    (minutes * hourlyMinor + 30) ~/ 60;
