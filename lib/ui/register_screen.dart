/// The register itself: every entry ever written on this device, and any book
/// imported from another, with the chain check over all of them.
library;

import 'package:flutter/material.dart';

import '../domain/disclosures.dart';
import '../domain/money.dart';
import '../domain/muster.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  bool _onlyStanding = false;

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final register = store.register;
    final chain = register.verify();
    final shown =
        (_onlyStanding ? register.standing : register.entries).toList()
          ..sort((a, b) {
            final byDate = b.workDate.compareTo(a.workDate);
            if (byDate != 0) return byDate;
            return b.seq.compareTo(a.seq);
          });

    return Scaffold(
      appBar: AppBar(title: const Text('Muster roll')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          Notice(
            level: chain.ok ? NoticeLevel.info : NoticeLevel.stop,
            title: chain.ok ? 'Chain intact' : 'CHAIN BROKEN',
            text: chain.ok
                ? '${chain.entriesChecked} entries were re-hashed just now and '
                      'every one matched the hash stored with it. That means '
                      'the file has not been altered since it was written on '
                      'this device. It does not mean an entry was true when it '
                      'was written.'
                : chain.summary,
            action: OutlinedButton(
              onPressed: () => setState(() {}),
              child: const Text('Check again'),
            ),
          ),
          Section(
            title: 'This register',
            children: <Widget>[
              KeyValue('Entries', '${register.entries.length}'),
              KeyValue(
                'Standing (not superseded)',
                '${register.standing.length}',
              ),
              KeyValue('Books', register.bookIds.join(', ')),
              KeyValue('This device\'s book', register.bookId),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _onlyStanding,
                onChanged: (v) => setState(() => _onlyStanding = v),
                title: const Text('Hide superseded entries'),
                subtitle: const Text(
                  'They are never removed, only hidden from this list.',
                ),
              ),
              const Fineprint(
                'Append only. There is no edit and no delete anywhere in this '
                'tool. A correction is a new entry that supersedes an old one '
                'and says why, and both stay here.',
              ),
            ],
          ),
          if (shown.isEmpty)
            const Notice(
              level: NoticeLevel.info,
              text: 'Nothing has been recorded yet.',
            ),
          ...shown.map(
            (e) => _EntryCard(entry: e, superseded: register.isSuperseded(e)),
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, required this.superseded});

  final MusterEntry entry;
  final bool superseded;

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final wage = DayWage.of(entry);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${entry.workerName} - ${entry.status.label}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      decoration: superseded
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
                Text(
                  wage.totalMinor == null
                      ? 'NO FIGURE'
                      : formatMinor(wage.totalMinor!, store.currency),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: wage.totalMinor == null ? scheme.error : null,
                  ),
                ),
              ],
            ),
            Text('Work date ${entry.workDate.label}, ${entry.gangName}'),
            Fineprint(
              'Entry ${entry.seq} of book ${entry.bookId}. Written '
              '${entry.recordedAtUtc} UTC'
              '${entry.isLateEntry ? ' - LATE ENTRY, written after the work date' : ''}.',
            ),
            if (entry.rate.hasRate)
              Fineprint(
                'Rate copied onto this entry: '
                '${formatMoney(entry.rate.dailyRateMinor!, store.currency)} a '
                'day, in force from ${entry.rate.effectiveFrom}'
                '${entry.rate.confirmed ? '' : ', UNVERIFIED'}'
                '${entry.rate.notificationRef.isEmpty ? '' : ', source as entered: ${entry.rate.notificationRef}'}',
              )
            else
              Fineprint(
                'NO RATE SET for "${entry.rate.skillLabel}" on this day, so no '
                'wage is worked out for it.',
              ),
            if (entry.overtimeMinutes > 0)
              Fineprint('Overtime ${entry.overtimeMinutes} minutes.'),
            Fineprint(
              entry.photoKind == PhotoKind.none
                  ? 'No photo was taken.'
                  : '${entry.photoKind.label} on file as ${entry.photoRef}, '
                        'hashed into the chain.',
            ),
            if (entry.note.isNotEmpty) Fineprint('Note: ${entry.note}'),
            if (entry.isCorrection)
              Notice(
                level: NoticeLevel.info,
                title: 'Correction',
                text:
                    'This supersedes entry ${entry.supersedesSeq} of book '
                    '${entry.supersedesBook}. Reason given: ${entry.reason}',
              ),
            if (superseded)
              const Notice(
                level: NoticeLevel.warn,
                title: 'Superseded',
                text:
                    'A later correction replaced this entry. It stays in the '
                    'register and in the muster roll, marked.',
              ),
            Fineprint('Hash ${entry.hash.substring(0, 16)}...'),
            if (entry.seq == 1) const Fineprint(kPhotoEvidence),
          ],
        ),
      ),
    );
  }
}
