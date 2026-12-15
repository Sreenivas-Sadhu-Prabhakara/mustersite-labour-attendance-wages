/// Shared fixtures. Not a test file: `flutter test` only runs `*_test.dart`.
library;

import 'package:mustersite/domain/day.dart';
import 'package:mustersite/domain/muster.dart';
import 'package:mustersite/domain/rates.dart';

/// A local wall-clock instant, so the recording-time rules are deterministic.
DateTime at(int y, int m, int d, int hour, [int minute = 0]) =>
    DateTime(y, m, d, hour, minute);

/// A confirmed mason rate of 625.00 a day with 100.00 an hour overtime.
/// The figures are invented for the test and mean nothing outside it.
const RateSnapshot masonRate = RateSnapshot(
  skillLabel: 'mason',
  dailyRateMinor: 62500,
  overtimeHourMinor: 10000,
  effectiveFrom: '2026-11-01',
  notificationRef: 'entered by site office',
  confirmed: true,
);

/// The same rate, not yet confirmed against a notification.
const RateSnapshot masonRateUnverified = RateSnapshot(
  skillLabel: 'mason',
  dailyRateMinor: 62500,
  overtimeHourMinor: 10000,
  effectiveFrom: '2026-11-01',
  notificationRef: '',
  confirmed: false,
);

/// A confirmed rate with no overtime rate entered.
const RateSnapshot helperRateNoOt = RateSnapshot(
  skillLabel: 'helper',
  dailyRateMinor: 48000,
  overtimeHourMinor: null,
  effectiveFrom: '2026-11-01',
  notificationRef: 'entered by site office',
  confirmed: true,
);

/// No rate card covered the worker's skill label on the day.
const RateSnapshot noRate = RateSnapshot.none(skillLabel: 'bar bender');

MusterRegister emptyRegister() =>
    const MusterRegister(bookId: 'bTEST01', entries: <MusterEntry>[]);

/// Appends one entry and returns the register, failing the fixture loudly if
/// the register refused it.
MusterRegister add(
  MusterRegister r, {
  required DateTime now,
  required Day workDate,
  required String workerId,
  required String workerName,
  required DayStatus status,
  RateSnapshot rate = masonRate,
  String gangId = 'g1',
  String gangName = 'Gang A',
  int overtimeMinutes = 0,
  String note = '',
}) {
  final out = r.record(
    now: now,
    workDate: workDate,
    workerId: workerId,
    workerName: workerName,
    workerCode: '',
    gangId: gangId,
    gangName: gangName,
    status: status,
    rate: rate,
    overtimeMinutes: overtimeMinutes,
    note: note,
  );
  if (!out.accepted) throw StateError('fixture refused: ${out.message}');
  return out.register;
}

/// Five entries over one week: full, full, half, absent, and a second worker.
MusterRegister weekRegister() {
  var r = emptyRegister();
  r = add(
    r,
    now: at(2026, 11, 30, 18),
    workDate: const Day(2026, 11, 30),
    workerId: 'w1',
    workerName: 'Ramu',
    status: DayStatus.fullDay,
  );
  r = add(
    r,
    now: at(2026, 12, 1, 18),
    workDate: const Day(2026, 12, 1),
    workerId: 'w1',
    workerName: 'Ramu',
    status: DayStatus.fullDay,
  );
  r = add(
    r,
    now: at(2026, 12, 2, 18),
    workDate: const Day(2026, 12, 2),
    workerId: 'w1',
    workerName: 'Ramu',
    status: DayStatus.halfDay,
  );
  r = add(
    r,
    now: at(2026, 12, 3, 18),
    workDate: const Day(2026, 12, 3),
    workerId: 'w1',
    workerName: 'Ramu',
    status: DayStatus.absent,
  );
  r = add(
    r,
    now: at(2026, 12, 3, 18),
    workDate: const Day(2026, 12, 3),
    workerId: 'w2',
    workerName: 'Sita',
    status: DayStatus.fullDay,
    rate: helperRateNoOt,
  );
  return r;
}
