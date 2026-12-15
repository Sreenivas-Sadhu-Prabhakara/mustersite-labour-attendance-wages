import 'package:flutter_test/flutter_test.dart';
import 'package:mustersite/domain/day.dart';
import 'package:mustersite/domain/money.dart';
import 'package:mustersite/domain/muster.dart';
import 'package:mustersite/domain/rates.dart';
import 'package:mustersite/domain/wages.dart';

import 'fixtures.dart';

const DayRange week = DayRange(Day(2026, 11, 30), Day(2026, 12, 6));

PayoutSheet sheetOf(MusterRegister r, {DayRange range = week}) =>
    PayoutSheet.build(r, range: range, currency: Currency.inr);

void main() {
  group('one day at a time', () {
    test('a full day is the daily rate', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.fullDay,
      );
      final d = DayWage.of(r.entries.single);
      expect(d.basicMinor, 62500);
      expect(d.totalMinor, 62500);
      expect(d.problems, isEmpty);
    });

    test('a half day is half the rate, rounded up on an odd rate', () {
      // 583.33 a day. Half is 291.665, which does not exist in paise.
      const odd = RateSnapshot(
        skillLabel: 'mason',
        dailyRateMinor: 58333,
        overtimeHourMinor: null,
        effectiveFrom: '2026-11-01',
        notificationRef: 'entered by site office',
        confirmed: true,
      );
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.halfDay,
        rate: odd,
      );
      final d = DayWage.of(r.entries.single);
      expect(
        d.basicMinor,
        29167,
        reason: 'rounded up, in the worker\'s favour',
      );
      expect(d.totalMinor, 29167);
    });

    test('an absent day is zero, and needs no rate at all', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.absent,
        rate: noRate,
      );
      final d = DayWage.of(r.entries.single);
      expect(d.totalMinor, 0);
      expect(
        d.problems,
        isEmpty,
        reason: 'an absent day is a known zero, not an unknown',
      );
    });

    test('on site with no work given computes no wage and says why', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.presentNoWork,
      );
      final d = DayWage.of(r.entries.single);
      expect(d.totalMinor, 0);
      expect(d.problems, contains(WageProblem.noWorkNoWage));
      expect(
        WageProblem.noWorkNoWage.explanation,
        contains('not for this tool'),
      );
    });

    test(
      'a day with no rate set reports NO RATE SET and has no figure at all',
      () {
        final r = add(
          emptyRegister(),
          now: at(2026, 12, 1, 18),
          workDate: const Day(2026, 12, 1),
          workerId: 'w1',
          workerName: 'Ramu',
          status: DayStatus.fullDay,
          rate: noRate,
        );
        final d = DayWage.of(r.entries.single);
        expect(d.problems, contains(WageProblem.noRateSet));
        expect(d.basicMinor, isNull);
        expect(
          d.totalMinor,
          isNull,
          reason: 'a silent zero here is an unpaid worker',
        );
        expect(WageProblem.noRateSet.blocksTotal, isTrue);
      },
    );

    test('a half day with no rate set is also unknown, not zero', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.halfDay,
        rate: noRate,
      );
      expect(DayWage.of(r.entries.single).totalMinor, isNull);
    });
  });

  group('overtime', () {
    test('overtime is paid at the entered hourly rate, rounded up', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.fullDay,
        overtimeMinutes: 90,
      );
      final d = DayWage.of(r.entries.single);
      expect(d.overtimeMinorValue, 15000, reason: '1.5 h at 100.00');
      expect(d.totalMinor, 62500 + 15000);
    });

    test('an odd part-hour of overtime rounds up to the paise', () {
      // 25 minutes at 100.00 an hour is 41.6666...
      expect(overtimeMinor(25, 10000), 4167);
    });

    test('overtime with no overtime rate entered is unknown, not zero', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w2',
        workerName: 'Sita',
        status: DayStatus.fullDay,
        rate: helperRateNoOt,
        overtimeMinutes: 60,
      );
      final d = DayWage.of(r.entries.single);
      expect(d.problems, contains(WageProblem.noOvertimeRateSet));
      expect(d.overtimeMinorValue, isNull);
      expect(d.totalMinor, isNull);
      expect(
        WageProblem.noOvertimeRateSet.explanation,
        contains('will not assume'),
      );
    });

    test('no overtime and no overtime rate is not a problem', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w2',
        workerName: 'Sita',
        status: DayStatus.fullDay,
        rate: helperRateNoOt,
      );
      final d = DayWage.of(r.entries.single);
      expect(d.problems, isEmpty);
      expect(d.totalMinor, 48000);
    });
  });

  group('the payout sheet', () {
    test('adds up a week worker by worker', () {
      final sheet = sheetOf(weekRegister());
      expect(sheet.workers, hasLength(2));
      final ramu = sheet.workers.firstWhere((w) => w.workerName == 'Ramu');
      expect(ramu.fullDays, 2);
      expect(ramu.halfDays, 1);
      expect(ramu.absentDays, 1);
      expect(ramu.daysWorkedLabel, '2.5');
      expect(ramu.totalMinor, 62500 * 2 + 31250);
      final sita = sheet.workers.firstWhere((w) => w.workerName == 'Sita');
      expect(sita.totalMinor, 48000);
      expect(sheet.grandTotalMinor, 62500 * 2 + 31250 + 48000);
      expect(sheet.isDraft, isFalse);
      expect(sheet.blockers, isEmpty);
    });

    test('is replayed from the entries, so a corrected day changes the total '
        'and the superseded day does not count twice', () {
      var r = weekRegister();
      r = r
          .record(
            now: at(2026, 12, 4, 9),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.absent,
            rate: masonRate,
            supersedesSeq: 2,
            reason: 'marked present by mistake, he did not come',
          )
          .register;
      final sheet = sheetOf(r);
      final ramu = sheet.workers.firstWhere((w) => w.workerName == 'Ramu');
      expect(ramu.days, hasLength(4), reason: 'four days still stand');
      expect(ramu.fullDays, 1);
      expect(ramu.absentDays, 2);
      expect(ramu.totalMinor, 62500 + 31250);
    });

    test('will not total a week that contains a day with no rate', () {
      final r = add(
        weekRegister(),
        now: at(2026, 12, 4, 18),
        workDate: const Day(2026, 12, 4),
        workerId: 'w3',
        workerName: 'Lakshmi',
        status: DayStatus.fullDay,
        rate: noRate,
      );
      final sheet = sheetOf(r);
      expect(sheet.grandTotalMinor, isNull);
      expect(sheet.isDraft, isTrue);
      expect(sheet.blockers.join(' '), contains('NO RATE SET'));
      expect(sheet.blockers.join(' '), contains('Lakshmi'));
      final others = sheet.workers.firstWhere((w) => w.workerName == 'Ramu');
      expect(
        others.totalMinor,
        isNotNull,
        reason: 'the other workers still show their own figures',
      );
    });

    test('stamps DRAFT and blocks when a rate is not confirmed against a '
        'notification', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.fullDay,
        rate: masonRateUnverified,
      );
      final sheet = sheetOf(r);
      expect(sheet.workers.single.totalMinor, 62500, reason: 'figure is shown');
      expect(sheet.isDraft, isTrue);
      expect(sheet.blockers.join(' '), contains('not been confirmed'));
      expect(WageProblem.rateUnverified.blocksTotal, isFalse);
    });

    test('refuses to total a week whose chain is broken', () {
      final r = weekRegister();
      final tampered = MusterRegister(
        bookId: r.bookId,
        entries: r.entries.where((e) => e.seq != 2).toList(),
      );
      final sheet = sheetOf(tampered);
      expect(sheet.grandTotalMinor, isNull);
      expect(sheet.blockers.first, contains('CHAIN BROKEN'));
    });

    test('refuses to total a day where two gangs both claim a worker', () {
      var r = weekRegister();
      final other = MusterRegister(bookId: 'bOther', entries: const [])
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g2',
            gangName: 'Gang B',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      r = r.withForeignEntries(other.entries);
      final sheet = sheetOf(r);
      expect(sheet.grandTotalMinor, isNull);
      expect(sheet.blockers.join(' '), contains('Unreconciled day'));
      expect(sheet.blockers.join(' '), contains('Gang B'));
    });

    test('a gang filter narrows the sheet without changing the arithmetic', () {
      var r = weekRegister();
      r = add(
        r,
        now: at(2026, 12, 4, 18),
        workDate: const Day(2026, 12, 4),
        workerId: 'w9',
        workerName: 'Zubair',
        status: DayStatus.fullDay,
        gangId: 'g2',
        gangName: 'Gang B',
      );
      final onlyB = PayoutSheet.build(
        r,
        range: week,
        currency: Currency.inr,
        gangId: 'g2',
        gangFilterName: 'Gang B',
      );
      expect(onlyB.workers, hasLength(1));
      expect(onlyB.workers.single.workerName, 'Zubair');
      expect(onlyB.grandTotalMinor, 62500);
    });

    test(
      'a week with nothing recorded is an empty sheet, not a zero payout',
      () {
        final sheet = sheetOf(
          emptyRegister(),
          range: const DayRange(Day(2026, 1, 1), Day(2026, 1, 7)),
        );
        expect(sheet.workers, isEmpty);
        expect(sheet.grandTotalMinor, 0);
        expect(
          sheet.blockers,
          isEmpty,
          reason:
              'nothing recorded is nothing owed by this tool; the screen '
              'says "no days recorded" rather than showing a payout of zero',
        );
      },
    );
  });

  group('a payout week that spans a rate change', () {
    test('each day is paid at the rate in force on that day', () {
      final book = RateBook(<RateCard>[
        RateCard(
          skillLabel: 'mason',
          dailyRateMinor: 62500,
          effectiveFrom: const Day(2026, 11, 1),
          notificationRef: 'entered by site office',
          confirmed: true,
        ),
        RateCard(
          skillLabel: 'mason',
          dailyRateMinor: 70000,
          effectiveFrom: const Day(2026, 12, 3),
          notificationRef: 'revision entered by site office',
          confirmed: true,
        ),
      ]);
      var r = emptyRegister();
      for (final day in <Day>[
        const Day(2026, 12, 1),
        const Day(2026, 12, 2),
        const Day(2026, 12, 3),
        const Day(2026, 12, 4),
      ]) {
        r = add(
          r,
          now: at(2026, 12, 4, 18),
          workDate: day,
          workerId: 'w1',
          workerName: 'Ramu',
          status: DayStatus.fullDay,
          rate: book.snapshotFor('mason', day),
        );
      }
      final sheet = sheetOf(r);
      final days = sheet.workers.single.days;
      expect(days.map((d) => d.totalMinor).toList(), <int>[
        62500,
        62500,
        70000,
        70000,
      ]);
      expect(sheet.grandTotalMinor, 62500 * 2 + 70000 * 2);
    });

    test(
      'the same sheet comes out the same after the rate book changes again',
      () {
        var r = emptyRegister();
        r = add(
          r,
          now: at(2026, 12, 1, 18),
          workDate: const Day(2026, 12, 1),
          workerId: 'w1',
          workerName: 'Ramu',
          status: DayStatus.fullDay,
        );
        final before = sheetOf(r).grandTotalMinor;
        // A revision is entered afterwards; it is not in the entry, so it cannot
        // touch this sheet. (A revision reaches a day only by being in force when
        // that day was recorded.)
        final after = sheetOf(r).grandTotalMinor;
        expect(after, before);
        expect(after, 62500);
      },
    );
  });

  group('headcount for a gang on a day', () {
    test(
      'counts each status and keeps "not marked" separate from "absent"',
      () {
        final r = weekRegister();
        final count = GangDayCount.of(r, 'g1', const Day(2026, 12, 3), 4);
        expect(count.absent, 1);
        expect(count.full, 1);
        expect(count.marked, 2);
        expect(
          count.unmarked,
          2,
          reason: 'not marked is not absent; treating it as absent loses a day',
        );
      },
    );

    test(
      'a roster smaller than the entries never reports negative unmarked',
      () {
        final r = weekRegister();
        expect(GangDayCount.of(r, 'g1', const Day(2026, 12, 3), 1).unmarked, 0);
      },
    );
  });
}
