/// **Every file layout this tool produces lives in this file and nowhere else.**
///
/// The muster roll CSV, the wage register CSV, the payout sheet text, the
/// prepared message and the register transfer file are all defined here, so
/// there is exactly one place to change a column and exactly one place to check
/// one. None of these layouts is a prescribed form: see [kLayoutDisclosure],
/// which this file stamps into the head of every export it produces.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'day.dart';
import 'disclosures.dart';
import 'hash_chain.dart';
import 'money.dart';
import 'muster.dart';
import 'wages.dart';

/// The version tag written into the transfer file. Bump it if the layout below
/// ever changes shape, so an older file is refused rather than misread.
const String registerFormat = 'mustersite.register.v1';

/// The bytes of an exported file. UTF-8, so a worker's name with an accent or in
/// an Indian script arrives as written and a transfer file matches its hashes.
Uint8List exportBytes(String content) => utf8.encode(content);

String _csvCell(Object? value) {
  final s = value?.toString() ?? '';
  if (s.contains(',') || s.contains('"') || s.contains('\n')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String _csvRow(List<Object?> cells) => cells.map(_csvCell).join(',');

/// The disclosure lines that head every export, as CSV comment rows.
List<String> _header(String what, ChainCheck chain) => <String>[
  _csvRow(<Object?>['# $what, produced by MusterSite (Open MSME)']),
  _csvRow(<Object?>['# $kLayoutDisclosure']),
  _csvRow(<Object?>['# ${chain.summary}']),
  _csvRow(<Object?>['# $kSyncDisclosure']),
];

// ---------------------------------------------------------------------------
// LAYOUT 1 - muster roll: one row per register entry, superseded rows included.
// ---------------------------------------------------------------------------

/// Column order of the muster roll CSV. This tool's own working layout.
const List<String> musterRollColumns = <String>[
  'book',
  'entry_no',
  'recorded_at_utc',
  'work_date',
  'late_entry',
  'worker_name',
  'worker_code',
  'gang',
  'skill_label',
  'status',
  'overtime_minutes',
  'daily_rate',
  'rate_effective_from',
  'rate_notification_ref',
  'rate_confirmed',
  'photo_ref',
  'photo_sha256',
  'photo_kind',
  'standing',
  'supersedes_book',
  'supersedes_entry_no',
  'correction_reason',
  'note',
  'entry_hash',
];

/// The muster roll for a period: every entry, including the ones a correction
/// has superseded, because taking them out would be editing the register.
String musterRollCsv(
  MusterRegister register,
  DayRange range,
  Currency currency,
) {
  final chain = register.verify();
  final rows = <String>[
    ..._header('Muster roll ${range.start.iso} to ${range.end.iso}', chain),
    _csvRow(musterRollColumns),
  ];
  final entries =
      register.entries.where((e) => range.contains(e.workDate)).toList()
        ..sort((a, b) {
          final byDate = a.workDate.compareTo(b.workDate);
          if (byDate != 0) return byDate;
          final byName = a.workerName.toLowerCase().compareTo(
            b.workerName.toLowerCase(),
          );
          if (byName != 0) return byName;
          return a.seq.compareTo(b.seq);
        });
  for (final e in entries) {
    rows.add(
      _csvRow(<Object?>[
        e.bookId,
        e.seq,
        e.recordedAtUtc,
        e.workDate.iso,
        e.isLateEntry ? 'yes' : 'no',
        e.workerName,
        e.workerCode,
        e.gangName,
        e.rate.skillLabel,
        e.status.label,
        e.overtimeMinutes,
        e.rate.dailyRateMinor == null
            ? 'NO RATE SET'
            : minorToDecimalString(e.rate.dailyRateMinor!),
        e.rate.effectiveFrom,
        e.rate.notificationRef,
        e.rate.confirmed ? 'yes' : 'UNVERIFIED',
        e.photoRef,
        e.photoSha256,
        e.photoKind.label,
        register.isSuperseded(e) ? 'SUPERSEDED' : 'standing',
        e.supersedesBook,
        e.supersedesSeq == 0 ? '' : e.supersedesSeq,
        e.reason,
        e.note,
        e.hash,
      ]),
    );
  }
  rows.add(_csvRow(<Object?>['# amounts are in ${currency.code}']));
  return '${rows.join('\n')}\n';
}

// ---------------------------------------------------------------------------
// LAYOUT 2 - wage register: one row per worker per day, then a worker total.
// ---------------------------------------------------------------------------

/// Column order of the wage register CSV. This tool's own working layout.
const List<String> wageRegisterColumns = <String>[
  'row_type',
  'worker_name',
  'worker_code',
  'skill_label',
  'work_date',
  'status',
  'daily_rate',
  'basic_wage',
  'overtime_minutes',
  'overtime_wage',
  'day_total',
  'flags',
  'entry_hash',
];

/// The wage register for a payout sheet, day by day and worker by worker.
///
/// A day whose wage cannot be computed carries the tag in place of the figure
/// and the worker's total is left blank: the file never shows a guess, and
/// never shows 0.00 where the answer is "not known".
String wageRegisterCsv(PayoutSheet sheet) {
  final c = sheet.currency;
  final rows = <String>[
    ..._header(
      'Wage register ${sheet.range.start.iso} to ${sheet.range.end.iso}'
      '${sheet.isDraft ? ' - DRAFT, NOT FOR PAYMENT' : ''}',
      sheet.chain,
    ),
    if (sheet.isDraft)
      _csvRow(<Object?>[
        '# DRAFT: this sheet cannot be paid against. Reasons follow.',
      ]),
    for (final b in sheet.blockers) _csvRow(<Object?>['# $b']),
    _csvRow(wageRegisterColumns),
  ];
  for (final w in sheet.workers) {
    for (final d in w.days) {
      final flags = d.problems.map((p) => p.tag).join('; ');
      rows.add(
        _csvRow(<Object?>[
          'day',
          w.workerName,
          w.workerCode,
          d.entry.rate.skillLabel,
          d.workDate.iso,
          d.entry.status.label,
          d.entry.rate.dailyRateMinor == null
              ? 'NO RATE SET'
              : minorToDecimalString(d.entry.rate.dailyRateMinor!),
          d.basicMinor == null
              ? 'NOT COMPUTED'
              : minorToDecimalString(d.basicMinor!),
          d.entry.overtimeMinutes,
          d.overtimeMinorValue == null
              ? 'NOT COMPUTED'
              : minorToDecimalString(d.overtimeMinorValue!),
          d.totalMinor == null
              ? 'NOT COMPUTED'
              : minorToDecimalString(d.totalMinor!),
          flags,
          d.entry.hash,
        ]),
      );
    }
    rows.add(
      _csvRow(<Object?>[
        'worker_total',
        w.workerName,
        w.workerCode,
        w.skillLabel,
        '${sheet.range.start.iso}..${sheet.range.end.iso}',
        'days worked ${w.daysWorkedLabel}',
        '',
        '',
        w.overtimeMinutes,
        '',
        w.totalMinor == null
            ? 'NOT COMPUTED - see flags'
            : minorToDecimalString(w.totalMinor!),
        w.problems.map((p) => p.tag).join('; '),
        '',
      ]),
    );
  }
  rows
    ..add(
      _csvRow(<Object?>[
        'sheet_total',
        sheet.gangFilterName.isEmpty ? 'whole site' : sheet.gangFilterName,
        '',
        '',
        '${sheet.range.start.iso}..${sheet.range.end.iso}',
        '${sheet.workers.length} workers',
        '',
        '',
        '',
        '',
        sheet.grandTotalMinor == null
            ? 'NOT COMPUTED - see flags'
            : minorToDecimalString(sheet.grandTotalMinor!),
        sheet.isDraft ? 'DRAFT' : '',
        '',
      ]),
    )
    ..add(_csvRow(<Object?>['# amounts are in ${c.code}']));
  return '${rows.join('\n')}\n';
}

// ---------------------------------------------------------------------------
// LAYOUT 3 - payout sheet, plain text, for printing or reading aloud.
// ---------------------------------------------------------------------------

/// The payout sheet as plain ASCII text. This tool's own working layout.
String payoutSheetText(PayoutSheet sheet, {String siteName = ''}) {
  final c = sheet.currency;
  final b = StringBuffer()
    ..writeln('MUSTERSITE PAYOUT SHEET${sheet.isDraft ? ' - DRAFT' : ''}')
    ..writeln(siteName.isEmpty ? '' : 'Site: $siteName')
    ..writeln(
      'Gang: ${sheet.gangFilterName.isEmpty ? 'whole site' : sheet.gangFilterName}',
    )
    ..writeln('Period: ${sheet.range.label}')
    ..writeln('Amounts in ${c.code}')
    ..writeln(sheet.chain.summary)
    ..writeln('')
    ..writeln(kLayoutDisclosure)
    ..writeln('');
  if (sheet.isDraft) {
    b.writeln('DRAFT - DO NOT PAY AGAINST THIS SHEET YET:');
    for (final blocker in sheet.blockers) {
      b.writeln('  - $blocker');
    }
    b.writeln('');
  }
  for (final w in sheet.workers) {
    b.writeln(
      '${w.workerName}${w.workerCode.isEmpty ? '' : ' (${w.workerCode})'}'
      ' - ${w.skillLabel}',
    );
    for (final d in w.days) {
      final figure = d.totalMinor == null
          ? d.problems.where((p) => p.blocksTotal).map((p) => p.tag).join(', ')
          : formatMinor(d.totalMinor!, c);
      final ot = d.entry.overtimeMinutes == 0
          ? ''
          : ' +${d.entry.overtimeMinutes}min OT';
      b.writeln(
        '  ${d.workDate.iso}  ${d.entry.status.label.padRight(22)}'
        '$figure$ot',
      );
    }
    b.writeln(
      '  days worked ${w.daysWorkedLabel}, absent ${w.absentDays}, '
      'no work given ${w.noWorkDays}',
    );
    b.writeln(
      '  TOTAL: ${w.totalMinor == null ? 'NOT COMPUTED - ${w.problems.where((p) => p.blocksTotal).map((p) => p.tag).join(', ')}' : formatMoney(w.totalMinor!, c)}',
    );
    b.writeln('');
  }
  b.writeln(
    'SHEET TOTAL: ${sheet.grandTotalMinor == null ? 'NOT COMPUTED - see the reasons above' : formatMoney(sheet.grandTotalMinor!, c)}',
  );
  b
    ..writeln('')
    ..writeln(kPhotoEvidence)
    ..writeln('')
    ..writeln(statutoryNoteFor(sheet.range, sheet.currency));
  return b.toString();
}

// ---------------------------------------------------------------------------
// LAYOUT 4 - the message the supervisor sends, prepared only, never sent.
// ---------------------------------------------------------------------------

/// A short ASCII message about a gang's day, for the supervisor to send from
/// their own phone. This tool sends nothing: see [kSyncDisclosure].
String preparedDayMessage({
  required String gangName,
  required Day day,
  required GangDayCount count,
  String siteName = '',
}) {
  final b = StringBuffer()
    ..writeln('${siteName.isEmpty ? 'Site' : siteName} - $gangName')
    ..writeln('Attendance for ${day.label}')
    ..writeln('Full day: ${count.full}')
    ..writeln('Half day: ${count.half}')
    ..writeln('Absent: ${count.absent}')
    ..writeln('On site, no work given: ${count.noWork}');
  if (count.unmarked > 0) {
    b.writeln('NOT YET MARKED: ${count.unmarked}');
  }
  b.writeln('Recorded in MusterSite. Not an official muster roll extract.');
  return b.toString();
}

/// A worker's own payout lines, for the supervisor to hand or send to them.
///
/// Carries the figures and the reason any of them is missing, so a worker who
/// is told "nothing yet" can see why.
String preparedPayoutMessage(WorkerPayout w, PayoutSheet sheet) {
  final c = sheet.currency;
  final b = StringBuffer()
    ..writeln('${w.workerName} - ${w.skillLabel}')
    ..writeln('Period: ${sheet.range.start.iso} to ${sheet.range.end.iso}')
    ..writeln(
      'Days worked ${w.daysWorkedLabel}, absent ${w.absentDays}, '
      'no work given ${w.noWorkDays}',
    );
  for (final d in w.days) {
    b.writeln(
      '${d.workDate.iso} ${d.entry.status.label}: '
      '${d.totalMinor == null ? d.problems.where((p) => p.blocksTotal).map((p) => p.tag).join(', ') : formatMinor(d.totalMinor!, c)}',
    );
  }
  b.writeln(
    w.totalMinor == null
        ? 'TOTAL: not computed yet - see the flags above'
        : 'TOTAL: ${formatMoney(w.totalMinor!, c)}',
  );
  if (w.isDraft || sheet.isDraft) {
    b.writeln('DRAFT: rates not yet confirmed against a notification.');
  }
  return b.toString();
}

// ---------------------------------------------------------------------------
// LAYOUT 5 - the register transfer file: the signed log itself.
// ---------------------------------------------------------------------------

/// The register as a transfer file: the entries with their hashes, so another
/// device can verify the chain rather than trust the file.
///
/// This is the whole of "sync" in this tool. There is no server: a transfer
/// file is written, the supervisor moves it themselves, and the other device
/// imports it. Nothing is ever shown as synced.
String exportRegisterJson(
  MusterRegister register, {
  required DateTime now,
  required Currency currency,
  String siteName = '',
}) {
  final chain = register.verify();
  return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
    'format': registerFormat,
    'note': kSyncDisclosure,
    'layoutNote': kLayoutDisclosure,
    'bookId': register.bookId,
    'siteName': siteName,
    'currency': currency.code,
    'exportedAtUtc': now.toUtc().toIso8601String(),
    'chainAtExport': chain.summary,
    'entryCount': register.entries.length,
    'entries': register.toJson(),
  });
}

/// What an import found. Nothing is applied by reading this: the caller decides.
class ImportReport {
  const ImportReport.failed(this.error)
    : entries = const <MusterEntry>[],
      bookIds = const <String>[],
      unreadable = 0,
      chain = const ChainCheck.intact(0),
      newEntries = 0,
      siteName = '';

  const ImportReport.read({
    required this.entries,
    required this.bookIds,
    required this.unreadable,
    required this.chain,
    required this.newEntries,
    required this.siteName,
  }) : error = '';

  /// Non-empty when the file could not be read at all. Shown loudly: a file
  /// this tool cannot parse is never treated as an empty register.
  final String error;

  final List<MusterEntry> entries;
  final List<String> bookIds;

  /// Lines in the file that could not be read as entries.
  final int unreadable;

  /// The chain check over the file's own books.
  final ChainCheck chain;

  /// How many of the entries are not already held on this device.
  final int newEntries;

  final String siteName;

  bool get ok => error.isEmpty && chain.ok && unreadable == 0;

  String get summary {
    if (error.isNotEmpty) return 'Could not read this file: $error';
    final parts = <String>[
      '${entries.length} entries in ${bookIds.length} book(s)',
      '$newEntries new to this device',
      chain.summary,
    ];
    if (unreadable > 0) {
      parts.add('$unreadable line(s) could NOT be read - do not import');
    }
    return parts.join('. ');
  }
}

/// Reads a transfer file and checks it, without changing anything.
ImportReport readRegisterJson(String text, MusterRegister local) {
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    return ImportReport.failed('it is not valid JSON (${e.message}).');
  }
  if (decoded is! Map<String, Object?>) {
    return const ImportReport.failed(
      'it is not a MusterSite register file (expected an object at the top).',
    );
  }
  final format = decoded['format'];
  if (format != registerFormat) {
    return ImportReport.failed(
      'it says its format is "$format", not "$registerFormat". Refusing to '
      'guess at a layout this tool does not know.',
    );
  }
  final bookId = decoded['bookId'];
  if (bookId is! String || bookId.isEmpty) {
    return const ImportReport.failed('it does not name the book it came from.');
  }
  var unreadable = 0;
  final incoming = MusterRegister.fromJson(
    bookId,
    decoded['entries'],
    unreadable: (n) => unreadable = n,
  );
  final have = <String>{for (final e in local.entries) '${e.bookId}#${e.seq}'};
  final fresh = incoming.entries
      .where((e) => !have.contains('${e.bookId}#${e.seq}'))
      .length;
  return ImportReport.read(
    entries: incoming.entries,
    bookIds: incoming.bookIds,
    unreadable: unreadable,
    chain: incoming.verify(),
    newEntries: fresh,
    siteName: decoded['siteName'] is String
        ? decoded['siteName']! as String
        : '',
  );
}

/// A file this tool has produced, so the screen can say what was exported and
/// when — and say plainly that an export is not a sync.
class ExportRecord {
  const ExportRecord({
    required this.kind,
    required this.fileName,
    required this.atUtc,
    required this.sha256,
    required this.entryCount,
  });

  /// One of `muster-roll`, `wage-register`, `payout-sheet`, `register-file`.
  final String kind;

  /// The file name offered to the share sheet. Carries a date range and never a
  /// worker's name or number.
  final String fileName;

  final String atUtc;

  /// Hash of the exported bytes, so the same file can be identified later.
  final String sha256;

  final int entryCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'kind': kind,
    'fileName': fileName,
    'atUtc': atUtc,
    'sha256': sha256,
    'entryCount': entryCount,
  };

  static ExportRecord? fromJson(Map<String, Object?> json) {
    final kind = json['kind'];
    if (kind is! String) return null;
    return ExportRecord(
      kind: kind,
      fileName: json['fileName'] is String ? json['fileName']! as String : '',
      atUtc: json['atUtc'] is String ? json['atUtc']! as String : '',
      sha256: json['sha256'] is String ? json['sha256']! as String : '',
      entryCount: json['entryCount'] is int ? json['entryCount']! as int : 0,
    );
  }

  factory ExportRecord.of({
    required String kind,
    required String fileName,
    required DateTime now,
    required String content,
    required int entryCount,
  }) => ExportRecord(
    kind: kind,
    fileName: fileName,
    atUtc: now.toUtc().toIso8601String(),
    sha256: sha256OfText(content),
    entryCount: entryCount,
  );
}

/// Export file names. Deliberately free of worker names and numbers: a file in
/// a downloads folder or a chat thread should not announce who is on it.
String exportFileName(String kind, DayRange range, String extension) =>
    '$kind-${range.start.iso}-to-${range.end.iso}.$extension';
