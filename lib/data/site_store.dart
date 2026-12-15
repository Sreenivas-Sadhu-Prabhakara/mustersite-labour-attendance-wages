/// Everything the app holds, and the one file it holds it in.
///
/// The store owns the roster, the rate book, the register, the export log and
/// the prepared-message log, and writes all of it to a single JSON file. It is
/// a `ChangeNotifier` so the screens rebuild when the register grows.
///
/// Two rules the store keeps and the UI depends on:
///
///  * the register is appended to and never otherwise touched. There is no
///    method here that edits or removes an entry, because there is no such
///    operation in this tool.
///  * a failed write is reported. [saveFailed] stays true until a write
///    succeeds, and the home screen shows it, so "it is in the register" never
///    means "it is in memory on a phone that could not save".
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/day.dart';
import '../domain/export.dart';
import '../domain/hash_chain.dart';
import '../domain/money.dart';
import '../domain/muster.dart';
import '../domain/outbox.dart';
import '../domain/rates.dart';
import '../domain/roster.dart';
import 'site_file.dart';

/// Version tag of the on-device save file.
const String storeFormat = 'mustersite.store.v1';

class SiteStore extends ChangeNotifier {
  SiteStore(SiteFile file, {String? bookId})
    : this._(file, bookId ?? _newBookId());

  SiteStore._(this._file, String bookId)
    : _bookId = bookId,
      _register = MusterRegister(
        bookId: bookId,
        entries: const <MusterEntry>[],
      );

  final SiteFile _file;

  String _bookId;
  Roster _roster = const Roster.empty();
  RateBook _rates = const RateBook.empty();
  MusterRegister _register;
  Currency _currency = Currency.inr;
  String _siteName = '';
  int _weekStartWeekday = DateTime.monday;
  List<ExportRecord> _exports = <ExportRecord>[];
  List<PreparedMessage> _messages = <PreparedMessage>[];

  bool _loaded = false;
  String _loadProblem = '';
  int _unreadableLines = 0;
  bool _saveFailed = false;

  String get bookId => _bookId;
  Roster get roster => _roster;
  RateBook get rates => _rates;
  MusterRegister get register => _register;
  Currency get currency => _currency;
  String get siteName => _siteName;
  int get weekStartWeekday => _weekStartWeekday;
  List<ExportRecord> get exports => List<ExportRecord>.unmodifiable(_exports);
  List<PreparedMessage> get messages =>
      List<PreparedMessage>.unmodifiable(_messages);

  bool get loaded => _loaded;

  /// True when this device cannot keep the register at all.
  bool get storageAvailable => _file.available;

  String get storageProblem => _file.problem;

  String get storageLocation => _file.location;

  /// Non-empty when the save file could not be read. Shown loudly: a register
  /// that failed to load is never presented as an empty register.
  String get loadProblem => _loadProblem;

  /// Entries in the save file this version could not read.
  int get unreadableLines => _unreadableLines;

  /// True when the last write did not land.
  bool get saveFailed => _saveFailed;

  static String _newBookId() {
    final r = Random.secure();
    final seed = List<int>.generate(16, (_) => r.nextInt(256));
    return 'b${sha256OfBytes(seed).substring(0, 10)}';
  }

  /// The payout week containing [day], using the site's chosen start weekday.
  DayRange weekOf(Day day) {
    var start = day;
    while (start.weekday != _weekStartWeekday) {
      start = start.addDays(-1);
    }
    return DayRange.lengthFrom(start, 7);
  }

  Future<void> load() async {
    final text = await _file.readRegister();
    if (text == null) {
      _register = MusterRegister(
        bookId: _bookId,
        entries: const <MusterEntry>[],
      );
      _loaded = true;
      notifyListeners();
      return;
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('the save file is not an object');
      }
      if (decoded['format'] != storeFormat) {
        throw FormatException(
          'the save file says its format is "${decoded['format']}", '
          'not "$storeFormat"',
        );
      }
      final book = decoded['bookId'];
      if (book is String && book.isNotEmpty) _bookId = book;
      _roster = Roster.fromJson(decoded['roster']);
      _rates = RateBook.fromJson(decoded['rates']);
      _currency = Currency.fromCode(decoded['currency'] as String?);
      _siteName = decoded['siteName'] is String
          ? decoded['siteName']! as String
          : '';
      final wd = decoded['weekStartWeekday'];
      if (wd is int && wd >= 1 && wd <= 7) _weekStartWeekday = wd;
      _register = MusterRegister.fromJson(
        _bookId,
        decoded['entries'],
        unreadable: (n) => _unreadableLines = n,
      );
      _exports = _listFrom(decoded['exports'], ExportRecord.fromJson);
      _messages = _listFrom(decoded['messages'], PreparedMessage.fromJson);
    } on Object catch (e) {
      // Nothing is discarded and nothing is written: the app opens read-only
      // on an empty register with the problem on screen, so a broken file is
      // never quietly replaced by a fresh one.
      _loadProblem =
          'The save file on this device could not be read ($e). '
          'Nothing has been changed or overwritten. Do not record against this '
          'register until the file has been looked at.';
      _register = MusterRegister(
        bookId: _bookId,
        entries: const <MusterEntry>[],
      );
    }
    _loaded = true;
    notifyListeners();
  }

  static List<T> _listFrom<T>(
    Object? raw,
    T? Function(Map<String, Object?>) read,
  ) {
    if (raw is! List) return <T>[];
    final out = <T>[];
    for (final item in raw) {
      if (item is Map<String, Object?>) {
        final v = read(item);
        if (v != null) out.add(v);
      }
    }
    return out;
  }

  String toJsonText() =>
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'format': storeFormat,
        'bookId': _bookId,
        'siteName': _siteName,
        'currency': _currency.code,
        'weekStartWeekday': _weekStartWeekday,
        'roster': _roster.toJson(),
        'rates': _rates.toJson(),
        'entries': _register.toJson(),
        'exports': _exports.map((e) => e.toJson()).toList(growable: false),
        'messages': _messages.map((m) => m.toJson()).toList(growable: false),
      });

  Future<void> _save() async {
    // Refusing to record is worse than recording into memory, so a device with
    // no storage still works; it just says so, loudly and permanently.
    if (!_file.available) {
      _saveFailed = true;
      notifyListeners();
      return;
    }
    final ok = await _file.writeRegister(toJsonText());
    _saveFailed = !ok;
    notifyListeners();
  }

  // -- the register ---------------------------------------------------------

  /// Appends one attendance entry, or returns the refusal. The only way an
  /// entry ever enters the register.
  Future<AppendResult> record({
    required DateTime now,
    required Day workDate,
    required Worker worker,
    required Gang gang,
    required DayStatus status,
    int overtimeMinutes = 0,
    String photoRef = '',
    String photoSha256 = '',
    PhotoKind photoKind = PhotoKind.none,
    String supersedesBook = '',
    int supersedesSeq = 0,
    String reason = '',
    String note = '',
  }) async {
    final result = _register.record(
      now: now,
      workDate: workDate,
      workerId: worker.id,
      workerName: worker.name,
      workerCode: worker.code,
      gangId: gang.id,
      gangName: gang.name,
      status: status,
      rate: _rates.snapshotFor(worker.skillLabel, workDate),
      overtimeMinutes: overtimeMinutes,
      photoRef: photoRef,
      photoSha256: photoSha256,
      photoKind: photoKind,
      supersedesBook: supersedesBook,
      supersedesSeq: supersedesSeq,
      reason: reason,
      note: note,
    );
    if (result.accepted) {
      _register = result.register;
      await _save();
    }
    return result;
  }

  /// Adds another device's entries after the operator has seen the report.
  Future<void> importEntries(List<MusterEntry> entries) async {
    _register = _register.withForeignEntries(entries);
    await _save();
  }

  // -- reference data -------------------------------------------------------

  Future<void> saveGang(Gang gang) async {
    _roster = _roster.withGang(gang);
    await _save();
  }

  Future<void> saveWorker(Worker worker) async {
    _roster = _roster.withWorker(worker);
    await _save();
  }

  Future<void> saveRateCard(RateCard card) async {
    _rates = _rates.withCard(card);
    await _save();
  }

  Future<void> confirmRateCard(String skillLabel, Day effectiveFrom) async {
    _rates = _rates.confirming(skillLabel, effectiveFrom);
    await _save();
  }

  Future<void> removeRateCard(String skillLabel, Day effectiveFrom) async {
    _rates = _rates.withoutCard(skillLabel, effectiveFrom);
    await _save();
  }

  Future<void> saveSettings({
    String? siteName,
    Currency? currency,
    int? weekStartWeekday,
  }) async {
    if (siteName != null) _siteName = siteName.trim();
    if (currency != null) _currency = currency;
    if (weekStartWeekday != null &&
        weekStartWeekday >= 1 &&
        weekStartWeekday <= 7) {
      _weekStartWeekday = weekStartWeekday;
    }
    await _save();
  }

  // -- exports and prepared messages ----------------------------------------

  Future<void> noteExport(ExportRecord record) async {
    _exports = <ExportRecord>[record, ..._exports].take(50).toList();
    await _save();
  }

  /// Records that a message was prepared. Never that it was sent.
  Future<PreparedMessage> notePrepared(String label, DateTime now) async {
    final msg = PreparedMessage(
      id: 'm${now.microsecondsSinceEpoch}',
      label: label,
      preparedAtUtc: now.toUtc().toIso8601String(),
    );
    _messages = <PreparedMessage>[msg, ..._messages].take(50).toList();
    await _save();
    return msg;
  }

  /// The supervisor says they sent it. Only they can say so.
  Future<void> markMessageSent(String id, DateTime now) async {
    _messages = _messages
        .map((m) => m.id == id ? m.markedSent(now) : m)
        .toList(growable: false);
    await _save();
  }

  // -- photos ---------------------------------------------------------------

  /// Saves photo bytes under a name taken from their hash, so the file name
  /// carries no worker name or number. Returns (fileName, sha256) or null.
  Future<({String fileName, String sha256})?> savePhotoBytes(
    List<int> bytes,
  ) async {
    final digest = sha256OfBytes(bytes);
    final name = 'p_${digest.substring(0, 16)}.jpg';
    final saved = await _file.savePhoto(name, bytes);
    if (saved == null) return null;
    return (fileName: saved, sha256: digest);
  }

  String? photoPath(String fileName) => _file.photoPath(fileName);
}
