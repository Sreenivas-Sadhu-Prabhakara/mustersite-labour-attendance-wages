/// The muster roll: an append-only, hash-chained register of who worked.
///
/// This is the part of the tool that has to behave like a statutory record
/// rather than like a spreadsheet:
///
///  * **Append only.** There is no edit and no delete, in the domain or in the
///    UI. A mistake is fixed by writing a new entry that supersedes the old
///    one, carrying a reason; both stay in the register and both appear in the
///    muster roll, the superseded one visibly marked.
///  * **No back-dating.** The recording instant always comes from the device
///    clock and no form field can set it. The work date is a separate,
///    clearly-labelled field the supervisor asserts; entering it a day or a
///    week later is normal on a site with no signal, so it is allowed and
///    flagged as a late entry rather than hidden. A work date in the future is
///    refused outright.
///  * **Nothing is totalled in storage.** Wages are replayed from the entries
///    every time (see `wages.dart`). There is no stored running total that
///    could drift away from the entries it came from.
///  * **One worker, one gang, one day.** A second entry for a worker on a day
///    already marked is refused, naming the gang and the device that holds the
///    first one. The only way past it is an explicit correction that supersedes
///    the first entry and says why.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'day.dart';
import 'hash_chain.dart';
import 'rates.dart';

/// How a worker's day was marked.
enum DayStatus {
  /// A full day's work.
  fullDay('full', 'Full day'),

  /// Half a day's work.
  halfDay('half', 'Half day'),

  /// Did not come.
  absent('absent', 'Absent'),

  /// Reported, was on site, was given no work (rain, no material, no power).
  ///
  /// Recorded as its own thing because it is neither presence that earns a
  /// day's wage by itself nor absence. Whether an idle-time payment is due is a
  /// matter for the contract or the notification, and this tool does not
  /// decide it: it computes no wage for the day and says so.
  presentNoWork('nowork', 'On site, no work given');

  const DayStatus(this.code, this.label);

  final String code;
  final String label;

  static DayStatus? fromCode(String code) {
    for (final s in DayStatus.values) {
      if (s.code == code) return s;
    }
    return null;
  }
}

/// What kind of photo, if any, was taken at check-in.
enum PhotoKind {
  none('none', 'No photo'),
  selfie('selfie', 'Worker photo'),
  gang('gang', 'Gang photo');

  const PhotoKind(this.code, this.label);

  final String code;
  final String label;

  static PhotoKind fromCode(String? code) {
    for (final k in PhotoKind.values) {
      if (k.code == code) return k;
    }
    return PhotoKind.none;
  }
}

/// One line of the muster roll. Immutable once written.
class MusterEntry {
  const MusterEntry({
    required this.bookId,
    required this.seq,
    required this.recordedAtUtc,
    required this.workDate,
    required this.workerId,
    required this.workerName,
    required this.workerCode,
    required this.gangId,
    required this.gangName,
    required this.status,
    required this.rate,
    this.overtimeMinutes = 0,
    this.photoRef = '',
    this.photoSha256 = '',
    this.photoKind = PhotoKind.none,
    this.supersedesBook = '',
    this.supersedesSeq = 0,
    this.reason = '',
    this.note = '',
    this.prevHash = '',
    this.hash = '',
  });

  /// Which book (one per device) wrote this entry. Part of the identity of the
  /// entry, because two phones on one site keep two chains.
  final String bookId;

  /// Position in this book's chain, from 1.
  final int seq;

  /// When the entry was written, from the device clock, in UTC ISO-8601.
  /// Never settable from a form.
  final String recordedAtUtc;

  /// The day the supervisor says the work happened.
  final Day workDate;

  final String workerId;

  /// The worker's name as it stood when the entry was written. Snapshotted so
  /// that correcting the roster cannot rewrite an old muster roll.
  final String workerName;

  /// The site's own badge or token number at the time, if any.
  final String workerCode;

  final String gangId;
  final String gangName;

  final DayStatus status;

  /// The rate in force for this worker's skill label on [workDate], as it stood
  /// when the entry was written. A later revision of the rate book cannot reach
  /// back into this field, which is the whole reason it is here.
  final RateSnapshot rate;

  /// Overtime worked, in whole minutes. Zero unless the site records overtime.
  final int overtimeMinutes;

  /// File name of the photo in the app's own folder. Carries no worker name or
  /// number: it is `p_<first 16 of the photo hash>.jpg`.
  final String photoRef;

  /// sha256 of the photo bytes, so the photo is covered by the chain too:
  /// swapping the image file breaks verification.
  final String photoSha256;

  final PhotoKind photoKind;

  /// The entry this one corrects, as (book, seq). Zero seq means "not a
  /// correction".
  final String supersedesBook;
  final int supersedesSeq;

  /// Why the correction was made. Required on a correction, refused otherwise.
  final String reason;

  /// A free note from the supervisor, e.g. what work was done.
  final String note;

  final String prevHash;
  final String hash;

  bool get isCorrection => supersedesSeq > 0;

  /// The recording instant as a local calendar day, for the late-entry flag.
  Day get recordedDayLocal {
    final t = DateTime.tryParse(recordedAtUtc);
    return t == null ? workDate : Day.fromDateTime(t.toLocal());
  }

  /// True when the entry was written after the day it is about.
  bool get isLateEntry => recordedDayLocal > workDate;

  /// The fields covered by the hash, in a fixed order. Changing this order
  /// changes every hash, so it is append-only too.
  List<String> get contentFields => <String>[
    bookId,
    '$seq',
    recordedAtUtc,
    workDate.iso,
    workerId,
    workerName,
    workerCode,
    gangId,
    gangName,
    status.code,
    '$overtimeMinutes',
    rate.dailyRateMinor?.toString() ?? '',
    rate.overtimeHourMinor?.toString() ?? '',
    rate.skillLabel,
    rate.effectiveFrom,
    rate.notificationRef,
    rate.confirmed ? '1' : '0',
    photoRef,
    photoSha256,
    photoKind.code,
    supersedesBook,
    '$supersedesSeq',
    reason,
    note,
  ];

  /// The hash this entry should carry, given the previous one.
  String computeHash(String previousHash) =>
      chainHash(prevHash: previousHash, fields: contentFields);

  MusterEntry sealed(String previousHash) {
    final h = computeHash(previousHash);
    return _copy(prevHash: previousHash, hash: h);
  }

  MusterEntry _copy({required String prevHash, required String hash}) =>
      MusterEntry(
        bookId: bookId,
        seq: seq,
        recordedAtUtc: recordedAtUtc,
        workDate: workDate,
        workerId: workerId,
        workerName: workerName,
        workerCode: workerCode,
        gangId: gangId,
        gangName: gangName,
        status: status,
        rate: rate,
        overtimeMinutes: overtimeMinutes,
        photoRef: photoRef,
        photoSha256: photoSha256,
        photoKind: photoKind,
        supersedesBook: supersedesBook,
        supersedesSeq: supersedesSeq,
        reason: reason,
        note: note,
        prevHash: prevHash,
        hash: hash,
      );

  Map<String, Object?> toJson() => <String, Object?>{
    'bookId': bookId,
    'seq': seq,
    'recordedAtUtc': recordedAtUtc,
    'workDate': workDate.iso,
    'workerId': workerId,
    'workerName': workerName,
    'workerCode': workerCode,
    'gangId': gangId,
    'gangName': gangName,
    'status': status.code,
    'overtimeMinutes': overtimeMinutes,
    'rate': rate.toJson(),
    'photoRef': photoRef,
    'photoSha256': photoSha256,
    'photoKind': photoKind.code,
    'supersedesBook': supersedesBook,
    'supersedesSeq': supersedesSeq,
    'reason': reason,
    'note': note,
    'prevHash': prevHash,
    'hash': hash,
  };

  /// Reads a stored entry. Returns null when a required field is missing or
  /// malformed — a register file this tool cannot read is reported as unreadable,
  /// never silently treated as an empty register.
  static MusterEntry? fromJson(Map<String, Object?> json) {
    final bookId = json['bookId'];
    final seq = json['seq'];
    final workDateRaw = json['workDate'];
    final statusRaw = json['status'];
    if (bookId is! String || seq is! int || workDateRaw is! String) return null;
    if (statusRaw is! String) return null;
    final workDate = Day.parse(workDateRaw);
    final status = DayStatus.fromCode(statusRaw);
    if (workDate == null || status == null) return null;
    final rateRaw = json['rate'];
    return MusterEntry(
      bookId: bookId,
      seq: seq,
      recordedAtUtc: json['recordedAtUtc'] is String
          ? json['recordedAtUtc']! as String
          : '',
      workDate: workDate,
      workerId: json['workerId'] is String ? json['workerId']! as String : '',
      workerName: json['workerName'] is String
          ? json['workerName']! as String
          : '',
      workerCode: json['workerCode'] is String
          ? json['workerCode']! as String
          : '',
      gangId: json['gangId'] is String ? json['gangId']! as String : '',
      gangName: json['gangName'] is String ? json['gangName']! as String : '',
      status: status,
      rate: rateRaw is Map<String, Object?>
          ? RateSnapshot.fromJson(rateRaw)
          : const RateSnapshot.none(skillLabel: ''),
      overtimeMinutes: json['overtimeMinutes'] is int
          ? json['overtimeMinutes']! as int
          : 0,
      photoRef: json['photoRef'] is String ? json['photoRef']! as String : '',
      photoSha256: json['photoSha256'] is String
          ? json['photoSha256']! as String
          : '',
      photoKind: PhotoKind.fromCode(json['photoKind'] as String?),
      supersedesBook: json['supersedesBook'] is String
          ? json['supersedesBook']! as String
          : '',
      supersedesSeq: json['supersedesSeq'] is int
          ? json['supersedesSeq']! as int
          : 0,
      reason: json['reason'] is String ? json['reason']! as String : '',
      note: json['note'] is String ? json['note']! as String : '',
      prevHash: json['prevHash'] is String ? json['prevHash']! as String : '',
      hash: json['hash'] is String ? json['hash']! as String : '',
    );
  }
}

/// Why an append was refused. Every one of these is a loud refusal: the entry
/// is not written and the screen says which rule stopped it.
enum Refusal {
  futureWorkDate,
  unknownWorkerName,
  duplicateDay,
  overtimeWithoutWork,
  negativeOvertime,
  reasonWithoutCorrection,
  correctionNeedsReason,
  correctionTargetMissing,
  correctionTargetSuperseded,
  correctionTargetMismatch,
}

/// The outcome of an append.
class AppendResult {
  const AppendResult.ok(this.register, this.entry)
    : refusal = null,
      message = '';

  const AppendResult.refused(this.register, this.refusal, this.message)
    : entry = null;

  /// The register after the append; unchanged when refused.
  final MusterRegister register;

  /// The entry that was written, or null when refused.
  final MusterEntry? entry;

  final Refusal? refusal;

  /// Plain words for the supervisor, naming the rule and the clash.
  final String message;

  bool get accepted => entry != null;
}

/// The result of re-walking the chain.
class ChainCheck {
  const ChainCheck.intact(this.entriesChecked)
    : ok = true,
      bookId = '',
      seq = 0,
      message = '';

  const ChainCheck.broken({
    required this.bookId,
    required this.seq,
    required this.message,
    required this.entriesChecked,
  }) : ok = false;

  final bool ok;

  /// The book holding the entry where the chain breaks.
  final String bookId;

  /// The sequence number of the entry where the chain breaks.
  final int seq;

  final String message;
  final int entriesChecked;

  /// One line naming the break, for the screen and the export header.
  String get summary => ok
      ? 'Chain intact: $entriesChecked entries re-hashed and matched.'
      : 'CHAIN BROKEN at book $bookId entry $seq: $message';
}

/// Every entry this device holds: its own book, plus any book imported from
/// another device.
class MusterRegister {
  const MusterRegister({required this.bookId, required this.entries});

  const MusterRegister.empty(this.bookId) : entries = const <MusterEntry>[];

  /// This device's own book. Appends only ever go here.
  final String bookId;

  /// Entries from every book, in the order they were loaded. The chain is
  /// checked per book, so load order does not matter.
  final List<MusterEntry> entries;

  List<MusterEntry> entriesOfBook(String id) =>
      entries.where((e) => e.bookId == id).toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));

  /// Every book id present, this device's own first.
  List<String> get bookIds {
    final out = <String>[bookId];
    for (final e in entries) {
      if (!out.contains(e.bookId)) out.add(e.bookId);
    }
    return out;
  }

  int get nextSeq {
    var max = 0;
    for (final e in entries) {
      if (e.bookId == bookId && e.seq > max) max = e.seq;
    }
    return max + 1;
  }

  String get lastHash {
    MusterEntry? last;
    for (final e in entries) {
      if (e.bookId != bookId) continue;
      if (last == null || e.seq > last.seq) last = e;
    }
    return last?.hash ?? '';
  }

  /// The (book, seq) pairs that a later entry has superseded.
  Set<String> get supersededKeys => <String>{
    for (final e in entries)
      if (e.isCorrection) '${e.supersedesBook}#${e.supersedesSeq}',
  };

  bool isSuperseded(MusterEntry e) =>
      supersededKeys.contains('${e.bookId}#${e.seq}');

  /// The entries that currently stand: everything not superseded by a later
  /// correction. This is what wages are replayed from.
  List<MusterEntry> get standing {
    final dead = supersededKeys;
    return entries
        .where((e) => !dead.contains('${e.bookId}#${e.seq}'))
        .toList(growable: false);
  }

  /// The standing entry for one worker on one day, or null.
  MusterEntry? standingFor(String workerId, Day day) {
    for (final e in standing) {
      if (e.workerId == workerId && e.workDate == day) return e;
    }
    return null;
  }

  /// Standing entries for a gang on a day, in roster-independent order.
  List<MusterEntry> standingForGang(String gangId, Day day) => standing
      .where((e) => e.gangId == gangId && e.workDate == day)
      .toList(growable: false);

  List<MusterEntry> standingInRange(DayRange range) =>
      standing.where((e) => range.contains(e.workDate)).toList(growable: false);

  MusterEntry? byKey(String book, int seq) {
    for (final e in entries) {
      if (e.bookId == book && e.seq == seq) return e;
    }
    return null;
  }

  /// Writes one entry into this device's book, or refuses and says why.
  ///
  /// [now] is the device clock, passed in so the rules are testable. There is
  /// no parameter for the recording instant: a caller cannot back-date.
  AppendResult record({
    required DateTime now,
    required Day workDate,
    required String workerId,
    required String workerName,
    required String workerCode,
    required String gangId,
    required String gangName,
    required DayStatus status,
    required RateSnapshot rate,
    int overtimeMinutes = 0,
    String photoRef = '',
    String photoSha256 = '',
    PhotoKind photoKind = PhotoKind.none,
    String supersedesBook = '',
    int supersedesSeq = 0,
    String reason = '',
    String note = '',
  }) {
    final today = Day.fromDateTime(now.toLocal());
    if (workDate > today) {
      return AppendResult.refused(
        this,
        Refusal.futureWorkDate,
        'Refused: the work date ${workDate.iso} is in the future. '
        'Attendance is recorded for a day that has happened.',
      );
    }
    if (workerName.trim().isEmpty) {
      return AppendResult.refused(
        this,
        Refusal.unknownWorkerName,
        'Refused: an entry must name the worker it is about.',
      );
    }
    if (overtimeMinutes < 0) {
      return AppendResult.refused(
        this,
        Refusal.negativeOvertime,
        'Refused: overtime cannot be negative.',
      );
    }
    if (overtimeMinutes > 0 &&
        (status == DayStatus.absent || status == DayStatus.presentNoWork)) {
      return AppendResult.refused(
        this,
        Refusal.overtimeWithoutWork,
        'Refused: $overtimeMinutes minutes of overtime on a day marked '
        '"${status.label}". Overtime belongs to a day that was worked.',
      );
    }

    final isCorrection = supersedesSeq > 0;
    if (isCorrection) {
      if (reason.trim().isEmpty) {
        return AppendResult.refused(
          this,
          Refusal.correctionNeedsReason,
          'Refused: a correction must say why it was made. It stands next to '
          'the entry it replaces in the register.',
        );
      }
      final target = byKey(
        supersedesBook.isEmpty ? bookId : supersedesBook,
        supersedesSeq,
      );
      if (target == null) {
        return AppendResult.refused(
          this,
          Refusal.correctionTargetMissing,
          'Refused: there is no entry $supersedesSeq in book '
          '${supersedesBook.isEmpty ? bookId : supersedesBook} to correct.',
        );
      }
      if (isSuperseded(target)) {
        return AppendResult.refused(
          this,
          Refusal.correctionTargetSuperseded,
          'Refused: entry $supersedesSeq has already been superseded. '
          'Correct the entry that currently stands.',
        );
      }
      if (target.workerId != workerId || target.workDate != workDate) {
        return AppendResult.refused(
          this,
          Refusal.correctionTargetMismatch,
          'Refused: a correction must be for the same worker and the same work '
          'date as the entry it replaces (entry $supersedesSeq is '
          '${target.workerName} on ${target.workDate.iso}).',
        );
      }
    } else if (reason.trim().isNotEmpty) {
      return AppendResult.refused(
        this,
        Refusal.reasonWithoutCorrection,
        'Refused: a reason belongs to a correction. Use the note field for an '
        'ordinary remark.',
      );
    }

    // One worker, one gang, one day — across every book this device holds.
    final clash = standingFor(workerId, workDate);
    if (clash != null &&
        !(isCorrection && _isTarget(clash, supersedesSeq, supersedesBook))) {
      final sameGang = clash.gangId == gangId;
      return AppendResult.refused(
        this,
        Refusal.duplicateDay,
        sameGang
            ? 'Refused: ${clash.workerName} is already marked '
                  '"${clash.status.label}" in ${clash.gangName} on '
                  '${workDate.iso} (book ${clash.bookId}, entry ${clash.seq}). '
                  'To change it, record a correction with a reason.'
            : 'Refused: ${clash.workerName} is already marked in a different '
                  'gang on ${workDate.iso}: "${clash.status.label}" in '
                  '${clash.gangName} (book ${clash.bookId}, entry '
                  '${clash.seq}). One worker cannot draw a day in two gangs. '
                  'Reconcile it with a correction that says which gang is '
                  'right and why.',
      );
    }

    final entry = MusterEntry(
      bookId: bookId,
      seq: nextSeq,
      recordedAtUtc: now.toUtc().toIso8601String(),
      workDate: workDate,
      workerId: workerId,
      workerName: workerName.trim(),
      workerCode: workerCode.trim(),
      gangId: gangId,
      gangName: gangName,
      status: status,
      rate: rate,
      overtimeMinutes: overtimeMinutes,
      photoRef: photoRef,
      photoSha256: photoSha256,
      photoKind: photoKind,
      supersedesBook: isCorrection
          ? (supersedesBook.isEmpty ? bookId : supersedesBook)
          : '',
      supersedesSeq: isCorrection ? supersedesSeq : 0,
      reason: isCorrection ? reason.trim() : '',
      note: note.trim(),
    ).sealed(lastHash);

    return AppendResult.ok(
      MusterRegister(bookId: bookId, entries: <MusterEntry>[...entries, entry]),
      entry,
    );
  }

  bool _isTarget(MusterEntry e, int seq, String book) =>
      e.seq == seq && e.bookId == (book.isEmpty ? bookId : book);

  /// Re-walks every book's chain and names the first entry that does not match.
  ///
  /// Catches a changed field, a swapped photo (the photo's own hash is inside
  /// the chain), a removed entry and a reordered one.
  ChainCheck verify() {
    var checked = 0;
    for (final book in bookIds) {
      final list = entriesOfBook(book);
      var previous = '';
      var expectedSeq = 1;
      for (final e in list) {
        if (e.seq != expectedSeq) {
          return ChainCheck.broken(
            bookId: book,
            seq: e.seq,
            message:
                'expected entry $expectedSeq but found entry ${e.seq}. '
                'An entry is missing or out of order.',
            entriesChecked: checked,
          );
        }
        if (e.prevHash != previous) {
          return ChainCheck.broken(
            bookId: book,
            seq: e.seq,
            message:
                'it does not follow the entry before it: the previous hash it '
                'records is not the hash of entry ${e.seq - 1}.',
            entriesChecked: checked,
          );
        }
        final recomputed = e.computeHash(previous);
        if (recomputed != e.hash) {
          return ChainCheck.broken(
            bookId: book,
            seq: e.seq,
            message:
                'its contents no longer match the hash stored with it. The '
                'entry has been altered since it was written.',
            entriesChecked: checked,
          );
        }
        previous = e.hash;
        expectedSeq++;
        checked++;
      }
    }
    return ChainCheck.intact(checked);
  }

  /// Adds entries from another device's book. Nothing is merged into this
  /// device's own chain and nothing is overwritten: the foreign book is kept
  /// whole, as its own chain, so it stays verifiable.
  MusterRegister withForeignEntries(List<MusterEntry> incoming) {
    final have = <String>{for (final e in entries) '${e.bookId}#${e.seq}'};
    final added = incoming.where((e) => have.add('${e.bookId}#${e.seq}'));
    return MusterRegister(
      bookId: bookId,
      entries: <MusterEntry>[...entries, ...added],
    );
  }

  List<Map<String, Object?>> toJson() =>
      entries.map((e) => e.toJson()).toList(growable: false);

  /// Reads a stored register. [unreadable] receives the number of lines that
  /// could not be parsed, so the caller can say so loudly instead of showing a
  /// short register as if it were complete.
  static MusterRegister fromJson(
    String bookId,
    Object? json, {
    void Function(int count)? unreadable,
  }) {
    if (json is! List) {
      unreadable?.call(0);
      return MusterRegister.empty(bookId);
    }
    final out = <MusterEntry>[];
    var bad = 0;
    for (final item in json) {
      if (item is Map<String, Object?>) {
        final e = MusterEntry.fromJson(item);
        if (e != null) {
          out.add(e);
          continue;
        }
      }
      bad++;
    }
    if (bad > 0) unreadable?.call(bad);
    return MusterRegister(bookId: bookId, entries: out);
  }
}

/// A worker standing in two gangs on one day, found when two books are brought
/// together. Reported, never resolved silently.
class GangClash {
  const GangClash(this.first, this.second);

  final MusterEntry first;
  final MusterEntry second;

  String get summary =>
      '${first.workerName} on ${first.workDate.iso}: '
      '"${first.status.label}" in ${first.gangName} (book ${first.bookId}, '
      'entry ${first.seq}) and "${second.status.label}" in '
      '${second.gangName} (book ${second.bookId}, entry ${second.seq}). '
      'One of the two must be superseded by a correction before this day can '
      'be paid.';
}

/// Workers standing in two places on one day, across all books held.
///
/// A single device refuses these at the moment of entry. They can still arrive
/// when a second device's book is imported, and then they are the supervisor's
/// to reconcile: the payout sheet refuses to total a day that has one.
List<GangClash> findGangClashes(MusterRegister register) {
  final byKey = <String, MusterEntry>{};
  final out = <GangClash>[];
  for (final e in register.standing) {
    final key = '${e.workerId}#${e.workDate.iso}';
    final seen = byKey[key];
    if (seen == null) {
      byKey[key] = e;
    } else {
      out.add(GangClash(seen, e));
    }
  }
  return out;
}
