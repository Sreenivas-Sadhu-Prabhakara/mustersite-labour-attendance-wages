/// Messages this tool has prepared, and whether the supervisor says they sent
/// them.
///
/// The tool never sends anything. It writes a message, hands it to the share
/// sheet or the clipboard, and records that it was **prepared**. Only the
/// supervisor can mark it sent, from their own knowledge of having sent it.
/// Nothing in the app is ever shown as sent, delivered or synced on the
/// strength of the app's own action.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// One prepared message.
class PreparedMessage {
  const PreparedMessage({
    required this.id,
    required this.label,
    required this.preparedAtUtc,
    this.markedSentAtUtc = '',
  });

  final String id;

  /// What it was about, e.g. `Gang A attendance 2026-12-01`. No message body is
  /// kept: the body would hold worker names for no reason once it is handed
  /// over.
  final String label;

  final String preparedAtUtc;

  /// When the supervisor said they had sent it. Empty means "prepared only".
  final String markedSentAtUtc;

  bool get sentByUser => markedSentAtUtc.isNotEmpty;

  /// The only wording allowed for this state anywhere in the app.
  String get status =>
      sentByUser ? 'Marked sent by you' : 'Prepared, not sent by this app';

  PreparedMessage markedSent(DateTime now) => PreparedMessage(
    id: id,
    label: label,
    preparedAtUtc: preparedAtUtc,
    markedSentAtUtc: now.toUtc().toIso8601String(),
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'label': label,
    'preparedAtUtc': preparedAtUtc,
    'markedSentAtUtc': markedSentAtUtc,
  };

  static PreparedMessage? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final label = json['label'];
    if (id is! String || label is! String) return null;
    return PreparedMessage(
      id: id,
      label: label,
      preparedAtUtc: json['preparedAtUtc'] is String
          ? json['preparedAtUtc']! as String
          : '',
      markedSentAtUtc: json['markedSentAtUtc'] is String
          ? json['markedSentAtUtc']! as String
          : '',
    );
  }
}
