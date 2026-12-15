/// The few pieces every screen uses.
library;

import 'package:flutter/material.dart';

/// How loud a notice is. [NoticeLevel.stop] is for the things that must not be
/// mistaken for a working register.
enum NoticeLevel { stop, warn, info }

/// A coloured notice. Used for every "this is not what it looks like" message
/// in the app, so they all read the same way.
class Notice extends StatelessWidget {
  const Notice({
    required this.text,
    this.level = NoticeLevel.warn,
    this.title = '',
    this.action,
    super.key,
  });

  final String text;
  final String title;
  final NoticeLevel level;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color bg, Color fg, IconData icon) = switch (level) {
      NoticeLevel.stop => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        Icons.report_gmailerrorred_outlined,
      ),
      NoticeLevel.warn => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
        Icons.warning_amber_outlined,
      ),
      NoticeLevel.info => (
        scheme.surfaceContainerHighest,
        scheme.onSurface,
        Icons.info_outline,
      ),
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title.isNotEmpty)
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w700, color: fg),
                  ),
                Text(text, style: TextStyle(color: fg, height: 1.35)),
                if (action != null) ...<Widget>[
                  const SizedBox(height: 8),
                  action!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A card with a heading, used for every block of content.
class Section extends StatelessWidget {
  const Section({
    required this.title,
    required this.children,
    this.trailing,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Small grey explanatory text, for the sentences that qualify a number.
class Fineprint extends StatelessWidget {
  const Fineprint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.35),
    ),
  );
}

/// A label and value on one line, for counts and totals.
class KeyValue extends StatelessWidget {
  const KeyValue(this.label, this.value, {this.strong = false, super.key});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: Text(label)),
        const SizedBox(width: 8),
        Text(
          value,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
            fontSize: strong ? 17 : null,
          ),
        ),
      ],
    ),
  );
}

/// Shows a message at the bottom of the screen. Used for every refusal, so a
/// refused entry is never silent.
void showMessage(BuildContext context, String text, {bool bad = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        duration: Duration(seconds: bad ? 8 : 3),
        backgroundColor: bad ? scheme.error : null,
        showCloseIcon: true,
      ),
    );
}

/// Asks the user a yes/no question before something that cannot be undone.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  String yes = 'Yes',
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return answer ?? false;
}
