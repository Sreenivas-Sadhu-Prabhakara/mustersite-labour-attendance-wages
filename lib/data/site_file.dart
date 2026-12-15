/// Where the register lives on this device.
///
/// One JSON file in the app's own private folder, plus a `photos/` folder next
/// to it. Nothing else touches it: no server, no cloud folder, no analytics.
/// Who can read it is spelled out in the README.
///
/// A platform that gives the app no folder of its own — a browser, for one —
/// gets an unavailable handle. The app still runs and still adds up, and the
/// screens say plainly that nothing can be kept, rather than pretending to save.
library;

import 'site_file_stub.dart' if (dart.library.io) 'site_file_io.dart' as impl;

/// The register file and the photo folder beside it.
abstract class SiteFile {
  /// Opens the app's own folder, or returns an unavailable handle.
  static Future<SiteFile> open() => impl.openSiteFile();

  /// False when this device gives the app no folder; nothing can be kept.
  bool get available;

  /// Why it is unavailable, for the banner. Empty when available.
  String get problem;

  /// The register JSON, or null when there is none yet.
  Future<String?> readRegister();

  /// Writes the register. Returns false if the write failed, so the caller can
  /// say so instead of assuming it saved.
  Future<bool> writeRegister(String json);

  /// Saves photo bytes under a name derived from their hash, and returns the
  /// file name. Null when it could not be saved.
  Future<String?> savePhoto(String fileName, List<int> bytes);

  /// Absolute path of a saved photo, for showing it. Null when unavailable.
  String? photoPath(String fileName);

  /// Where the data sits, for the "what is stored" screen.
  String get location;
}
