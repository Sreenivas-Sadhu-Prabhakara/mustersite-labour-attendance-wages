/// Wages, replayed from the register.
///
/// Nothing in this file reads a stored total, because there is no stored total.
/// A payout sheet is built by walking the standing entries for the days asked
/// for and working each one out from the rate snapshot the entry carries. That
/// is what makes a rate revision safe: the new rate applies to the days marked
/// after it, and last month's sheet comes out exactly as it did last month.
///
/// Three things this file refuses to do:
///
///  * turn a missing rate into zero wages. A day with no rate set reports "no
///    rate set" and the sheet will not total. A silent 0.00 there is an unpaid
///    worker.
///  * total a sheet built on rates the operator has not confirmed against a
///    notification. The figures are shown, stamped DRAFT, and cannot be marked
///    paid.
///  * quietly pick a side when a worker stands in two gangs on one day. The
///    day is reported as unreconciled and the sheet will not total.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'day.dart';
import 'money.dart';
import 'muster.dart';

/// Something the operator has to see about a day's wage.
enum WageProblem {
  /// No rate card covered this worker's skill label on this work date.
  noRateSet(
    'NO RATE SET',
    'No rate was in force for this skill label on this day. Enter the rate '
        'from the current notification, with the date it takes effect, and '
        'record the day again.',
    blocksTotal: true,
  ),

  /// Overtime was recorded but the rate card carries no overtime rate.
  noOvertimeRateSet(
    'NO OVERTIME RATE SET',
    'Overtime minutes were recorded but no overtime rate per hour was entered '
        'for this skill label. The overtime premium is set by law and by '
        'contract; this tool will not assume one.',
    blocksTotal: true,
  ),

  /// The rate used has not been confirmed against a notification.
  rateUnverified(
    'RATE UNVERIFIED',
    'The rate used for this day has not been confirmed against a current '
        'notification. The figure is a draft.',
    blocksTotal: false,
  ),

  /// On site, no work given.
  noWorkNoWage(
    'NO WORK GIVEN',
    'The worker reported and was given no work. This tool computes no wage '
        'for the day. Whether an idle-time payment is due is a question for '
        'your contract and the applicable rules, not for this tool.',
    blocksTotal: false,
  );

  const WageProblem(this.tag, this.explanation, {required this.blocksTotal});

  /// Short ASCII tag shown in a cell or a sheet.
  final String tag;

  /// What the supervisor should do about it.
  final String explanation;

  /// True when the wage cannot be computed at all, so no total exists.
  final bool blocksTotal;
}

/// One worker, one day, worked out from the entry that stands for it.
class DayWage {
  const DayWage({
    required this.entry,
    required this.basicMinor,
    required this.overtimeMinorValue,
    required this.totalMinor,
    required this.problems,
  });

  final MusterEntry entry;

  /// The day's basic wage, or null when it cannot be computed.
  final int? basicMinor;

  /// The day's overtime, or null when it cannot be computed.
  final int? overtimeMinorValue;

  /// basic + overtime, or null when either is unknown.
  final int? totalMinor;

  final List<WageProblem> problems;

  Day get workDate => entry.workDate;

  bool get hasFigure => totalMinor != null;

  bool get isDraft => problems.contains(WageProblem.rateUnverified);

  /// Works out one day from the entry alone. No rate book is consulted: the
  /// rate came with the entry.
  factory DayWage.of(MusterEntry entry) {
    final problems = <WageProblem>[];
    final rate = entry.rate;

    if (rate.hasRate && !rate.confirmed) {
      problems.add(WageProblem.rateUnverified);
    }

    int? basic;
    switch (entry.status) {
      case DayStatus.absent:
        basic = 0;
      case DayStatus.presentNoWork:
        basic = 0;
        problems.add(WageProblem.noWorkNoWage);
      case DayStatus.fullDay:
        basic = rate.dailyRateMinor;
        if (basic == null) problems.add(WageProblem.noRateSet);
      case DayStatus.halfDay:
        final full = rate.dailyRateMinor;
        if (full == null) {
          problems.add(WageProblem.noRateSet);
        } else {
          basic = halfDayMinor(full);
        }
    }

    int? overtime = 0;
    if (entry.overtimeMinutes > 0) {
      final hourly = rate.overtimeHourMinor;
      if (hourly == null) {
        overtime = null;
        problems.add(WageProblem.noOvertimeRateSet);
      } else {
        overtime = overtimeMinor(entry.overtimeMinutes, hourly);
      }
    }

    final total = (basic == null || overtime == null) ? null : basic + overtime;
    return DayWage(
      entry: entry,
      basicMinor: basic,
      overtimeMinorValue: overtime,
      totalMinor: total,
      problems: problems,
    );
  }
}

/// Every day of the period for one worker, and what it comes to.
class WorkerPayout {
  const WorkerPayout({
    required this.workerId,
    required this.workerName,
    required this.workerCode,
    required this.skillLabel,
    required this.days,
    required this.totalMinor,
  });

  final String workerId;

  /// The name as the latest entry in the period recorded it.
  final String workerName;
  final String workerCode;

  /// The skill label the entries in this period used; `(mixed)` if it changed.
  final String skillLabel;

  final List<DayWage> days;

  /// The period total, or null when any day in it has no figure.
  final int? totalMinor;

  int get fullDays =>
      days.where((d) => d.entry.status == DayStatus.fullDay).length;
  int get halfDays =>
      days.where((d) => d.entry.status == DayStatus.halfDay).length;
  int get absentDays =>
      days.where((d) => d.entry.status == DayStatus.absent).length;
  int get noWorkDays =>
      days.where((d) => d.entry.status == DayStatus.presentNoWork).length;
  int get overtimeMinutes =>
      days.fold(0, (sum, d) => sum + d.entry.overtimeMinutes);

  /// Days worked, counting a half day as a half: `2.5` prints as `2.5`.
  String get daysWorkedLabel {
    final halves = fullDays * 2 + halfDays;
    return halves.isEven ? '${halves ~/ 2}' : '${halves ~/ 2}.5';
  }

  Set<WageProblem> get problems => <WageProblem>{
    for (final d in days) ...d.problems,
  };

  bool get isDraft => problems.contains(WageProblem.rateUnverified);

  bool get hasBlocker => problems.any((p) => p.blocksTotal);
}

/// A payout sheet for a period: what every worker is owed, or why it cannot be
/// said yet.
class PayoutSheet {
  const PayoutSheet({
    required this.range,
    required this.currency,
    required this.workers,
    required this.grandTotalMinor,
    required this.chain,
    required this.clashes,
    required this.gangFilterName,
  });

  final DayRange range;
  final Currency currency;
  final List<WorkerPayout> workers;

  /// The sheet total, or null when any worker has no figure, or when the chain
  /// is broken, or when a day is unreconciled.
  final int? grandTotalMinor;

  final ChainCheck chain;
  final List<GangClash> clashes;

  /// Empty for the whole site, otherwise the gang the sheet was filtered to.
  final String gangFilterName;

  /// True when figures exist but must not be paid against yet.
  bool get isDraft =>
      grandTotalMinor == null || workers.any((w) => w.isDraft) || !chain.ok;

  /// Why this sheet cannot be marked paid. Empty means it can.
  List<String> get blockers {
    final out = <String>[];
    if (!chain.ok) out.add(chain.summary);
    for (final c in clashes) {
      if (range.contains(c.first.workDate)) {
        out.add('Unreconciled day: ${c.summary}');
      }
    }
    for (final w in workers) {
      for (final p in w.problems.where((p) => p.blocksTotal)) {
        out.add('${w.workerName}: ${p.tag}. ${p.explanation}');
      }
    }
    final unverified = workers.where((w) => w.isDraft).length;
    if (unverified > 0) {
      out.add(
        '$unverified of ${workers.length} workers are costed at rates that '
        'have not been confirmed against a current notification. Confirm each '
        'rate on the Rates screen before paying against this sheet.',
      );
    }
    return out;
  }

  int get daysInPeriod => range.lengthInDays;

  /// Builds the sheet by replaying the register. Pass [gangId] to limit it to
  /// one gang; the workers are still listed one line each.
  factory PayoutSheet.build(
    MusterRegister register, {
    required DayRange range,
    required Currency currency,
    String gangId = '',
    String gangFilterName = '',
  }) {
    final entries =
        register
            .standingInRange(range)
            .where((e) => gangId.isEmpty || e.gangId == gangId)
            .toList()
          ..sort((a, b) {
            final byName = a.workerName.toLowerCase().compareTo(
              b.workerName.toLowerCase(),
            );
            if (byName != 0) return byName;
            return a.workDate.compareTo(b.workDate);
          });

    final byWorker = <String, List<MusterEntry>>{};
    final order = <String>[];
    for (final e in entries) {
      final list = byWorker.putIfAbsent(e.workerId, () {
        order.add(e.workerId);
        return <MusterEntry>[];
      });
      list.add(e);
    }

    final payouts = <WorkerPayout>[];
    for (final id in order) {
      final own = byWorker[id]!
        ..sort((a, b) => a.workDate.compareTo(b.workDate));
      final days = own.map(DayWage.of).toList(growable: false);
      int? total = 0;
      for (final d in days) {
        if (d.totalMinor == null) {
          total = null;
          break;
        }
        total = total! + d.totalMinor!;
      }
      final labels = own.map((e) => e.rate.skillLabel).toSet();
      payouts.add(
        WorkerPayout(
          workerId: id,
          workerName: own.last.workerName,
          workerCode: own.last.workerCode,
          skillLabel: labels.length == 1 ? labels.first : '(mixed)',
          days: days,
          totalMinor: total,
        ),
      );
    }

    final chain = register.verify();
    final clashes = findGangClashes(
      register,
    ).where((c) => range.contains(c.first.workDate)).toList(growable: false);

    int? grand = 0;
    for (final p in payouts) {
      if (p.totalMinor == null) {
        grand = null;
        break;
      }
      grand = grand! + p.totalMinor!;
    }
    if (!chain.ok || clashes.isNotEmpty) grand = null;

    return PayoutSheet(
      range: range,
      currency: currency,
      workers: payouts,
      grandTotalMinor: grand,
      chain: chain,
      clashes: clashes,
      gangFilterName: gangFilterName,
    );
  }
}

/// A day-by-day headcount for one gang, for the home screen.
class GangDayCount {
  const GangDayCount({
    required this.gangId,
    required this.full,
    required this.half,
    required this.absent,
    required this.noWork,
    required this.unmarked,
  });

  final String gangId;
  final int full;
  final int half;
  final int absent;
  final int noWork;

  /// Workers on the roster for this gang with no entry standing for the day.
  ///
  /// Shown as its own number and never folded into "absent": not marked is not
  /// the same as marked absent, and treating it as absent is how a worker
  /// loses a day.
  final int unmarked;

  int get marked => full + half + absent + noWork;

  static GangDayCount of(
    MusterRegister register,
    String gangId,
    Day day,
    int rosterSize,
  ) {
    final entries = register.standingForGang(gangId, day);
    var full = 0, half = 0, absent = 0, noWork = 0;
    for (final e in entries) {
      switch (e.status) {
        case DayStatus.fullDay:
          full++;
        case DayStatus.halfDay:
          half++;
        case DayStatus.absent:
          absent++;
        case DayStatus.presentNoWork:
          noWork++;
      }
    }
    final unmarked = rosterSize - entries.length;
    return GangDayCount(
      gangId: gangId,
      full: full,
      half: half,
      absent: absent,
      noWork: noWork,
      unmarked: unmarked < 0 ? 0 : unmarked,
    );
  }
}
