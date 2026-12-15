import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mustersite/domain/day.dart';
import 'package:mustersite/domain/muster.dart';
import 'package:mustersite/domain/rates.dart';

import 'fixtures.dart';

void main() {
  group('what the register refuses to write', () {
    test('a work date in the future', () {
      final r = emptyRegister();
      final out = r.record(
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 2),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '14',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.fullDay,
        rate: masonRate,
      );
      expect(out.accepted, isFalse);
      expect(out.refusal, Refusal.futureWorkDate);
      expect(out.message, contains('2026-12-02'));
      expect(out.register.entries, isEmpty);
    });

    test('an entry with no worker name', () {
      final out = emptyRegister().record(
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: '   ',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.fullDay,
        rate: masonRate,
      );
      expect(out.refusal, Refusal.unknownWorkerName);
    });

    test('overtime on a day the worker was absent', () {
      final out = emptyRegister().record(
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.absent,
        rate: masonRate,
        overtimeMinutes: 90,
      );
      expect(out.refusal, Refusal.overtimeWithoutWork);
      expect(out.message, contains('Absent'));
    });

    test('a reason on something that is not a correction', () {
      final out = emptyRegister().record(
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.fullDay,
        rate: masonRate,
        reason: 'because',
      );
      expect(out.refusal, Refusal.reasonWithoutCorrection);
    });

    test('there is no edit and no delete on the register', () {
      // The only two operations that change a register are record() and
      // withForeignEntries(), and both return a new register with entries
      // appended. The original is never touched.
      final api = MusterRegister.empty('b1');
      expect(api.entries, isEmpty);
      final grown = api.record(
        now: at(2026, 12, 1, 18),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.fullDay,
        rate: masonRate,
      );
      expect(grown.register.entries, hasLength(1));
      expect(api.entries, isEmpty, reason: 'the original is untouched');
    });
  });

  group('one worker, one gang, one day', () {
    test('a second entry for the same worker and day in the same gang is '
        'refused and names the first one', () {
      var r = emptyRegister();
      r = r
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      final out = r.record(
        now: at(2026, 12, 1, 19),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.halfDay,
        rate: masonRate,
      );
      expect(out.refusal, Refusal.duplicateDay);
      expect(out.message, contains('Gang A'));
      expect(out.message, contains('entry 1'));
      expect(out.message, contains('correction'));
      expect(out.register.entries, hasLength(1));
    });

    test('a worker put in a second gang on the same day is refused, and the '
        'refusal says a day cannot be drawn in two gangs', () {
      var r = emptyRegister();
      r = r
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      final out = r.record(
        now: at(2026, 12, 1, 19),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g2',
        gangName: 'Gang B',
        status: DayStatus.fullDay,
        rate: masonRate,
      );
      expect(out.refusal, Refusal.duplicateDay);
      expect(out.message, contains('two gangs'));
      expect(out.message, contains('Gang A'));
    });

    test('the same worker on a different day is fine', () {
      var r = emptyRegister();
      for (final day in <Day>[const Day(2026, 12, 1), const Day(2026, 12, 2)]) {
        final out = r.record(
          now: at(2026, 12, 2, 18),
          workDate: day,
          workerId: 'w1',
          workerName: 'Ramu',
          workerCode: '',
          gangId: 'g1',
          gangName: 'Gang A',
          status: DayStatus.fullDay,
          rate: masonRate,
        );
        expect(out.accepted, isTrue, reason: out.message);
        r = out.register;
      }
      expect(r.entries, hasLength(2));
    });

    test('two gangs on one day arriving from two devices are reported as a '
        'clash, not silently merged', () {
      var r = emptyRegister();
      r = r
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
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

      final merged = r.withForeignEntries(other.entries);
      expect(merged.entries, hasLength(2));
      final clashes = findGangClashes(merged);
      expect(clashes, hasLength(1));
      expect(clashes.single.summary, contains('Gang A'));
      expect(clashes.single.summary, contains('Gang B'));
      expect(clashes.single.summary, contains('superseded'));
      expect(
        merged.verify().ok,
        isTrue,
        reason: 'each book keeps its own chain, so both still verify',
      );
    });

    test('importing the same book twice adds nothing', () {
      final r = emptyRegister()
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      expect(r.withForeignEntries(r.entries).entries, hasLength(1));
    });
  });

  group('corrections', () {
    test('a correction supersedes the original, both stay, and the standing '
        'entry is the new one', () {
      var r = emptyRegister();
      r = r
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      final out = r.record(
        now: at(2026, 12, 2, 9),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.halfDay,
        rate: masonRate,
        supersedesSeq: 1,
        reason: 'left at midday, marked full in error',
      );
      expect(out.accepted, isTrue, reason: out.message);
      r = out.register;
      expect(r.entries, hasLength(2), reason: 'nothing is removed');
      expect(r.standing, hasLength(1));
      expect(
        r.standingFor('w1', const Day(2026, 12, 1))!.status,
        DayStatus.halfDay,
      );
      expect(r.isSuperseded(r.entries.first), isTrue);
      expect(r.entries.last.isLateEntry, isTrue);
      expect(r.verify().ok, isTrue);
    });

    test('a correction must carry a reason', () {
      var r = emptyRegister();
      r = r
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      final out = r.record(
        now: at(2026, 12, 2, 9),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.halfDay,
        rate: masonRate,
        supersedesSeq: 1,
      );
      expect(out.refusal, Refusal.correctionNeedsReason);
    });

    test('an entry cannot be superseded twice', () {
      var r = emptyRegister();
      r = r
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      r = r
          .record(
            now: at(2026, 12, 2, 9),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.halfDay,
            rate: masonRate,
            supersedesSeq: 1,
            reason: 'left at midday',
          )
          .register;
      final out = r.record(
        now: at(2026, 12, 2, 10),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.absent,
        rate: masonRate,
        supersedesSeq: 1,
        reason: 'actually absent',
      );
      expect(out.refusal, Refusal.correctionTargetSuperseded);
    });

    test('a correction cannot point at another worker or another day', () {
      var r = emptyRegister();
      r = r
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: masonRate,
          )
          .register;
      final out = r.record(
        now: at(2026, 12, 2, 9),
        workDate: const Day(2026, 12, 1),
        workerId: 'w2',
        workerName: 'Sita',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.halfDay,
        rate: masonRate,
        supersedesSeq: 1,
        reason: 'wrong person marked',
      );
      expect(out.refusal, Refusal.correctionTargetMismatch);
      expect(out.message, contains('Ramu'));
    });

    test('a correction pointing at nothing is refused', () {
      final out = emptyRegister().record(
        now: at(2026, 12, 2, 9),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.halfDay,
        rate: masonRate,
        supersedesSeq: 7,
        reason: 'fixing',
      );
      expect(out.refusal, Refusal.correctionTargetMissing);
    });
  });

  group('recording time and work date are different things', () {
    test('an entry written the next evening is flagged as a late entry and '
        'keeps both dates', () {
      final out = emptyRegister().record(
        now: at(2026, 12, 3, 20),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.fullDay,
        rate: masonRate,
      );
      final e = out.entry!;
      expect(e.workDate, const Day(2026, 12, 1));
      expect(e.recordedDayLocal, const Day(2026, 12, 3));
      expect(e.isLateEntry, isTrue);
    });

    test('an entry written on the day is not a late entry', () {
      final out = emptyRegister().record(
        now: at(2026, 12, 1, 20),
        workDate: const Day(2026, 12, 1),
        workerId: 'w1',
        workerName: 'Ramu',
        workerCode: '',
        gangId: 'g1',
        gangName: 'Gang A',
        status: DayStatus.fullDay,
        rate: masonRate,
      );
      expect(out.entry!.isLateEntry, isFalse);
    });
  });

  group('the hash chain', () {
    test('a fresh chain verifies and each entry links to the one before', () {
      final r = weekRegister();
      final check = r.verify();
      expect(check.ok, isTrue, reason: check.summary);
      expect(check.entriesChecked, r.entries.length);
      final list = r.entriesOfBook(r.bookId);
      expect(list.first.prevHash, '');
      for (var i = 1; i < list.length; i++) {
        expect(list[i].prevHash, list[i - 1].hash);
      }
    });

    test('mutating a stored entry breaks the chain and the check names the '
        'entry it breaks at', () {
      final r = weekRegister();
      final text = jsonEncode(r.toJson());

      // The kind of tampering this is for: someone opens the saved register
      // and turns a half day into a full day.
      final mutated = text.replaceFirst('"status":"half"', '"status":"full"');
      expect(
        mutated,
        isNot(text),
        reason: 'the fixture must contain a half day',
      );

      final reloaded = MusterRegister.fromJson(
        r.bookId,
        jsonDecode(mutated) as List<Object?>,
      );
      final check = reloaded.verify();
      expect(check.ok, isFalse);
      expect(check.seq, 3, reason: 'the half day is the third entry');
      expect(check.bookId, r.bookId);
      expect(check.summary, contains('CHAIN BROKEN'));
      expect(check.summary, contains('entry 3'));
      expect(check.message, contains('altered'));
    });

    test(
      'swapping the photo breaks the chain, because the photo hash is in it',
      () {
        final r = emptyRegister()
            .record(
              now: at(2026, 12, 1, 18),
              workDate: const Day(2026, 12, 1),
              workerId: 'w1',
              workerName: 'Ramu',
              workerCode: '',
              gangId: 'g1',
              gangName: 'Gang A',
              status: DayStatus.fullDay,
              rate: masonRate,
              photoRef: 'p_aaaa.jpg',
              photoSha256: 'aaaa',
              photoKind: PhotoKind.selfie,
            )
            .register;
        final text = jsonEncode(r.toJson()).replaceFirst('"aaaa"', '"bbbb"');
        final reloaded = MusterRegister.fromJson(
          r.bookId,
          jsonDecode(text) as List<Object?>,
        );
        expect(reloaded.verify().ok, isFalse);
      },
    );

    test('removing an entry from the middle is caught', () {
      final r = weekRegister();
      final kept = r.entries.where((e) => e.seq != 2).toList();
      final check = MusterRegister(bookId: r.bookId, entries: kept).verify();
      expect(check.ok, isFalse);
      expect(check.seq, 3);
      expect(check.message, contains('missing or out of order'));
    });

    test('a rate snapshot altered after the fact is caught', () {
      final r = weekRegister();
      final text = jsonEncode(
        r.toJson(),
      ).replaceFirst('"dailyRateMinor":62500', '"dailyRateMinor":50000');
      final reloaded = MusterRegister.fromJson(
        r.bookId,
        jsonDecode(text) as List<Object?>,
      );
      expect(reloaded.verify().ok, isFalse);
    });
  });

  group('storage round trip', () {
    test('an entry survives save and load unchanged, hash and all', () {
      final r = weekRegister();
      final reloaded = MusterRegister.fromJson(
        r.bookId,
        jsonDecode(jsonEncode(r.toJson())) as List<Object?>,
      );
      expect(reloaded.entries, hasLength(r.entries.length));
      expect(reloaded.verify().ok, isTrue);
      for (var i = 0; i < r.entries.length; i++) {
        expect(reloaded.entries[i].hash, r.entries[i].hash);
        expect(reloaded.entries[i].workDate, r.entries[i].workDate);
        expect(
          reloaded.entries[i].rate.dailyRateMinor,
          r.entries[i].rate.dailyRateMinor,
        );
      }
    });

    test('a line the tool cannot read is counted, not skipped silently', () {
      var bad = 0;
      final loaded = MusterRegister.fromJson('b1', <Object?>[
        <String, Object?>{'bookId': 'b1'},
        'not an entry at all',
      ], unreadable: (n) => bad = n);
      expect(loaded.entries, isEmpty);
      expect(bad, 2);
    });

    test(
      'a register file that is not a list is reported, not read as empty',
      () {
        var called = false;
        MusterRegister.fromJson('b1', <String, Object?>{
          'oops': true,
        }, unreadable: (_) => called = true);
        expect(called, isTrue);
      },
    );
  });

  group('rate snapshots on entries', () {
    test('a later rate revision does not reach back into a written entry', () {
      final book = RateBook(<RateCard>[
        RateCard(
          skillLabel: 'mason',
          dailyRateMinor: 62500,
          effectiveFrom: const Day(2026, 11, 1),
          notificationRef: 'entered by site office',
          confirmed: true,
        ),
      ]);
      final r = emptyRegister()
          .record(
            now: at(2026, 12, 1, 18),
            workDate: const Day(2026, 12, 1),
            workerId: 'w1',
            workerName: 'Ramu',
            workerCode: '',
            gangId: 'g1',
            gangName: 'Gang A',
            status: DayStatus.fullDay,
            rate: book.snapshotFor('mason', const Day(2026, 12, 1)),
          )
          .register;
      expect(r.entries.single.rate.dailyRateMinor, 62500);

      // The site enters a revision, effective from a date before the entry.
      final revised = book.withCard(
        RateCard(
          skillLabel: 'mason',
          dailyRateMinor: 70000,
          effectiveFrom: const Day(2026, 11, 15),
          confirmed: true,
        ),
      );
      expect(
        revised.cardFor('mason', const Day(2026, 12, 1))!.dailyRateMinor,
        70000,
      );
      expect(
        r.entries.single.rate.dailyRateMinor,
        62500,
        reason: 'the entry carries the rate it was written with',
      );
      expect(r.verify().ok, isTrue);
    });
  });
}
