/// The hash chain behind the register's tamper-evidence claim.
///
/// Each entry hashes the previous entry's hash together with its own contents,
/// so changing any stored field, or dropping or reordering an entry, breaks the
/// chain from that point on and [MusterRegister.verify] can name the entry
/// where it breaks.
///
/// What this does and does not give you is stated plainly in the UI and the
/// README: it proves the file has not been altered since it was written on this
/// device. It does not prove the entry was true when it was written, and it
/// does not stop whoever holds the app from writing a false entry in the first
/// place. There is no signature and no second party: the chain is checkable by
/// anyone who has the file, but it is only as independent as the device.
///
/// Pure Dart: `package:crypto` is a plain Dart package, no Flutter in here.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Separator between fields of a hashed record. A unit separator, so it cannot
/// occur in any text a user types into a form.
const String fieldSeparator = '\u001f';

/// Escapes a field so that two different field lists can never produce the same
/// hashed string.
String _escape(String value) => value
    .replaceAll(r'\', r'\\')
    .replaceAll(fieldSeparator, r'\u001f')
    .replaceAll('\n', r'\n');

/// The hash for an entry: sha256 over the previous hash and this entry's
/// fields, in the given order.
///
/// [prevHash] is the empty string for the first entry in a book.
String chainHash({required String prevHash, required List<String> fields}) {
  final buffer = StringBuffer(_escape(prevHash));
  for (final field in fields) {
    buffer
      ..write(fieldSeparator)
      ..write(_escape(field));
  }
  return sha256.convert(utf8.encode(buffer.toString())).toString();
}

/// sha256 of arbitrary bytes, used for the check-in photo and for export files.
String sha256OfBytes(List<int> bytes) => sha256.convert(bytes).toString();

/// sha256 of a string, used for export files.
String sha256OfText(String text) => sha256OfBytes(utf8.encode(text));
