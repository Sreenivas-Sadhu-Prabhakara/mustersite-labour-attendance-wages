/// Marking one gang on one day: the screen a supervisor uses at the gate.
library;

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';

import '../data/site_store.dart';
import '../domain/day.dart';
import '../domain/disclosures.dart';
import '../domain/money.dart';
import '../domain/muster.dart';
import '../domain/rates.dart';
import '../domain/roster.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'widgets.dart';

class MarkScreen extends StatefulWidget {
  const MarkScreen({required this.gangId, required this.day, super.key});

  final String gangId;
  final Day day;

  @override
  State<MarkScreen> createState() => _MarkScreenState();
}

class _MarkScreenState extends State<MarkScreen> {
  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final gang = store.roster.gang(widget.gangId);
    if (gang == null) {
      return const Scaffold(
        body: Center(child: Text('That gang is no longer on the roster.')),
      );
    }
    final workers = store.roster.workersInGang(gang.id);

    return Scaffold(
      appBar: AppBar(title: Text('${gang.name} - ${widget.day.label}')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          const Notice(
            level: NoticeLevel.info,
            title: 'What the photo is, and is not',
            text: kPhotoEvidence,
          ),
          if (workers.isEmpty)
            const Notice(
              level: NoticeLevel.info,
              title: 'No workers in this gang',
              text: 'Add them under Gangs and workers first.',
            ),
          ...workers.map(
            (w) => _WorkerRow(
              worker: w,
              gang: gang,
              day: widget.day,
              onChanged: () => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkerRow extends StatelessWidget {
  const _WorkerRow({
    required this.worker,
    required this.gang,
    required this.day,
    required this.onChanged,
  });

  final Worker worker;
  final Gang gang;
  final Day day;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final standing = store.register.standingFor(worker.id, day);
    final snapshot = store.rates.snapshotFor(worker.skillLabel, day);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        worker.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        <String>[
                          if (worker.code.isNotEmpty) 'No. ${worker.code}',
                          worker.skillLabel.isEmpty
                              ? 'no skill label'
                              : worker.skillLabel,
                        ].join(' - '),
                      ),
                    ],
                  ),
                ),
                if (standing != null)
                  Icon(
                    Icons.check_circle,
                    color: Theme.of(context).colorScheme.primary,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            _RateLine(snapshot: snapshot, day: day, store: store),
            const SizedBox(height: 10),
            if (standing != null && standing.gangId != gang.id)
              Notice(
                level: NoticeLevel.stop,
                title: 'Already marked in another gang',
                text:
                    '${standing.workerName} is already marked in '
                    '"${standing.gangName}" on ${day.iso} as '
                    '"${standing.status.label}" (book ${standing.bookId}, '
                    'entry ${standing.seq}). A worker cannot draw a day in two '
                    'gangs. If the day belongs to this gang, record a '
                    'correction below saying why; it will supersede the other '
                    'entry, and both will stay in the register.',
              ),
            if (standing == null)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DayStatus.values
                    .map(
                      (s) => OutlinedButton(
                        onPressed: () => _mark(context, s, null),
                        child: Text(s.label),
                      ),
                    )
                    .toList(),
              )
            else
              _StandingEntry(
                entry: standing,
                onCorrect: (s) => _mark(context, s, standing),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _mark(
    BuildContext context,
    DayStatus status,
    MusterEntry? correcting,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _MarkSheet(
        worker: worker,
        gang: gang,
        day: day,
        status: status,
        correcting: correcting,
      ),
    );
    if (saved ?? false) onChanged();
  }
}

class _RateLine extends StatelessWidget {
  const _RateLine({
    required this.snapshot,
    required this.day,
    required this.store,
  });

  final RateSnapshot snapshot;
  final Day day;
  final SiteStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (!snapshot.hasRate) {
      return Text(
        'NO RATE SET for "${snapshot.skillLabel}" on ${day.iso}. The day can '
        'still be marked; no wage will be worked out for it.',
        style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600),
      );
    }
    final rate = formatMoney(snapshot.dailyRateMinor!, store.currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '$rate a day, in force from ${snapshot.effectiveFrom}'
          '${snapshot.overtimeHourMinor == null ? '' : ', overtime '
                    '${formatMoney(snapshot.overtimeHourMinor!, store.currency)} an hour'}',
        ),
        if (!snapshot.confirmed)
          Text(
            'UNVERIFIED - this rate has not been confirmed against a '
            'notification. Wages from it are drafts.',
            style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}

class _StandingEntry extends StatelessWidget {
  const _StandingEntry({required this.entry, required this.onCorrect});

  final MusterEntry entry;
  final ValueChanged<DayStatus> onCorrect;

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final wage = DayWage.of(entry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        KeyValue(
          'Marked "${entry.status.label}"',
          wage.totalMinor == null
              ? wage.problems
                    .where((p) => p.blocksTotal)
                    .map((p) => p.tag)
                    .join(', ')
              : formatMoney(wage.totalMinor!, store.currency),
          strong: true,
        ),
        if (entry.overtimeMinutes > 0)
          KeyValue('Overtime', '${entry.overtimeMinutes} min'),
        Fineprint(
          'Entry ${entry.seq} in book ${entry.bookId}, written '
          '${entry.recordedAtUtc} UTC'
          '${entry.isLateEntry ? ' (late entry)' : ''}'
          '${entry.photoKind == PhotoKind.none ? ', no photo' : ', ${entry.photoKind.label.toLowerCase()} on file'}'
          '${entry.note.isEmpty ? '' : '. Note: ${entry.note}'}',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final s in DayStatus.values)
              if (s != entry.status)
                OutlinedButton(
                  onPressed: () => onCorrect(s),
                  child: Text('Correct to ${s.label.toLowerCase()}'),
                ),
          ],
        ),
        const Fineprint(
          'There is no edit and no delete here. A correction is a new entry '
          'that supersedes this one and says why; both stay in the register '
          'and both appear in the muster roll.',
        ),
      ],
    );
  }
}

/// The sheet that actually writes an entry.
class _MarkSheet extends StatefulWidget {
  const _MarkSheet({
    required this.worker,
    required this.gang,
    required this.day,
    required this.status,
    required this.correcting,
  });

  final Worker worker;
  final Gang gang;
  final Day day;
  final DayStatus status;
  final MusterEntry? correcting;

  @override
  State<_MarkSheet> createState() => _MarkSheetState();
}

class _MarkSheetState extends State<_MarkSheet> {
  final TextEditingController _overtime = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _reason = TextEditingController();

  List<int>? _photoBytes;
  PhotoKind _photoKind = PhotoKind.none;
  String _photoFileName = '';
  String _photoSha = '';
  String _problem = '';
  bool _busy = false;

  bool get _worked =>
      widget.status == DayStatus.fullDay || widget.status == DayStatus.halfDay;

  @override
  void dispose() {
    _overtime.dispose();
    _note.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${widget.worker.name} - ${widget.status.label}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            Text('${widget.gang.name}, ${widget.day.label}'),
            const SizedBox(height: 12),
            if (widget.correcting != null) ...<Widget>[
              Notice(
                title: 'This is a correction, not an edit',
                text:
                    'Entry ${widget.correcting!.seq} stays in the register, '
                    'marked superseded, with this entry next to it. Say why.',
              ),
              TextField(
                controller: _reason,
                minLines: 2,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Why this is being corrected (required)',
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_worked) ...<Widget>[
              TextField(
                controller: _overtime,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Overtime, in minutes (optional)',
                  helperText:
                      'Paid at the overtime rate on the rate card. If none is '
                      'entered there, the day will not total.',
                  helperMaxLines: 3,
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (optional): what work, where',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _takePhoto(front: true),
                    icon: const Icon(Icons.person_outline),
                    label: const Text('Worker photo'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _takePhoto(front: false),
                    icon: const Icon(Icons.groups_outlined),
                    label: const Text('Gang photo'),
                  ),
                ),
              ],
            ),
            if (_photoFileName.isNotEmpty)
              Fineprint(
                'Photo attached as $_photoFileName. The file name carries no '
                'name or number, and the photo is hashed into the register, so '
                'it cannot be swapped later without breaking the chain.',
              ),
            if (_photoBytes != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    Uint8List.fromList(_photoBytes!),
                    height: 160,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            if (_problem.isNotEmpty)
              Notice(level: NoticeLevel.stop, text: _problem),
            const Fineprint(kPhotoEvidence),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(
                widget.correcting == null
                    ? 'Write this entry'
                    : 'Write the correction',
              ),
            ),
            const Fineprint(
              'Once written, an entry cannot be edited or deleted on this '
              'device or any other.',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _takePhoto({required bool front}) async {
    setState(() {
      _busy = true;
      _problem = '';
    });
    final store = SiteScope.of(context);
    final shot = await CameraScope.of(context).take(front: front);
    if (!mounted) return;
    if (shot.cancelled) {
      setState(() => _busy = false);
      return;
    }
    if (!shot.hasPhoto) {
      setState(() {
        _busy = false;
        _problem = shot.problem;
      });
      return;
    }
    final saved = await store.savePhotoBytes(shot.bytes!);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved == null) {
        _problem =
            'The photo was taken but could not be stored on this device, so it '
            'is not attached. The day can still be recorded without it.';
        _photoBytes = null;
        _photoFileName = '';
        _photoKind = PhotoKind.none;
      } else {
        _photoBytes = shot.bytes;
        _photoFileName = saved.fileName;
        _photoSha = saved.sha256;
        _photoKind = front ? PhotoKind.selfie : PhotoKind.gang;
      }
    });
  }

  Future<void> _save() async {
    final store = SiteScope.of(context);
    var minutes = 0;
    if (_worked && _overtime.text.trim().isNotEmpty) {
      final parsed = int.tryParse(_overtime.text.trim());
      if (parsed == null || parsed < 0) {
        setState(() {
          _problem =
              'Overtime must be a whole number of minutes, or left empty. '
              'Nothing has been recorded.';
        });
        return;
      }
      minutes = parsed;
    }

    setState(() {
      _busy = true;
      _problem = '';
    });
    final result = await store.record(
      now: DateTime.now(),
      workDate: widget.day,
      worker: widget.worker,
      gang: widget.gang,
      status: widget.status,
      overtimeMinutes: minutes,
      photoRef: _photoFileName,
      photoSha256: _photoSha,
      photoKind: _photoKind,
      supersedesBook: widget.correcting?.bookId ?? '',
      supersedesSeq: widget.correcting?.seq ?? 0,
      reason: _reason.text,
      note: _note.text,
    );
    if (!mounted) return;
    if (!result.accepted) {
      setState(() {
        _busy = false;
        _problem = result.message;
      });
      return;
    }
    final entry = result.entry!;
    Navigator.of(context).pop(true);
    showMessage(
      context,
      'Written as entry ${entry.seq}'
      '${store.saveFailed ? ' - BUT THE DEVICE DID NOT SAVE IT' : ''}',
      bad: store.saveFailed,
    );
  }
}
