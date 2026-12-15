import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/domain/` holds every rule this tool has, and must stay runnable without
/// a device, so this test fails the build if a Flutter or platform import ever
/// creeps into it. It also fails the build if anything anywhere in `lib/`
/// reaches for the network: a wage register of migrant workers' names and
/// photographs makes no outbound calls at all.
void main() {
  final domain = Directory('lib/domain');

  test('the domain directory exists and holds the rules', () {
    expect(domain.existsSync(), isTrue);
    final files = domain
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files.length, greaterThanOrEqualTo(7));
  });

  test('no file in lib/domain imports Flutter or anything platform-bound', () {
    const banned = <String>[
      'package:flutter/',
      'package:flutter_test/',
      'dart:ui',
      'dart:io',
      'package:path_provider/',
      'package:image_picker/',
      'package:share_plus/',
    ];

    final offences = <String>[];
    for (final file in domain.listSync().whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final line in file.readAsStringSync().split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ') && !trimmed.startsWith('export ')) {
          continue;
        }
        for (final needle in banned) {
          if (trimmed.contains(needle)) offences.add('${file.path}: $trimmed');
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('nothing anywhere in lib makes a network call', () {
    const banned = <String>[
      'package:http/',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
      'NetworkImage',
      'Image.network',
    ];

    final offences = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final needle in banned) {
        if (source.contains(needle)) offences.add('${entity.path}: $needle');
      }
    }
    expect(offences, isEmpty);
  });

  test('every file layout lives in one file, as the brief requires', () {
    // A column order or a file header anywhere else would be a second layout to
    // keep in step with the prescribed form.
    final offences = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith('domain/export.dart')) continue;
      final source = entity.readAsStringSync();
      for (final needle in <String>['.csv', 'csvRow', 'Columns = <String>']) {
        if (source.contains(needle)) offences.add('${entity.path}: $needle');
      }
    }
    expect(offences, isEmpty);
  });
}
