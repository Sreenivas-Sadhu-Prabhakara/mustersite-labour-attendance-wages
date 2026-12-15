/// Moving the register between devices, which is a file the supervisor carries,
/// not a sync.
library;

import 'package:flutter/material.dart';

import '../data/share_out.dart';
import '../domain/day.dart';
import '../domain/disclosures.dart';
import '../domain/export.dart';
import 'app_scope.dart';
import 'widgets.dart';

class TransferScreen extends StatefulWidget {
  const TransferScreen({super.key});

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  final TextEditingController _paste = TextEditingController();
  ImportReport? _report;

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final report = _report;

    return Scaffold(
      appBar: AppBar(title: const Text('Export and import')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          const Notice(
            level: NoticeLevel.stop,
            title: 'There is no sync, and there is no server',
            text: kSyncDisclosure,
          ),
          Section(
            title: 'Send this register out',
            children: <Widget>[
              const Fineprint(
                'Writes the whole register, hashes and all, as one file. '
                'Another device can check the chain rather than trust the '
                'file. Entries are never merged into another book: each '
                'device\'s book stays its own chain.',
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _exportRegister(context),
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Export the register file'),
              ),
            ],
          ),
          Section(
            title: 'Take a register in',
            children: <Widget>[
              const Fineprint(
                'Paste the contents of a register file from another device. '
                'Nothing is added until you have seen what it holds and the '
                'chain has been checked.',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _paste,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Register file contents',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => setState(
                  () => _report = readRegisterJson(_paste.text, store.register),
                ),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Check this file'),
              ),
              if (report != null) ...<Widget>[
                const SizedBox(height: 8),
                Notice(
                  level: report.ok ? NoticeLevel.info : NoticeLevel.stop,
                  title: report.ok
                      ? 'The file checks out'
                      : 'Do not import this file',
                  text: report.summary,
                ),
                if (report.ok && report.newEntries > 0)
                  FilledButton(
                    onPressed: () => _import(context, report),
                    child: Text('Add ${report.newEntries} entries'),
                  ),
              ],
            ],
          ),
          Section(
            title: 'Files handed over',
            children: <Widget>[
              if (store.exports.isEmpty)
                const Text('Nothing has been exported from this device yet.')
              else
                for (final e in store.exports.take(10))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.fileName),
                    subtitle: Text(
                      '${e.atUtc} UTC, ${e.entryCount} entries in the register '
                      'at the time. sha256 ${e.sha256.substring(0, 16)}...',
                    ),
                  ),
              const Fineprint(
                'This is a list of files this app handed to you. It is not a '
                'list of files that reached anybody.',
              ),
            ],
          ),
          Section(
            title: 'Messages prepared',
            children: <Widget>[
              if (store.messages.isEmpty)
                const Text('No messages have been prepared yet.')
              else
                for (final m in store.messages.take(10))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.label),
                    subtitle: Text('${m.preparedAtUtc} UTC - ${m.status}'),
                    trailing: m.sentByUser
                        ? const Icon(Icons.check)
                        : TextButton(
                            onPressed: () =>
                                store.markMessageSent(m.id, DateTime.now()),
                            child: const Text('I sent it'),
                          ),
                  ),
              const Fineprint(
                'This app has never sent a message. "Sent" here means you told '
                'it you sent one.',
              ),
            ],
          ),
          Section(
            title: 'Where this register lives',
            children: <Widget>[
              Text(store.storageLocation),
              Fineprint('This device\'s book id is ${store.bookId}.'),
              if (!store.storageAvailable)
                Notice(level: NoticeLevel.stop, text: store.storageProblem),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _exportRegister(BuildContext context) async {
    final store = SiteScope.of(context);
    final now = DateTime.now();
    final content = exportRegisterJson(
      store.register,
      now: now,
      currency: store.currency,
      siteName: store.siteName,
    );
    final entries = store.register.entries;
    final range = entries.isEmpty
        ? DayRange(Day.fromDateTime(now), Day.fromDateTime(now))
        : DayRange(
            entries.map((e) => e.workDate).reduce((a, b) => a <= b ? a : b),
            entries.map((e) => e.workDate).reduce((a, b) => a >= b ? a : b),
          );
    final name = exportFileName('register', range, 'json');
    final problem = await shareTextFile(
      name,
      content,
      mimeType: 'application/json',
    );
    await store.noteExport(
      ExportRecord.of(
        kind: 'register-file',
        fileName: name,
        now: now,
        content: content,
        entryCount: entries.length,
      ),
    );
    if (!context.mounted) return;
    showMessage(
      context,
      problem ??
          'Handed to you as $name. It has not been sent or synced anywhere.',
      bad: problem != null,
    );
  }

  Future<void> _import(BuildContext context, ImportReport report) async {
    final store = SiteScope.of(context);
    final ok = await confirm(
      context,
      title: 'Add these entries',
      body:
          '${report.newEntries} entries from another device will be added to '
          'this one, as their own book with their own chain. Nothing already '
          'here is changed. If a worker turns out to be marked in two gangs on '
          'one day, the payout sheet will refuse to total that day until you '
          'reconcile it with a correction.',
      yes: 'Add them',
    );
    if (!ok) return;
    await store.importEntries(report.entries);
    if (!context.mounted) return;
    setState(() {
      _report = null;
      _paste.clear();
    });
    showMessage(context, 'Added. The chain of each book is checked on sight.');
  }
}
