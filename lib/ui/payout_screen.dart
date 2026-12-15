/// The payout sheet for a period, replayed from the register every time it is
/// opened.
library;

import 'package:flutter/material.dart';

import '../data/share_out.dart';
import '../data/site_store.dart';
import '../domain/day.dart';
import '../domain/disclosures.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/wages.dart';
import 'app_scope.dart';
import 'widgets.dart';

class PayoutScreen extends StatefulWidget {
  const PayoutScreen({required this.anchor, super.key});

  /// A day inside the period to show first.
  final Day anchor;

  @override
  State<PayoutScreen> createState() => _PayoutScreenState();
}

class _PayoutScreenState extends State<PayoutScreen> {
  DayRange? _range;
  String _gangId = '';

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final range = _range ??= store.weekOf(widget.anchor);
    final gangName = _gangId.isEmpty
        ? ''
        : store.roster.gang(_gangId)?.name ?? '';
    final sheet = PayoutSheet.build(
      store.register,
      range: range,
      currency: store.currency,
      gangId: _gangId,
      gangFilterName: gangName,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Payout sheet')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          Section(
            title: 'Period',
            children: <Widget>[
              Row(
                children: <Widget>[
                  IconButton.filledTonal(
                    onPressed: () => setState(
                      () => _range = DayRange(
                        range.start.addDays(-range.lengthInDays),
                        range.end.addDays(-range.lengthInDays),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_left),
                    tooltip: 'Previous period',
                  ),
                  Expanded(
                    child: Text(
                      range.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => setState(
                      () => _range = DayRange(
                        range.start.addDays(range.lengthInDays),
                        range.end.addDays(range.lengthInDays),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_right),
                    tooltip: 'Next period',
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  for (final length in <int>[7, 14, 30])
                    OutlinedButton(
                      onPressed: () => setState(
                        () => _range = DayRange.lengthFrom(range.start, length),
                      ),
                      child: Text('$length days'),
                    ),
                ],
              ),
              if (store.roster.gangs.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _gangId,
                  decoration: const InputDecoration(labelText: 'Gang'),
                  items: <DropdownMenuItem<String>>[
                    const DropdownMenuItem<String>(
                      value: '',
                      child: Text('Whole site'),
                    ),
                    ...store.roster.gangs.map(
                      (g) => DropdownMenuItem<String>(
                        value: g.id,
                        child: Text(g.name),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _gangId = v ?? ''),
                ),
            ],
          ),

          if (sheet.isDraft)
            Notice(
              level: NoticeLevel.stop,
              title: 'DRAFT - do not pay against this sheet',
              text: sheet.blockers.join('\n\n'),
            ),

          Section(
            title: sheet.gangFilterName.isEmpty
                ? 'Whole site'
                : sheet.gangFilterName,
            children: <Widget>[
              if (sheet.workers.isEmpty)
                const Text(
                  'No days recorded in this period. That is not a payout of '
                  'zero: nothing has been marked.',
                )
              else ...<Widget>[
                KeyValue('Workers', '${sheet.workers.length}'),
                KeyValue(
                  'Sheet total',
                  sheet.grandTotalMinor == null
                      ? 'NOT COMPUTED'
                      : formatMoney(sheet.grandTotalMinor!, store.currency),
                  strong: true,
                ),
                Fineprint(sheet.chain.summary),
                const Fineprint(
                  'Worked out by replaying the register. There is no stored '
                  'total anywhere in this tool.',
                ),
              ],
            ],
          ),

          ...sheet.workers.map(
            (w) => _WorkerCard(worker: w, sheet: sheet, store: store),
          ),

          if (sheet.workers.isNotEmpty)
            Section(
              title: 'Hand it over',
              children: <Widget>[
                const Fineprint(kLayoutDisclosure),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _exportText(
                    context,
                    kind: 'payout-sheet',
                    extension: 'txt',
                    range: range,
                    content: payoutSheetText(sheet, siteName: store.siteName),
                    entries: store.register.entries.length,
                  ),
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('Payout sheet as text'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _exportText(
                    context,
                    kind: 'wage-register',
                    extension: 'csv',
                    range: range,
                    content: wageRegisterCsv(sheet),
                    entries: store.register.entries.length,
                  ),
                  icon: const Icon(Icons.table_chart_outlined),
                  label: const Text('Wage register as CSV'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _exportText(
                    context,
                    kind: 'muster-roll',
                    extension: 'csv',
                    range: range,
                    content: musterRollCsv(
                      store.register,
                      range,
                      store.currency,
                    ),
                    entries: store.register.entries.length,
                  ),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('Muster roll as CSV'),
                ),
                const Fineprint(kSyncDisclosure),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _exportText(
    BuildContext context, {
    required String kind,
    required String extension,
    required DayRange range,
    required String content,
    required int entries,
  }) async {
    final store = SiteScope.of(context);
    final name = exportFileName(kind, range, extension);
    final problem = await shareTextFile(
      name,
      content,
      mimeType: extension == 'csv' ? 'text/csv' : 'text/plain',
    );
    await store.noteExport(
      ExportRecord.of(
        kind: kind,
        fileName: name,
        now: DateTime.now(),
        content: content,
        entryCount: entries,
      ),
    );
    if (!context.mounted) return;
    showMessage(
      context,
      problem ??
          'Handed to you as $name. Nothing has been sent anywhere; move the '
              'file yourself.',
      bad: problem != null,
    );
  }
}

class _WorkerCard extends StatelessWidget {
  const _WorkerCard({
    required this.worker,
    required this.sheet,
    required this.store,
  });

  final WorkerPayout worker;
  final PayoutSheet sheet;
  final SiteStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        title: Text(worker.workerName),
        subtitle: Text(
          '${worker.skillLabel} - days worked ${worker.daysWorkedLabel}'
          '${worker.absentDays > 0 ? ', absent ${worker.absentDays}' : ''}',
        ),
        trailing: Text(
          worker.totalMinor == null
              ? 'NOT COMPUTED'
              : formatMinor(worker.totalMinor!, store.currency),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: worker.totalMinor == null ? scheme.error : null,
          ),
        ),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final d in worker.days)
                  KeyValue(
                    '${d.workDate.iso}  ${d.entry.status.label}'
                    '${d.entry.overtimeMinutes > 0 ? ' +${d.entry.overtimeMinutes}min' : ''}',
                    d.totalMinor == null
                        ? d.problems
                              .where((p) => p.blocksTotal)
                              .map((p) => p.tag)
                              .join(', ')
                        : formatMinor(d.totalMinor!, store.currency),
                  ),
                const Divider(),
                KeyValue(
                  'Total',
                  worker.totalMinor == null
                      ? 'NOT COMPUTED'
                      : formatMoney(worker.totalMinor!, store.currency),
                  strong: true,
                ),
                for (final p in worker.problems)
                  Fineprint('${p.tag}: ${p.explanation}'),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _hand(context, copy: true),
                        icon: const Icon(Icons.copy_outlined),
                        label: const Text('Copy'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _hand(context, copy: false),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Share'),
                      ),
                    ),
                  ],
                ),
                const Fineprint(
                  'Prepares the worker\'s own lines for you to send from your '
                  'own phone. This app sends nothing.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _hand(BuildContext context, {required bool copy}) async {
    final store = SiteScope.of(context);
    final text = preparedPayoutMessage(worker, sheet);
    final problem = copy ? await copyText(text) : await shareText(text);
    await store.notePrepared(
      'Payout lines, ${sheet.range.start.iso} to ${sheet.range.end.iso}',
      DateTime.now(),
    );
    if (!context.mounted) return;
    showMessage(
      context,
      problem ?? 'Prepared. It has not been sent: send it yourself.',
      bad: problem != null,
    );
  }
}
