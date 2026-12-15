import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Why this test exists.
///
/// The app bundles its own font and must never ask a font server for a glyph.
/// Bundling is not enough on its own: Flutter's web engine falls back to a
/// downloaded Noto font per character for anything its font manager does not
/// think the bundled font covers, and a single em dash, middle dot or curly
/// apostrophe in one label is enough to trigger that download. A tool that
/// promises no outbound calls then makes one.
///
/// So every string literal in `lib/` is ASCII. Any exception has to be pinned
/// in [allowedNonAscii] deliberately, with the browser check re-run afterwards
/// to prove nothing is fetched.
///
/// Comments and doc comments are not checked: they are not drawn.
const Set<int> allowedNonAscii = <int>{};

void main() {
  test('every string literal in lib/ is ASCII', () {
    final offences = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final literal in _stringLiterals(file.readAsStringSync())) {
        for (final rune in literal.runes) {
          if (rune > 127 && !allowedNonAscii.contains(rune)) {
            offences.add(
              '${file.path}: U+${rune.toRadixString(16).toUpperCase()} '
              'in "${literal.length > 60 ? '${literal.substring(0, 60)}...' : literal}"',
            );
          }
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('the font is bundled with its licence, and no font is fetched', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(
      pubspec,
      contains('family: Roboto'),
      reason:
          'the web engine fetches its own Roboto from fonts.gstatic.com '
          'unless an asset font family of exactly this name is registered',
    );
    expect(pubspec, contains('fonts/Roboto-Regular.ttf'));
    expect(File('fonts/Roboto-Regular.ttf').existsSync(), isTrue);
    expect(File('fonts/LICENSE-Roboto.txt').existsSync(), isTrue);
    expect(
      File('fonts/LICENSE-Roboto.txt').readAsStringSync(),
      contains('Apache License'),
    );

    // The theme must actually use the bundled family, or the engine falls back.
    expect(
      File('lib/ui/theme.dart').readAsStringSync(),
      contains("fontFamily: 'Roboto'"),
    );
  });

  test('the test itself finds a planted non-ASCII literal', () {
    // Proves the scanner works rather than passing because it found nothing.
    const sample = '''
      // a comment with an em dash - not checked
      const a = 'plain ascii';
      const b = 'curly ’ apostrophe';
      /// doc comment with — an em dash
    ''';
    final found = _stringLiterals(
      sample,
    ).where((s) => s.runes.any((r) => r > 127)).toList();
    expect(found, hasLength(1));
    expect(found.single, contains('curly'));
  });

  test('the scanner does not mistake a URL in a string for a comment', () {
    final literals = _stringLiterals("const u = 'https://example.org/é';");
    expect(literals, hasLength(1));
    expect(literals.single.runes.any((r) => r > 127), isTrue);
  });
}

/// Pulls the contents of every string literal out of Dart source, skipping
/// comments. Good enough for a guard: it tracks quotes, triple quotes, raw
/// strings and backslash escapes.
List<String> _stringLiterals(String source) {
  final out = <String>[];
  final buffer = StringBuffer();
  var i = 0;
  String? quote; // the closing delimiter we are looking for
  var raw = false;

  while (i < source.length) {
    final c = source[i];

    if (quote == null) {
      if (c == '/' && i + 1 < source.length && source[i + 1] == '/') {
        while (i < source.length && source[i] != '\n') {
          i++;
        }
        continue;
      }
      if (c == '/' && i + 1 < source.length && source[i + 1] == '*') {
        i += 2;
        while (i + 1 < source.length &&
            !(source[i] == '*' && source[i + 1] == '/')) {
          i++;
        }
        i += 2;
        continue;
      }
      if (c == 'r' &&
          i + 1 < source.length &&
          (source[i + 1] == "'" || source[i + 1] == '"')) {
        raw = true;
        i++;
        continue;
      }
      if (c == "'" || c == '"') {
        final triple = source.startsWith(c * 3, i);
        quote = triple ? c * 3 : c;
        i += quote.length;
        buffer.clear();
        continue;
      }
      raw = false;
      i++;
      continue;
    }

    if (!raw && c == r'\') {
      i += 2;
      continue;
    }
    if (source.startsWith(quote, i)) {
      out.add(buffer.toString());
      i += quote.length;
      quote = null;
      raw = false;
      continue;
    }
    buffer.write(c);
    i++;
  }
  return out;
}
