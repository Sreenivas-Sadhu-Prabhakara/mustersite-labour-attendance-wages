/// Handing a file or a message to the supervisor.
///
/// This app never sends anything. It puts text or a file into the platform's
/// own share sheet, or on the clipboard, and the supervisor decides where it
/// goes. The share sheet's own result is deliberately **not** used to claim a
/// message was sent: on Android it cannot tell, and even on iOS "completed"
/// only means the sheet closed. Only the supervisor marks a message sent.
library;

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/export.dart';

/// Opens the share sheet with [text]. Returns a problem to show, or null.
Future<String?> shareText(String text, {String subject = ''}) async {
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, subject: subject.isEmpty ? null : subject),
    );
    return null;
  } on Object catch (e) {
    return 'This device would not open a share sheet ($e). '
        'Use Copy instead and paste it where you want it.';
  }
}

/// Opens the share sheet with a text file. Returns a problem to show, or null.
///
/// [fileName] carries a date range and never a worker's name or number.
Future<String?> shareTextFile(
  String fileName,
  String content, {
  String mimeType = 'text/csv',
}) async {
  try {
    final file = XFile.fromData(
      exportBytes(content),
      name: fileName,
      mimeType: mimeType,
    );
    await SharePlus.instance.share(
      ShareParams(files: <XFile>[file], fileNameOverrides: <String>[fileName]),
    );
    return null;
  } on Object catch (e) {
    return 'This device would not share a file ($e). '
        'Copy the text instead, or use the Android or iOS app.';
  }
}

/// Puts [text] on the clipboard. Returns a problem to show, or null.
Future<String?> copyText(String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return null;
  } on Object catch (e) {
    return 'This device would not take the text onto the clipboard ($e).';
  }
}
