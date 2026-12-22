import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mustersite/domain/day.dart';
import 'package:mustersite/domain/disclosures.dart';
import 'package:mustersite/domain/export.dart';
import 'package:mustersite/domain/money.dart';
import 'package:mustersite/domain/muster.dart';
import 'package:mustersite/domain/wages.dart';

import 'fixtures.dart';

const DayRange week = DayRange(Day(2026, 11, 30), Day(2026, 12, 6));

void main() {
  group('the muster roll', () {
    test(
      'heads every file with the layout disclosure and the chain result',
      () {
        final csv = musterRollCsv(weekRegister(), week, Currency.inr);
        expect(csv, contains(kLayoutDisclosure.split('.').first));
        expect(csv, contains('Chain intact'));
        expect(csv, contains('this tool'));
      },
    );

    test('has the recording time and the work date as separate columns', () {
      expect(musterRollColumns, contains('recorded_at_utc'));
      expect(musterRollColumns, contains('work_date'));
      expect(musterRollColumns, contains('late_entry'));
      final csv = musterRollCsv(weekRegister(), week, Currency.inr);
      expect(csv, contains('2026-12-02'));
    });

    test('keeps a superseded entry in the file, marked', () {
      var r = weekRegister();
      r = r
          .record(
            now: at(2026, 12, 4, 9),
            workDate: const Day(2026, 12, 2),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
            supersedesSeq: 3,
            reason: 'he worked the full day, marked half by mistake',
          )
          .register;
      final csv = musterRollCsv(r, week, Currency.inr);
      expect(csv, contains('SUPERSEDED'));
      expect(csv, contains('marked half by mistake'));
      expect(
        'Half day'.allMatches(csv).length,
        1,
        reason: 'the superseded half day is still in the roll',
      );
    });

    test('a day with no rate says NO RATE SET, never 0.00', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.fullDay,
        rate: noRate,
      );
      final csv = musterRollCsv(r, week, Currency.inr);
      expect(csv, contains('NO RATE SET'));
      expect(csv, isNot(contains(',0.00,')));
    });

    test('an unconfirmed rate is marked UNVERIFIED in the file itself', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.fullDay,
        rate: masonRateUnverified,
      );
      expect(musterRollCsv(r, week, Currency.inr), contains('UNVERIFIED'));
    });

    test('a name with a comma in it does not break the CSV', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Rao, Ramu',
        status: DayStatus.fullDay,
      );
      expect(musterRollCsv(r, week, Currency.inr), contains('"Rao, Ramu"'));
    });
  });

  group('the wage register', () {
    test('shows a figure for every day and a worker total', () {
      final sheet = PayoutSheet.build(
        weekRegister(),
        range: week,
        currency: Currency.inr,
      );
      final csv = wageRegisterCsv(sheet);
      expect(csv, contains('worker_total'));
      expect(csv, contains('sheet_total'));
      expect(csv, contains('625.00'));
      expect(csv, contains('312.50'), reason: 'the half day');
      expect(csv, contains('amounts are in INR'));
      expect(csv, isNot(contains('DRAFT')));
    });

    test('a blocked sheet is stamped DRAFT with its reasons in the file', () {
      final r = add(
        weekRegister(),
        now: at(2026, 12, 4, 18),
        workDate: const Day(2026, 12, 4),
        workerId: 'w3',
        workerName: 'Lakshmi',
        status: DayStatus.fullDay,
        rate: noRate,
      );
      final sheet = PayoutSheet.build(r, range: week, currency: Currency.inr);
      final csv = wageRegisterCsv(sheet);
      expect(csv, contains('DRAFT, NOT FOR PAYMENT'));
      expect(csv, contains('NO RATE SET'));
      expect(csv, contains('NOT COMPUTED'));
      expect(
        csv,
        isNot(
          contains(
            'sheet_total,whole site,,,2026-11-30..2026-12-06,'
            '4 workers,,,,,0.00',
          ),
        ),
      );
    });
  });

  group('the payout sheet text', () {
    test('names the period, the chain result and the layout disclosure', () {
      final sheet = PayoutSheet.build(
        weekRegister(),
        range: week,
        currency: Currency.inr,
      );
      final text = payoutSheetText(sheet, siteName: 'Tower B');
      expect(text, contains('Tower B'));
      expect(text, contains('Mon 30 Nov 2026 to Sun 06 Dec 2026'));
      expect(text, contains('Chain intact'));
      expect(text, contains(kLayoutDisclosure.split('.').first));
      expect(text, contains(kPhotoEvidence.split('.').first));
      expect(text, contains('SHEET TOTAL: INR 2,042.50'));
    });

    test('names the law in force on the days it covers', () {
      String textFor(Day start, Day end) => payoutSheetText(
        PayoutSheet.build(
          weekRegister(),
          range: DayRange(start, end),
          currency: Currency.inr,
        ),
      );
      const oldAct = 'Minimum Wages Act, 1948';
      const code = 'Code on Wages, 2019';

      final before = textFor(const Day(2025, 11, 14), const Day(2025, 11, 20));
      expect(before, contains(oldAct));
      expect(before, isNot(contains(code)));

      final after = textFor(const Day(2025, 11, 21), const Day(2025, 11, 27));
      expect(after, contains(code));
      expect(after, isNot(contains(oldAct)));

      final across = textFor(const Day(2025, 11, 20), const Day(2025, 11, 21));
      expect(across, contains(code));
      expect(across, contains(oldAct));

      expect(kStatutoryNote, allOf(contains(code), contains(oldAct)));
      expect(after, contains('a State with no new rules yet keeps its old'));
      expect(after, isNot(contains('Philippines')));
    });

    test('a sheet in pesos names Philippine law and no Indian law', () {
      final text = payoutSheetText(
        PayoutSheet.build(
          weekRegister(),
          range: const DayRange(Day(2026, 11, 30), Day(2026, 12, 6)),
          currency: Currency.php,
        ),
      );
      expect(text, contains('Labor Code'));
      expect(text, isNot(contains('India')));
    });

    test('says NOT COMPUTED and why, rather than a total', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.fullDay,
        rate: noRate,
      );
      final text = payoutSheetText(
        PayoutSheet.build(r, range: week, currency: Currency.inr),
      );
      expect(text, contains('DRAFT'));
      expect(text, contains('NOT COMPUTED'));
      expect(text, contains('NO RATE SET'));
    });

    test('is ASCII only, so it prints and pastes anywhere', () {
      final text = payoutSheetText(
        PayoutSheet.build(weekRegister(), range: week, currency: Currency.inr),
      );
      expect(text.runes.every((r) => r < 128), isTrue);
    });
  });

  group('prepared messages', () {
    test('a day message carries the counts and says what it is not', () {
      final count = GangDayCount.of(
        weekRegister(),
        'g1',
        const Day(2026, 12, 3),
        4,
      );
      final msg = preparedDayMessage(
        gangName: 'Gang A',
        day: const Day(2026, 12, 3),
        count: count,
        siteName: 'Tower B',
      );
      expect(msg, contains('Gang A'));
      expect(msg, contains('Absent: 1'));
      expect(msg, contains('NOT YET MARKED: 2'));
      expect(msg, contains('Not an official muster roll extract'));
      expect(msg.runes.every((r) => r < 128), isTrue);
    });

    test('a worker payout message shows the missing figure and why', () {
      final r = add(
        emptyRegister(),
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        status: DayStatus.fullDay,
        rate: noRate,
      );
      final sheet = PayoutSheet.build(r, range: week, currency: Currency.inr);
      final msg = preparedPayoutMessage(sheet.workers.single, sheet);
      expect(msg, contains('NO RATE SET'));
      expect(msg, contains('not computed yet'));
    });
  });

  group('the register transfer file', () {
    test('round trips through export and import', () {
      final r = weekRegister();
      final text = exportRegisterJson(
        r,
        now: at(2026, 12, 7, 9),
        currency: Currency.inr,
        siteName: 'Tower B',
      );
      final report = readRegisterJson(text, emptyRegister());
      expect(report.ok, isTrue, reason: report.summary);
      expect(report.entries, hasLength(r.entries.length));
      expect(report.newEntries, r.entries.length);
      expect(report.siteName, 'Tower B');
      expect(report.chain.ok, isTrue);
    });

    test('an import that is already held adds nothing new', () {
      final r = weekRegister();
      final text = exportRegisterJson(
        r,
        now: at(2026, 12, 7, 9),
        currency: Currency.inr,
      );
      final report = readRegisterJson(text, r);
      expect(report.newEntries, 0);
      expect(report.ok, isTrue);
    });

    test('keeps a name with accents or in Devanagari through the file', () {
      const names = <String>['Mu\u00f1oz', '\u0930\u093e\u092e\u0942'];
      var r = emptyRegister();
      for (final n in names) {
        r = add(
          r,
          now: at(2026, 11, 30, 18),
          workDate: const Day(2026, 11, 30),
          workerId: n,
          workerName: n,
          status: DayStatus.fullDay,
        );
      }
      final bytes = exportBytes(
        exportRegisterJson(r, now: at(2026, 12, 1, 9), currency: Currency.php),
      );
      final report = readRegisterJson(utf8.decode(bytes), emptyRegister());
      expect(report.ok, isTrue, reason: report.summary);
      expect(report.entries.map((e) => e.workerName), names);
    });

    test(
      'a tampered transfer file is reported as broken, naming the entry',
      () {
        final r = weekRegister();
        final text = exportRegisterJson(
          r,
          now: at(2026, 12, 7, 9),
          currency: Currency.inr,
        ).replaceFirst('"status": "half"', '"status": "full"');
        final report = readRegisterJson(text, emptyRegister());
        expect(report.ok, isFalse);
        expect(report.chain.ok, isFalse);
        expect(report.summary, contains('CHAIN BROKEN'));
        expect(report.summary, contains('entry 3'));
      },
    );

    test('a file that is not JSON is refused loudly', () {
      final report = readRegisterJson('not json at all', emptyRegister());
      expect(report.ok, isFalse);
      expect(report.error, contains('not valid JSON'));
      expect(report.entries, isEmpty);
      expect(report.summary, startsWith('Could not read this file'));
    });

    test('a file from another tool, or another layout version, is refused', () {
      final report = readRegisterJson(
        '{"format":"something.else.v9","bookId":"b1","entries":[]}',
        emptyRegister(),
      );
      expect(report.ok, isFalse);
      expect(report.error, contains('Refusing to'));
    });

    test('a file with unreadable entries is refused, not partly imported', () {
      final report = readRegisterJson(
        '{"format":"$registerFormat","bookId":"b1","entries":[{"nope":1}]}',
        emptyRegister(),
      );
      expect(report.unreadable, 1);
      expect(report.ok, isFalse);
      expect(report.summary, contains('could NOT be read'));
    });

    test('the file says plainly that an export is not a sync', () {
      final text = exportRegisterJson(
        weekRegister(),
        now: at(2026, 12, 7, 9),
        currency: Currency.inr,
      );
      expect(text, contains('does not sync'));
    });
  });

  group('export file names', () {
    test('carry the period and never a worker name or number', () {
      final name = exportFileName('muster-roll', week, 'csv');
      expect(name, 'muster-roll-2026-11-30-to-2026-12-06.csv');
      expect(name.toLowerCase(), isNot(contains('ramu')));
    });

    test('an export record hashes what was handed over', () {
      final record = ExportRecord.of(
        kind: 'muster-roll',
        fileName: 'muster-roll-2026-11-30-to-2026-12-06.csv',
        now: at(2026, 12, 7, 9),
        content: 'a,b,c\n',
        entryCount: 5,
      );
      expect(record.sha256, hasLength(64));
      expect(record.entryCount, 5);
      final back = ExportRecord.fromJson(record.toJson())!;
      expect(back.sha256, record.sha256);
      expect(back.fileName, record.fileName);
    });
  });
}
