import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mustersite/data/photo_capture.dart';
import 'package:mustersite/data/site_file.dart';
import 'package:mustersite/data/site_store.dart';
import 'package:mustersite/domain/day.dart';
import 'package:mustersite/domain/rates.dart';
import 'package:mustersite/domain/roster.dart';
import 'package:mustersite/main.dart';

/// A store that keeps its file in memory, so the widget tests never touch the
/// device.
class _MemoryFile implements SiteFile {
  _MemoryFile({this.available = true});

  String? contents;

  @override
  final bool available;

  @override
  String get problem => available ? '' : 'no folder in a test';

  @override
  Future<String?> readRegister() async => contents;

  @override
  Future<bool> writeRegister(String json) async {
    if (!available) return false;
    contents = json;
    return true;
  }

  @override
  Future<String?> savePhoto(String fileName, List<int> bytes) async =>
      available ? fileName : null;

  @override
  String? photoPath(String fileName) => null;

  @override
  String get location => available ? 'memory' : 'nowhere';
}

Future<SiteStore> seededStore({bool confirmedRate = true}) async {
  final store = SiteStore(_MemoryFile(), bookId: 'bTEST01');
  await store.load();
  await store.saveGang(
    const Gang(id: 'g1', name: 'Gang A', gangerName: 'Devi'),
  );
  await store.saveWorker(
    const Worker(
      id: 'w1',
      name: 'Ramu',
      gangId: 'g1',
      skillLabel: 'mason',
      code: '14',
    ),
  );
  await store.saveWorker(
    const Worker(
      id: 'w2',
      name: 'Sita',
      gangId: 'g1',
      skillLabel: 'bar bender',
    ),
  );
  await store.saveRateCard(
    RateCard(
      skillLabel: 'mason',
      dailyRateMinor: 62500,
      effectiveFrom: const Day(2020, 1, 1),
      notificationRef: 'entered by site office',
      confirmed: confirmedRate,
    ),
  );
  return store;
}

Future<void> pumpApp(WidgetTester tester, SiteStore store) async {
  await tester.pumpWidget(MusterSiteApp(store: store));
  await tester.pumpAndSettle();
}

/// Scrolls until some text is built and on screen, then asserts it is there.
/// A long ListView does not build what is below the fold, so a plain finder
/// cannot see it.
Future<void> expectScrolledText(WidgetTester tester, String text) async {
  final finder = find.textContaining(text);
  for (var i = 0; i < 15 && finder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pumpAndSettle();
  }
  expect(finder, findsWidgets);
}

/// Scrolls a control into view before tapping it: the screens are long lists
/// and a notice at the top pushes the rest below the fold.
Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an empty app opens and asks for a gang', (tester) async {
    final store = SiteStore(_MemoryFile(), bookId: 'bTEST01');
    await store.load();
    await pumpApp(tester, store);

    expect(find.text('MusterSite'), findsOneWidget);
    expect(find.text('No gangs yet'), findsOneWidget);
    expect(find.text('No wage rates have been entered'), findsOneWidget);
  });

  testWidgets('a device that cannot save says so in red, and still opens', (
    tester,
  ) async {
    final store = SiteStore(_MemoryFile(available: false), bookId: 'bTEST01');
    await store.load();
    await pumpApp(tester, store);

    expect(find.text('Nothing is being saved on this device'), findsOneWidget);
    expect(find.text('No gangs yet'), findsOneWidget);
  });

  testWidgets('the gang shows its headcount and what is not yet marked', (
    tester,
  ) async {
    await pumpApp(tester, await seededStore());

    expect(find.text('Gang A'), findsOneWidget);
    expect(find.textContaining('Ganger: Devi'), findsOneWidget);
    expect(find.textContaining('Not yet marked: 2 of 2'), findsOneWidget);
  });

  testWidgets('marking a full day writes an entry and the count follows', (
    tester,
  ) async {
    final store = await seededStore();
    await pumpApp(tester, store);

    await tapText(tester, 'Gang A');

    expect(find.text('What the photo is, and is not'), findsOneWidget);
    expect(find.textContaining('INR 625.00 a day'), findsOneWidget);
    expect(
      find.textContaining('NO RATE SET for "bar bender"'),
      findsOneWidget,
      reason:
          'Sita has no rate card, and the screen says so before anything '
          'is recorded',
    );

    await tapText(tester, 'Full day');
    await tapText(tester, 'Write this entry');

    expect(store.register.entries, hasLength(1));
    expect(store.register.entries.single.rate.dailyRateMinor, 62500);
    expect(store.register.verify().ok, isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('Full 1 /'), findsOneWidget);
    expect(find.textContaining('Not yet marked: 1 of 2'), findsOneWidget);
  });

  testWidgets('a second gang cannot take a worker already marked that day', (
    tester,
  ) async {
    final store = await seededStore();
    await store.saveGang(const Gang(id: 'g2', name: 'Gang B'));
    await pumpApp(tester, store);

    await tapText(tester, 'Gang A');
    await tapText(tester, 'Full day');
    await tapText(tester, 'Write this entry');
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Move Ramu to Gang B on the roster and open that gang for the same day.
    await store.saveWorker(store.roster.worker('w1')!.copyWith(gangId: 'g2'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Gang B');

    // The screen says he is already marked elsewhere rather than letting the
    // day be written twice.
    expect(find.text('Already marked in another gang'), findsOneWidget);
    expect(find.textContaining('cannot draw a day in two'), findsOneWidget);
    expect(find.text('Full day'), findsNothing);
    expect(store.register.entries, hasLength(1));

    // Reconciling it is a correction, with a reason, that moves the day.
    await tapText(tester, 'Correct to half day');
    await tester.enterText(
      find.byType(TextField).first,
      'he started in Gang A and was moved to Gang B at midday',
    );
    await tapText(tester, 'Write the correction');

    expect(store.register.entries, hasLength(2), reason: 'both entries stay');
    expect(store.register.standing, hasLength(1));
    final standing = store.register.standing.single;
    expect(standing.gangId, 'g2');
    expect(standing.reason, contains('moved to Gang B'));
    expect(store.register.verify().ok, isTrue);
  });

  testWidgets('an unconfirmed rate makes the payout sheet a draft', (
    tester,
  ) async {
    final store = await seededStore(confirmedRate: false);
    await pumpApp(tester, store);

    expect(
      find.textContaining('not confirmed'),
      findsWidgets,
      reason: 'the home screen warns before any wage is shown',
    );

    await tapText(tester, 'Gang A');
    expect(find.textContaining('UNVERIFIED'), findsOneWidget);
    await tapText(tester, 'Full day');
    await tapText(tester, 'Write this entry');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tapText(tester, 'Payout sheet');

    expect(find.textContaining('DRAFT'), findsWidgets);
    expect(find.textContaining('INR 625.00'), findsWidgets);
  });

  testWidgets('the register screen shows the chain state and the entry', (
    tester,
  ) async {
    final store = await seededStore();
    await pumpApp(tester, store);
    await tapText(tester, 'Gang A');
    await tapText(tester, 'Half day');
    await tapText(tester, 'Write this entry');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tapText(tester, 'Muster roll');

    expect(find.text('Chain intact'), findsOneWidget);
    expect(find.textContaining('Ramu - Half day'), findsOneWidget);
    expect(
      find.textContaining('312.50'),
      findsOneWidget,
      reason: 'half of 625.00, rounded up to the paise',
    );
  });

  testWidgets('the about screen states what a photo does not prove', (
    tester,
  ) async {
    await pumpApp(tester, await seededStore());
    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pumpAndSettle();

    expect(find.text('What a photo proves'), findsOneWidget);
    expect(
      find.textContaining('A photo is not proof of presence'),
      findsWidgets,
    );
    await expectScrolledText(tester, 'audit-grade-attendance-qr-selfie');
  });

  testWidgets('export and import says plainly that it is not a sync', (
    tester,
  ) async {
    await pumpApp(tester, await seededStore());
    await tapText(tester, 'Export and import');

    expect(
      find.text('There is no sync, and there is no server'),
      findsOneWidget,
    );
    await expectScrolledText(tester, 'This app has never sent a message');
  });

  test('the camera reports a failure instead of pretending', () async {
    // No camera plugin is registered in a test, so this exercises the failure
    // path the app shows on a device with no working camera.
    final shot = await PhotoCapture().take();
    expect(shot.hasPhoto, isFalse);
    expect(shot.problem, isNotEmpty);
    expect(shot.problem, contains('still record the day'));
  });
}
