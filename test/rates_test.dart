import 'package:flutter_test/flutter_test.dart';
import 'package:mustersite/domain/day.dart';
import 'package:mustersite/domain/rates.dart';

RateCard card(
  String skill,
  int rate,
  Day from, {
  bool confirmed = false,
  int? ot,
}) => RateCard(
  skillLabel: skill,
  dailyRateMinor: rate,
  overtimeHourMinor: ot,
  effectiveFrom: from,
  notificationRef: confirmed ? 'entered by site office' : '',
  confirmed: confirmed,
);

void main() {
  test('the book ships empty: this tool holds no rates of its own', () {
    expect(const RateBook.empty().cards, isEmpty);
    expect(const RateBook.empty().skillLabels, isEmpty);
  });

  group('which rate is in force', () {
    final book = RateBook(<RateCard>[
      card('mason', 62500, const Day(2026, 11, 1), confirmed: true),
      card('mason', 70000, const Day(2026, 12, 3), confirmed: true),
      card('helper', 48000, const Day(2026, 11, 1), confirmed: true),
    ]);

    test('the latest card not after the work date', () {
      expect(
        book.cardFor('mason', const Day(2026, 12, 2))!.dailyRateMinor,
        62500,
      );
      expect(
        book.cardFor('mason', const Day(2026, 12, 3))!.dailyRateMinor,
        70000,
        reason: 'the day it takes effect is included',
      );
      expect(
        book.cardFor('mason', const Day(2026, 12, 9))!.dailyRateMinor,
        70000,
      );
    });

    test('a day before any card has no rate, not a zero rate', () {
      expect(book.cardFor('mason', const Day(2026, 10, 31)), isNull);
      final snap = book.snapshotFor('mason', const Day(2026, 10, 31));
      expect(snap.hasRate, isFalse);
      expect(snap.dailyRateMinor, isNull);
    });

    test('a skill label the book has never seen has no rate', () {
      final snap = book.snapshotFor('bar bender', const Day(2026, 12, 1));
      expect(snap.hasRate, isFalse);
      expect(snap.skillLabel, 'bar bender');
    });

    test('matching ignores case and spacing, display keeps what was typed', () {
      expect(book.cardFor('  MASON ', const Day(2026, 12, 1)), isNotNull);
      expect(book.skillLabels, contains('mason'));
    });
  });

  group('confirming a rate against a notification', () {
    test('a new card starts unconfirmed', () {
      final book = const RateBook.empty().withCard(
        card('mason', 62500, const Day(2026, 11, 1)),
      );
      expect(book.unconfirmed, hasLength(1));
      expect(
        book.snapshotFor('mason', const Day(2026, 12, 1)).confirmed,
        isFalse,
      );
    });

    test('confirming marks exactly that card', () {
      var book = const RateBook.empty()
          .withCard(card('mason', 62500, const Day(2026, 11, 1)))
          .withCard(card('mason', 70000, const Day(2026, 12, 3)));
      book = book.confirming('mason', const Day(2026, 11, 1));
      expect(book.unconfirmed, hasLength(1));
      expect(book.unconfirmed.single.effectiveFrom, const Day(2026, 12, 3));
    });
  });

  group('editing the rate book', () {
    test('two cards cannot be in force for one label from the same day', () {
      final book = const RateBook.empty()
          .withCard(card('mason', 62500, const Day(2026, 11, 1)))
          .withCard(card('mason', 64000, const Day(2026, 11, 1)));
      expect(book.cards, hasLength(1));
      expect(book.cards.single.dailyRateMinor, 64000);
    });

    test('history for a label comes back newest first', () {
      final book = const RateBook.empty()
          .withCard(card('mason', 62500, const Day(2026, 11, 1)))
          .withCard(card('mason', 70000, const Day(2026, 12, 3)));
      expect(
        book.historyFor('mason').map((c) => c.dailyRateMinor).toList(),
        <int>[70000, 62500],
      );
    });

    test('a card can be removed; the rate book is reference data, not the '
        'register', () {
      final book = const RateBook.empty()
          .withCard(card('mason', 62500, const Day(2026, 11, 1)))
          .withoutCard('mason', const Day(2026, 11, 1));
      expect(book.cards, isEmpty);
    });
  });

  test('a card survives save and load', () {
    final book = const RateBook.empty().withCard(
      card('mason', 62500, const Day(2026, 11, 1), confirmed: true, ot: 10000),
    );
    final back = RateBook.fromJson(book.toJson());
    expect(back.cards, hasLength(1));
    final c = back.cards.single;
    expect(c.dailyRateMinor, 62500);
    expect(c.overtimeHourMinor, 10000);
    expect(c.effectiveFrom, const Day(2026, 11, 1));
    expect(c.confirmed, isTrue);
  });

  test('a malformed stored card is dropped, not read as a zero rate', () {
    final back = RateBook.fromJson(<Object?>[
      <String, Object?>{'skillLabel': 'mason'},
      <String, Object?>{
        'skillLabel': 'helper',
        'dailyRateMinor': 48000,
        'effectiveFrom': 'not-a-date',
      },
    ]);
    expect(back.cards, isEmpty);
  });
}
