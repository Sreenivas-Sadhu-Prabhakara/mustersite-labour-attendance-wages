/// The first screen: what the site looks like today, and everything that is
/// wrong with the register, at the top, before any number.
library;

import 'package:flutter/material.dart';

import '../domain/day.dart';
import '../domain/muster.dart';
import '../domain/wages.dart';
import 'about_screen.dart';
import 'app_scope.dart';
import 'mark_screen.dart';
import 'payout_screen.dart';
import 'rates_screen.dart';
import 'register_screen.dart';
import 'roster_screen.dart';
import 'transfer_screen.dart';
import 'widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Day _day = Day.fromDateTime(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final gangs = store.roster.gangs;
    final chain = store.register.verify();
    final clashes = findGangClashes(store.register);
    final today = Day.fromDateTime(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text(store.siteName.isEmpty ? 'MusterSite' : store.siteName),
        actions: <Widget>[
          IconButton(
            tooltip: 'About this tool',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          if (store.loadProblem.isNotEmpty)
            Notice(
              level: NoticeLevel.stop,
              title: 'The saved register could not be read',
              text: store.loadProblem,
            ),
          if (!store.storageAvailable)
            Notice(
              level: NoticeLevel.stop,
              title: 'Nothing is being saved on this device',
              text: store.storageProblem,
            ),
          if (store.storageAvailable && store.saveFailed)
            Notice(
              level: NoticeLevel.stop,
              title: 'The last write did not land',
              text:
                  'Something was recorded but could not be written to this '
                  'device. Treat the register as incomplete until a later '
                  'entry saves successfully.',
            ),
          if (!chain.ok)
            Notice(
              level: NoticeLevel.stop,
              title: 'The register chain is broken',
              text:
                  '${chain.summary} Nothing can be paid from this register '
                  'until this is explained.',
              action: OutlinedButton(
                onPressed: () => _open(const RegisterScreen()),
                child: const Text('Open the register'),
              ),
            ),
          if (clashes.isNotEmpty)
            Notice(
              level: NoticeLevel.stop,
              title: '${clashes.length} day(s) claimed by two gangs',
              text: clashes.map((c) => c.summary).join('\n\n'),
            ),
          if (store.rates.unconfirmed.isNotEmpty)
            Notice(
              title:
                  '${store.rates.unconfirmed.length} rate(s) not confirmed '
                  'against a notification',
              text:
                  'Wages worked out from them are drafts and cannot be paid '
                  'against. Open Rates and confirm each figure against the '
                  'current notification for your state or region.',
              action: OutlinedButton(
                onPressed: () => _open(const RatesScreen()),
                child: const Text('Open rates'),
              ),
            ),
          if (store.rates.cards.isEmpty)
            const Notice(
              level: NoticeLevel.info,
              title: 'No wage rates have been entered',
              text:
                  'This tool ships none. Attendance can be marked without '
                  'them, and each day will say NO RATE SET until a rate is '
                  'entered for that skill label with the date it takes effect.',
            ),

          _DayPicker(
            day: _day,
            today: today,
            onPick: (d) => setState(() => _day = d),
          ),

          if (gangs.isEmpty)
            const Notice(
              level: NoticeLevel.info,
              title: 'No gangs yet',
              text:
                  'Add a gang and the workers in it, then mark the day. A '
                  'worker needs a skill label that matches a rate card for a '
                  'wage to be worked out.',
            )
          else
            ...gangs.map((gang) {
              final roster = store.roster.workersInGang(gang.id).length;
              final count = GangDayCount.of(
                store.register,
                gang.id,
                _day,
                roster,
              );
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
                  title: Text(gang.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (gang.gangerName.isNotEmpty)
                        Text('Ganger: ${gang.gangerName}'),
                      Text(
                        'Full ${count.full} / Half ${count.half} / '
                        'Absent ${count.absent} / No work ${count.noWork}',
                      ),
                      if (count.unmarked > 0)
                        Text(
                          'Not yet marked: ${count.unmarked} of $roster',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (roster == 0) const Text('No workers on this gang'),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(MarkScreen(gangId: gang.id, day: _day)),
                ),
              );
            }),

          Section(
            title: 'Register and wages',
            children: <Widget>[
              _NavTile(
                icon: Icons.payments_outlined,
                title: 'Payout sheet',
                subtitle: 'Replayed from the register for a payout period',
                onTap: () => _open(PayoutScreen(anchor: _day)),
              ),
              _NavTile(
                icon: Icons.menu_book_outlined,
                title: 'Muster roll',
                subtitle:
                    '${store.register.entries.length} entries, append only, '
                    '${chain.ok ? 'chain intact' : 'CHAIN BROKEN'}',
                onTap: () => _open(const RegisterScreen()),
              ),
              _NavTile(
                icon: Icons.price_change_outlined,
                title: 'Rates',
                subtitle: store.rates.cards.isEmpty
                    ? 'None entered'
                    : '${store.rates.cards.length} card(s), '
                          '${store.rates.unconfirmed.length} unconfirmed',
                onTap: () => _open(const RatesScreen()),
              ),
              _NavTile(
                icon: Icons.groups_outlined,
                title: 'Gangs and workers',
                subtitle:
                    '${store.roster.gangs.length} gang(s), '
                    '${store.roster.workers.where((w) => w.active).length} '
                    'worker(s)',
                onTap: () => _open(const RosterScreen()),
              ),
              _NavTile(
                icon: Icons.import_export,
                title: 'Export and import',
                subtitle: 'Files you move yourself. There is no sync.',
                onTap: () => _open(const TransferScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _DayPicker extends StatelessWidget {
  const _DayPicker({
    required this.day,
    required this.today,
    required this.onPick,
  });

  final Day day;
  final Day today;
  final ValueChanged<Day> onPick;

  @override
  Widget build(BuildContext context) {
    return Section(
      title: 'Work date',
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton.filledTonal(
              onPressed: () => onPick(day.addDays(-1)),
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous day',
            ),
            Expanded(
              child: Text(
                day.label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton.filledTonal(
              onPressed: day >= today ? null : () => onPick(day.addDays(1)),
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Next day',
            ),
          ],
        ),
        if (day < today)
          const Fineprint(
            'You are marking an earlier day. The register will record the time '
            'you write the entry as well as the day it is about, and will mark '
            'it a late entry. A day in the future cannot be marked at all.',
          ),
      ],
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
