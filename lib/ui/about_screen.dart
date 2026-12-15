/// What this tool is, what it is not, and the site settings.
library;

import 'package:flutter/material.dart';

import '../domain/disclosures.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('About MusterSite')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          const Section(
            title: 'What it does',
            children: <Widget>[
              Text(
                'It keeps the daily muster roll and the wage register for a '
                'construction site: who was in which gang, which days were '
                'full, half, absent or on site with no work given, and what '
                'that comes to at the rates you entered. It works with no '
                'signal, because that is the normal case on a site.',
              ),
              Fineprint(
                'Wages are worked out by replaying the register. Each entry '
                'carries the rate that was in force on its own work date, so a '
                'revision entered later cannot rewrite a wage already '
                'recorded.',
              ),
            ],
          ),
          const Section(
            title: 'What a photo proves',
            children: <Widget>[Text(kPhotoEvidence)],
          ),
          const Section(
            title: 'What this tool does not do',
            children: <Widget>[
              Text(
                'It does not know any wage rate. It does not classify a worker '
                'into a skill category. It does not reproduce any prescribed '
                'register or form. It does not sync, send a message, or make '
                'a network call of any kind. It does not make anyone '
                'compliant with anything.',
              ),
              Fineprint(kLayoutDisclosure),
              Fineprint(kStatutoryNote),
            ],
          ),
          Section(
            title: 'Where the data is',
            children: <Widget>[
              Text(store.storageLocation),
              const Fineprint(
                'Worker names, photographs and wage figures stay in that one '
                'file, in this app\'s own private storage. Anyone who can '
                'unlock this phone, or who takes a backup of it, can read '
                'them. Nothing is sent anywhere by this app.',
              ),
              if (!store.storageAvailable)
                Notice(level: NoticeLevel.stop, text: store.storageProblem),
            ],
          ),
          _Settings(),
          const Section(
            title: 'Part of Open MSME',
            children: <Widget>[
              Text(
                'Open MSME is a set of small, free tools for micro and small '
                'businesses in India and the Philippines. For attendance on a '
                'skilling or TVET batch, with QR and geofence check-in, see '
                'the sibling tool audit-grade-attendance-qr-selfie instead; '
                'this one is for site labour and wages.',
              ),
              Fineprint('Hub: sreenivas-sadhu-prabhakara.github.io/openmsme/'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Settings extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    return Section(
      title: 'Site settings',
      children: <Widget>[
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Site name'),
          subtitle: Text(store.siteName.isEmpty ? 'Not set' : store.siteName),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editName(context),
        ),
        DropdownButtonFormField<Currency>(
          initialValue: store.currency,
          decoration: const InputDecoration(labelText: 'Currency'),
          items: Currency.values
              .map(
                (c) => DropdownMenuItem<Currency>(
                  value: c,
                  child: Text('${c.code} (held in whole ${c.minorName})'),
                ),
              )
              .toList(),
          onChanged: (c) => store.saveSettings(currency: c),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: store.weekStartWeekday,
          decoration: const InputDecoration(labelText: 'Payout week starts on'),
          items: const <DropdownMenuItem<int>>[
            DropdownMenuItem<int>(
              value: DateTime.monday,
              child: Text('Monday'),
            ),
            DropdownMenuItem<int>(
              value: DateTime.tuesday,
              child: Text('Tuesday'),
            ),
            DropdownMenuItem<int>(
              value: DateTime.wednesday,
              child: Text('Wednesday'),
            ),
            DropdownMenuItem<int>(
              value: DateTime.thursday,
              child: Text('Thursday'),
            ),
            DropdownMenuItem<int>(
              value: DateTime.friday,
              child: Text('Friday'),
            ),
            DropdownMenuItem<int>(
              value: DateTime.saturday,
              child: Text('Saturday'),
            ),
            DropdownMenuItem<int>(
              value: DateTime.sunday,
              child: Text('Sunday'),
            ),
          ],
          onChanged: (d) => store.saveSettings(weekStartWeekday: d),
        ),
        const Fineprint(
          'The currency changes how amounts are shown and grouped. It does not '
          'convert anything already recorded.',
        ),
      ],
    );
  }

  Future<void> _editName(BuildContext context) async {
    final store = SiteScope.of(context);
    final controller = TextEditingController(text: store.siteName);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Site name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name of this site'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved ?? false) await store.saveSettings(siteName: controller.text);
    controller.dispose();
  }
}
