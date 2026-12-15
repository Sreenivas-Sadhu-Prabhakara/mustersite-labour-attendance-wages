/// Wage rates, as the contractor enters them.
///
/// **This tool ships no wage rates and no skill classification.** Minimum wages
/// for building and other construction work vary by state, by zone within a
/// state, by skill category and by notification, and they are revised — in
/// India commonly twice a year with the variable dearness allowance. A rate
/// printed into an app is a wrong rate within months, and a wrong rate in a
/// wage register is somebody's short payment.
///
/// So every rate here is typed in by the contractor against a notification
/// reference the contractor also types in, with the date it takes effect. Until
/// the operator ticks "I have checked this against the current notification",
/// the rate is **unverified** and anything derived from it is stamped DRAFT and
/// cannot be marked paid. The skill category is a free-text label the site
/// already uses ("mason", "helper", "bar bender"); this tool never decides
/// which category a worker falls in.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'day.dart';

/// A rate for one skill label, in force from a date until a later card for the
/// same label supersedes it.
class RateCard {
  const RateCard({
    required this.skillLabel,
    required this.dailyRateMinor,
    required this.effectiveFrom,
    this.overtimeHourMinor,
    this.notificationRef = '',
    this.confirmed = false,
  });

  /// The site's own name for the skill category, e.g. `mason`. Free text.
  final String skillLabel;

  /// Daily wage in minor units. Never defaulted, never guessed.
  final int dailyRateMinor;

  /// Overtime pay per hour in minor units, or null when the site has not
  /// entered one. Null is not zero: see [DayWageProblem] in `wages.dart`.
  ///
  /// Overtime premiums are set by law and by contract and differ between India
  /// and the Philippines, so this tool holds whatever figure the operator
  /// enters and multiplies it out. It does not derive a premium.
  final int? overtimeHourMinor;

  /// First work date this card applies to.
  final Day effectiveFrom;

  /// What the operator typed as the source: a notification number, a circular,
  /// a contract clause. Free text, never parsed, shown as given.
  final String notificationRef;

  /// True only once the operator has confirmed the figure against the current
  /// notification. Until then the rate, and every wage from it, is unverified.
  final bool confirmed;

  RateCard copyWith({bool? confirmed}) => RateCard(
    skillLabel: skillLabel,
    dailyRateMinor: dailyRateMinor,
    overtimeHourMinor: overtimeHourMinor,
    effectiveFrom: effectiveFrom,
    notificationRef: notificationRef,
    confirmed: confirmed ?? this.confirmed,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'skillLabel': skillLabel,
    'dailyRateMinor': dailyRateMinor,
    'overtimeHourMinor': overtimeHourMinor,
    'effectiveFrom': effectiveFrom.iso,
    'notificationRef': notificationRef,
    'confirmed': confirmed,
  };

  static RateCard? fromJson(Map<String, Object?> json) {
    final label = json['skillLabel'];
    final rate = json['dailyRateMinor'];
    final from = json['effectiveFrom'];
    if (label is! String || rate is! int || from is! String) return null;
    final day = Day.parse(from);
    if (day == null) return null;
    final ot = json['overtimeHourMinor'];
    return RateCard(
      skillLabel: label,
      dailyRateMinor: rate,
      overtimeHourMinor: ot is int ? ot : null,
      effectiveFrom: day,
      notificationRef: json['notificationRef'] is String
          ? json['notificationRef']! as String
          : '',
      confirmed: json['confirmed'] == true,
    );
  }
}

/// Normalised form of a skill label, for matching only. Never displayed.
String normaliseSkill(String label) =>
    label.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// What was stamped onto a muster entry at the moment it was written.
///
/// The snapshot is why a rate revision cannot reach backwards. Wages are always
/// replayed from the entries, and each entry carries the rate that was in force
/// for its own work date, so editing the rate book changes future entries only.
class RateSnapshot {
  const RateSnapshot({
    required this.skillLabel,
    required this.dailyRateMinor,
    required this.overtimeHourMinor,
    required this.effectiveFrom,
    required this.notificationRef,
    required this.confirmed,
  });

  /// The snapshot for "no rate was configured for this worker on this day".
  ///
  /// Not a zero rate. A day with this snapshot reports "no rate set" and blocks
  /// the payout sheet; it never contributes 0.00 to a total.
  const RateSnapshot.none({required this.skillLabel})
    : dailyRateMinor = null,
      overtimeHourMinor = null,
      effectiveFrom = '',
      notificationRef = '',
      confirmed = false;

  final String skillLabel;
  final int? dailyRateMinor;
  final int? overtimeHourMinor;

  /// ISO date of the card used, or `''` when there was no card.
  final String effectiveFrom;
  final String notificationRef;
  final bool confirmed;

  bool get hasRate => dailyRateMinor != null;

  factory RateSnapshot.of(RateCard card) => RateSnapshot(
    skillLabel: card.skillLabel,
    dailyRateMinor: card.dailyRateMinor,
    overtimeHourMinor: card.overtimeHourMinor,
    effectiveFrom: card.effectiveFrom.iso,
    notificationRef: card.notificationRef,
    confirmed: card.confirmed,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'skillLabel': skillLabel,
    'dailyRateMinor': dailyRateMinor,
    'overtimeHourMinor': overtimeHourMinor,
    'effectiveFrom': effectiveFrom,
    'notificationRef': notificationRef,
    'confirmed': confirmed,
  };

  static RateSnapshot fromJson(Map<String, Object?> json) {
    final rate = json['dailyRateMinor'];
    final ot = json['overtimeHourMinor'];
    return RateSnapshot(
      skillLabel: json['skillLabel'] is String
          ? json['skillLabel']! as String
          : '',
      dailyRateMinor: rate is int ? rate : null,
      overtimeHourMinor: ot is int ? ot : null,
      effectiveFrom: json['effectiveFrom'] is String
          ? json['effectiveFrom']! as String
          : '',
      notificationRef: json['notificationRef'] is String
          ? json['notificationRef']! as String
          : '',
      confirmed: json['confirmed'] == true,
    );
  }
}

/// Every rate card the site has entered.
class RateBook {
  const RateBook(this.cards);

  const RateBook.empty() : cards = const <RateCard>[];

  final List<RateCard> cards;

  /// The card in force for [skillLabel] on [day], or null when none is.
  ///
  /// "In force" means the card with the latest [RateCard.effectiveFrom] that is
  /// not after [day]. A card dated after the work date is ignored, which is the
  /// whole point: a revision in March does not touch February's register.
  RateCard? cardFor(String skillLabel, Day day) {
    final key = normaliseSkill(skillLabel);
    RateCard? best;
    for (final card in cards) {
      if (normaliseSkill(card.skillLabel) != key) continue;
      if (card.effectiveFrom > day) continue;
      if (best == null || card.effectiveFrom >= best.effectiveFrom) best = card;
    }
    return best;
  }

  /// The snapshot to stamp on an entry for [skillLabel] on [day].
  RateSnapshot snapshotFor(String skillLabel, Day day) {
    final card = cardFor(skillLabel, day);
    return card == null
        ? RateSnapshot.none(skillLabel: skillLabel)
        : RateSnapshot.of(card);
  }

  /// Every distinct skill label the book knows, in the order first seen.
  List<String> get skillLabels {
    final seen = <String>{};
    final out = <String>[];
    for (final card in cards) {
      if (seen.add(normaliseSkill(card.skillLabel))) out.add(card.skillLabel);
    }
    return out;
  }

  /// Cards the operator has not yet confirmed against a notification.
  List<RateCard> get unconfirmed =>
      cards.where((c) => !c.confirmed).toList(growable: false);

  /// All history for one skill label, newest effective date first.
  List<RateCard> historyFor(String skillLabel) {
    final key = normaliseSkill(skillLabel);
    final out = cards
        .where((c) => normaliseSkill(c.skillLabel) == key)
        .toList();
    out.sort((a, b) => b.effectiveFrom.compareTo(a.effectiveFrom));
    return out;
  }

  /// Adds a card. An existing card for the same label and the same effective
  /// date is replaced, because two rates cannot both be in force from one day.
  ///
  /// The rate book is **not** the register: it is reference data, it may be
  /// corrected, and nothing in it is append-only. The register is protected by
  /// the snapshot on each entry instead.
  RateBook withCard(RateCard card) {
    final key = normaliseSkill(card.skillLabel);
    final kept =
        cards
            .where(
              (c) =>
                  normaliseSkill(c.skillLabel) != key ||
                  c.effectiveFrom != card.effectiveFrom,
            )
            .toList()
          ..add(card);
    return RateBook(kept);
  }

  RateBook withoutCard(String skillLabel, Day effectiveFrom) {
    final key = normaliseSkill(skillLabel);
    return RateBook(
      cards
          .where(
            (c) =>
                normaliseSkill(c.skillLabel) != key ||
                c.effectiveFrom != effectiveFrom,
          )
          .toList(),
    );
  }

  /// Marks one card confirmed against its notification.
  RateBook confirming(String skillLabel, Day effectiveFrom) {
    final key = normaliseSkill(skillLabel);
    return RateBook(
      cards
          .map(
            (c) =>
                normaliseSkill(c.skillLabel) == key &&
                    c.effectiveFrom == effectiveFrom
                ? c.copyWith(confirmed: true)
                : c,
          )
          .toList(),
    );
  }

  List<Map<String, Object?>> toJson() =>
      cards.map((c) => c.toJson()).toList(growable: false);

  static RateBook fromJson(Object? json) {
    if (json is! List) return const RateBook.empty();
    final out = <RateCard>[];
    for (final item in json) {
      if (item is Map<String, Object?>) {
        final card = RateCard.fromJson(item);
        if (card != null) out.add(card);
      }
    }
    return RateBook(out);
  }
}
