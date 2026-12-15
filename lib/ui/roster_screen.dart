/// Gangs and the workers in them.
///
/// The roster is reference data: it can be corrected, because names get spelled
/// wrong and gangs get reorganised. Nothing here touches the register, which
/// snapshots the name, gang and skill label onto every entry as they stood when
/// the entry was written.
library;

import 'package:flutter/material.dart';

import '../domain/roster.dart';
import 'app_scope.dart';
import 'widgets.dart';

class RosterScreen extends StatelessWidget {
  const RosterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = SiteScope.of(context);
    final gangs = store.roster.gangs;

    return Scaffold(
      appBar: AppBar(title: const Text('Gangs and workers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editGang(context, null),
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Add gang'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: <Widget>[
          const Notice(
            level: NoticeLevel.info,
            title: 'Worker names are personal data',
            text:
                'They stay in this app\'s own file on this device. Nothing is '
                'sent anywhere. The skill label here is matched against the '
                'rate book, so it must be spelled the same way as the rate '
                'card for a wage to be worked out.',
          ),
          if (gangs.isEmpty)
            const Notice(
              level: NoticeLevel.info,
              text: 'No gangs yet. Add one to start.',
            ),
          ...gangs.map((gang) {
            final workers = store.roster.workers
                .where((w) => w.gangId == gang.id)
                .toList();
            return Section(
              title: gang.name,
              trailing: Wrap(
                children: <Widget>[
                  IconButton(
                    tooltip: 'Rename gang',
                    onPressed: () => _editGang(context, gang),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Add worker',
                    onPressed: () => _editWorker(context, null, gang.id),
                    icon: const Icon(Icons.person_add_alt),
                  ),
                ],
              ),
              children: <Widget>[
                if (gang.gangerName.isNotEmpty)
                  Text('Ganger: ${gang.gangerName}'),
                if (workers.isEmpty) const Text('No workers yet'),
                ...workers.map(
                  (w) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      w.active ? w.name : '${w.name} (off the roster)',
                    ),
                    subtitle: Text(
                      <String>[
                        if (w.code.isNotEmpty) 'No. ${w.code}',
                        w.skillLabel.isEmpty
                            ? 'NO SKILL LABEL - no wage can be worked out'
                            : w.skillLabel,
                      ].join(' - '),
                    ),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _editWorker(context, w, gang.id),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Future<void> _editGang(BuildContext context, Gang? gang) async {
    final store = SiteScope.of(context);
    final name = TextEditingController(text: gang?.name ?? '');
    final ganger = TextEditingController(text: gang?.gangerName ?? '');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _SheetForm(
        title: gang == null ? 'Add gang' : 'Edit gang',
        fields: <Widget>[
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Gang name'),
          ),
          TextField(
            controller: ganger,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Ganger or mestri (optional)',
            ),
          ),
        ],
        onSave: () => name.text.trim().isEmpty ? 'A gang needs a name.' : null,
      ),
    );
    if (saved ?? false) {
      await store.saveGang(
        Gang(
          id: gang?.id ?? store.roster.nextId('g'),
          name: name.text.trim(),
          gangerName: ganger.text.trim(),
        ),
      );
    }
    name.dispose();
    ganger.dispose();
  }

  Future<void> _editWorker(
    BuildContext context,
    Worker? worker,
    String gangId,
  ) async {
    final store = SiteScope.of(context);
    final name = TextEditingController(text: worker?.name ?? '');
    final code = TextEditingController(text: worker?.code ?? '');
    final skill = TextEditingController(text: worker?.skillLabel ?? '');
    var active = worker?.active ?? true;
    var gang = worker?.gangId ?? gangId;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => _SheetForm(
          title: worker == null ? 'Add worker' : 'Edit worker',
          note:
              'Do not enter an Aadhaar, UAN, PhilSys or any other national '
              'number. This tool has no use for one. The number field is for '
              'your own badge or token.',
          fields: <Widget>[
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: code,
              decoration: const InputDecoration(
                labelText: 'Badge or token number (optional)',
              ),
            ),
            TextField(
              controller: skill,
              decoration: const InputDecoration(
                labelText: 'Skill label, as your rate card spells it',
                helperText:
                    'For example mason, helper, bar bender. This tool does '
                    'not classify anyone.',
                helperMaxLines: 3,
              ),
            ),
            DropdownButtonFormField<String>(
              initialValue: gang,
              decoration: const InputDecoration(labelText: 'Gang'),
              items: store.roster.gangs
                  .map(
                    (g) => DropdownMenuItem<String>(
                      value: g.id,
                      child: Text(g.name),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setSheetState(() => gang = v ?? gang),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: active,
              onChanged: (v) => setSheetState(() => active = v),
              title: const Text('On the roster'),
              subtitle: const Text(
                'Turning this off hides the worker from marking. Their past '
                'entries stay in the register.',
              ),
            ),
          ],
          onSave: () =>
              name.text.trim().isEmpty ? 'A worker needs a name.' : null,
        ),
      ),
    );
    if (saved ?? false) {
      await store.saveWorker(
        Worker(
          id: worker?.id ?? store.roster.nextId('w'),
          name: name.text.trim(),
          gangId: gang,
          skillLabel: skill.text.trim(),
          code: code.text.trim(),
          active: active,
        ),
      );
    }
    name.dispose();
    code.dispose();
    skill.dispose();
  }
}

/// A bottom-sheet form with a save button that can refuse.
class _SheetForm extends StatefulWidget {
  const _SheetForm({
    required this.title,
    required this.fields,
    required this.onSave,
    this.note = '',
  });

  final String title;
  final List<Widget> fields;
  final String note;

  /// Returns a problem to show, or null to save.
  final String? Function() onSave;

  @override
  State<_SheetForm> createState() => _SheetFormState();
}

class _SheetFormState extends State<_SheetForm> {
  String _problem = '';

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
              widget.title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            if (widget.note.isNotEmpty) Fineprint(widget.note),
            const SizedBox(height: 12),
            for (final field in widget.fields) ...<Widget>[
              field,
              const SizedBox(height: 12),
            ],
            if (_problem.isNotEmpty)
              Notice(level: NoticeLevel.stop, text: _problem),
            FilledButton(
              onPressed: () {
                final problem = widget.onSave();
                if (problem != null) {
                  setState(() => _problem = problem);
                  return;
                }
                Navigator.of(context).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
