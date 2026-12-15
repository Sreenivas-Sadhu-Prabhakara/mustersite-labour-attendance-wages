/// Calendar days, kept apart from instants.
///
/// A muster roll has two different kinds of time in it and confusing them is
/// how a register stops being evidence:
///
///  * the **work date** — the day the supervisor says the work happened. It is
///    asserted by a person, it is what the wage is calculated against, and it
///    is a plain calendar day with no clock and no zone. That is [Day].
///  * the **recording instant** — when the entry was actually written into the
///    register. It comes from the device clock, never from a form field, and
///    it is stored as a UTC ISO-8601 string.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// A calendar day: year, month, day, no clock, no time zone.
class Day implements Comparable<Day> {
  const Day(this.year, this.month, this.day);

  /// The calendar day of a local [DateTime], dropping the clock.
  factory Day.fromDateTime(DateTime t) => Day(t.year, t.month, t.day);

  /// Parses `YYYY-MM-DD`. Returns null on anything else, including a date that
  /// does not exist such as `2026-02-30`.
  static Day? parse(String text) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    final probe = DateTime(y, mo, d);
    if (probe.year != y || probe.month != mo || probe.day != d) return null;
    return Day(y, mo, d);
  }

  final int year;
  final int month;
  final int day;

  /// Midday local time, so that adding days never trips over a DST boundary.
  DateTime get asDateTime => DateTime(year, month, day, 12);

  /// `YYYY-MM-DD`, the only serialised form used anywhere in the app.
  String get iso =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  /// ISO-8601 weekday: Monday is 1, Sunday is 7.
  int get weekday => asDateTime.weekday;

  /// Short, ASCII-only label for the UI, e.g. `Mon 01 Dec 2026`.
  String get label =>
      '${_weekdayNames[weekday - 1]} '
      '${day.toString().padLeft(2, '0')} ${_monthNames[month - 1]} $year';

  Day addDays(int n) => Day.fromDateTime(asDateTime.add(Duration(days: n)));

  /// Whole days from this day to [other]; negative when [other] is earlier.
  int daysUntil(Day other) =>
      other.asDateTime.difference(asDateTime).inDays.round();

  @override
  int compareTo(Day other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  bool operator <(Day other) => compareTo(other) < 0;
  bool operator <=(Day other) => compareTo(other) <= 0;
  bool operator >(Day other) => compareTo(other) > 0;
  bool operator >=(Day other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is Day &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => iso;
}

const List<String> _weekdayNames = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _monthNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// An inclusive run of calendar days, used for a payout week.
///
/// The week is not assumed to start on any particular day: sites pay Monday to
/// Sunday, Thursday to Wednesday, or on a fortnight, and that is the
/// supervisor's call, not this tool's.
class DayRange {
  const DayRange(this.start, this.end);

  /// [length] days beginning on [start]; 7 gives an ordinary payout week.
  factory DayRange.lengthFrom(Day start, int length) =>
      DayRange(start, start.addDays(length - 1));

  final Day start;
  final Day end;

  bool contains(Day d) => d >= start && d <= end;

  int get lengthInDays => start.daysUntil(end) + 1;

  List<Day> get days =>
      List<Day>.generate(lengthInDays, (i) => start.addDays(i));

  String get label => '${start.label} to ${end.label}';

  @override
  bool operator ==(Object other) =>
      other is DayRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '${start.iso}..${end.iso}';
}
