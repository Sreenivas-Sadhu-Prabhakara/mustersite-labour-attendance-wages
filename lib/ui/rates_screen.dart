/// The rate book: the rates the contractor types in, with the notification
/// they came from and the date they take effect.
library;

import 'package:flutter/material.dart';

import '../domain/day.dart';
import '../domain/disclosures.dart';
import '../domain/money.dart';
import '../domain/rates.dart';
import 'app_scope.dart';
import 'widgets.dart';

class RatesScreen extends StatelessWidget {
  const RatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final labels = store.rates.skillLabels;

    return Scaffold(
      appBar: AppBar(title: const Text('Rates')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addCard(context, ''),
        icon: const Icon(Icons.add),
        label: const Text('Add a rate'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: <Widget>[
          const Notice(
            level: NoticeLevel.stop,
            title: 'This tool ships no wage rates',
            text: kRateDisclosure,
          ),
          if (store.rates.unconfirmed.isNotEmpty)
            Notice(
              title:
                  '${store.rates.unconfirmed.length} rate(s) not yet confirmed',
              text:
                  'A payout sheet that uses an unconfirmed rate is stamped '
                  'DRAFT and cannot be paid against. Confirm each figure '
                  'against the notification it came from.',
            ),
          if (labels.isEmpty)
            const Notice(
              level: NoticeLevel.info,
              text:
                  'No rates entered. Until a rate exists for a skill label, '
                  'every day marked for a worker with that label will say NO '
                  'RATE SET and no wage will be worked out. That is '
                  'deliberate: a zero would look like a wage of nothing.',
            ),
          ...labels.map((label) {
            final history = store.rates.historyFor(label);
            return Section(
              title: label,
              trailing: IconButton(
                tooltip: 'Add a revision for this label',
                onPressed: () => _addCard(context, label),
                icon: const Icon(Icons.add),
              ),
              children: <Widget>[
                for (final card in history) ...<Widget>[
                  KeyValue(
                    'From ${card.effectiveFrom.iso}',
                    formatMoney(card.dailyRateMinor, store.currency),
                    strong: true,
                  ),
                  if (card.overtimeHourMinor != null)
                    KeyValue(
                      'Overtime an hour',
                      formatMoney(card.overtimeHourMinor!, store.currency),
                    )
                  else
                    const Fineprint(
                      'No overtime rate entered. A day with overtime minutes '
                      'on it will not total until one is.',
                    ),
                  Fineprint(
                    card.notificationRef.isEmpty
                        ? 'No notification reference entered.'
                        : 'Source as entered: ${card.notificationRef}',
                  ),
                  if (card.confirmed)
                    const Fineprint('Confirmed against the notification.')
                  else
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'UNVERIFIED',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _confirm(context, card),
                          child: const Text('I checked it'),
                        ),
                      ],
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _remove(context, card),
                      child: const Text('Remove this card'),
                    ),
                  ),
                  const Divider(),
                ],
              ],
            );
          }),
          const Section(
            title: 'How a rate reaches a wage',
            children: <Widget>[
              Fineprint(
                'A day is paid at the card in force on that work date: the '
                'latest card whose effective date is not after it. The figure '
                'is copied onto the entry when the day is marked, so entering '
                'a revision later never rewrites a wage already recorded. A '
                'half day is half the daily rate, rounded up to the paise or '
                'centavo, so the rounding goes to the worker.',
              ),
              Fineprint(kStatutoryNote),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(BuildContext context, RateCard card) async {
    final store = SiteScope.of(context);
    final ok = await confirm(
      context,
      title: 'Confirm this rate',
      body:
          'You are saying that ${formatMoney(card.dailyRateMinor, store.currency)} '
          'a day for "${card.skillLabel}" from ${card.effectiveFrom.iso} '
          'matches the current notification for this site. Wages worked out '
          'from it will stop being marked DRAFT.',
      yes: 'I have checked it',
    );
    if (ok) {
      await store.confirmRateCard(card.skillLabel, card.effectiveFrom);
    }
  }

  Future<void> _remove(BuildContext context, RateCard card) async {
    final store = SiteScope.of(context);
    final ok = await confirm(
      context,
      title: 'Remove this rate card',
      body:
          'Days already recorded keep the rate that was copied onto them, so '
          'removing this card cannot change a wage already in the register. It '
          'only affects days marked from now on.',
      yes: 'Remove',
    );
    if (ok) await store.removeRateCard(card.skillLabel, card.effectiveFrom);
  }

  Future<void> _addCard(BuildContext context, String label) async {
    final store = SiteScope.of(context);
    final skill = TextEditingController(text: label);
    final rate = TextEditingController();
    final overtime = TextEditingController();
    final ref = TextEditingController();
    var from = Day.fromDateTime(DateTime.now());
    var problem = '';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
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
                const Text(
                  'Add a rate',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const Fineprint(
                  'Take the figure from the notification in force for your '
                  'state, zone and skill category. This tool cannot tell you '
                  'what it is and will not guess.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: skill,
                  decoration: const InputDecoration(
                    labelText: 'Skill label, spelled as on the roster',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: rate,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Daily rate in ${store.currency.code}',
                    helperText:
                        'Held as whole ${store.currency.minorName}, never as a '
                        'decimal that can drift.',
                    helperMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: overtime,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText:
                        'Overtime per hour in ${store.currency.code} (optional)',
                    helperText:
                        'The overtime premium is set by law and by contract '
                        'and differs between India and the Philippines. Enter '
                        'the figure that applies to you; this tool derives no '
                        'premium of its own.',
                    helperMaxLines: 4,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ref,
                  decoration: const InputDecoration(
                    labelText: 'Notification or circular reference',
                    helperText:
                        'Whatever identifies the source you took the figure '
                        'from. Stored and shown exactly as typed.',
                    helperMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('In force from'),
                  subtitle: Text(from.label),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: from.asDateTime,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setSheetState(() => from = Day.fromDateTime(picked));
                    }
                  },
                ),
                if (problem.isNotEmpty)
                  Notice(level: NoticeLevel.stop, text: problem),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () {
                    final minor = parseMinor(rate.text);
                    final otText = overtime.text.trim();
                    final ot = otText.isEmpty ? null : parseMinor(otText);
                    final messages = <String>[
                      if (skill.text.trim().isEmpty)
                        'A rate needs the skill label it applies to.',
                      if (minor == null)
                        'The daily rate must be an amount such as 625 or '
                            '625.50, with at most two decimals.',
                      if (otText.isNotEmpty && ot == null)
                        'The overtime rate must be an amount such as 100 or '
                            '100.50, or left empty.',
                    ];
                    if (messages.isNotEmpty) {
                      setSheetState(() => problem = messages.join(' '));
                      return;
                    }
                    Navigator.of(context).pop(true);
                  },
                  child: const Text('Save as unverified'),
                ),
                const Fineprint(
                  'It is saved unverified. Confirm it against the '
                  'notification on the rates screen before paying against it.',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved ?? false) {
      final otText = overtime.text.trim();
      await store.saveRateCard(
        RateCard(
          skillLabel: skill.text.trim(),
          dailyRateMinor: parseMinor(rate.text)!,
          overtimeHourMinor: otText.isEmpty ? null : parseMinor(otText),
          effectiveFrom: from,
          notificationRef: ref.text.trim(),
        ),
      );
    }
    skill.dispose();
    rate.dispose();
    overtime.dispose();
    ref.dispose();
  }
}
