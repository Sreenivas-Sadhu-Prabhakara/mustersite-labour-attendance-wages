/// The no-file-system case: a browser, or any platform that gives the app no
/// folder of its own.
library;

import 'site_file.dart';

Future<SiteFile> openSiteFile() async => const _NoFile();

class _NoFile implements SiteFile {
  const _NoFile();

  @override
  bool get available => false;

  @override
  String get problem =>
      'This platform gives the app no folder of its own, so nothing entered '
      'here can be kept and no photo can be stored. Use the Android or iOS '
      'app for a register you keep.';

  @override
  Future<String?> readRegister() async => null;

  @override
  Future<bool> writeRegister(String json) async => false;

  @override
  Future<String?> savePhoto(String fileName, List<int> bytes) async => null;

  @override
  String? photoPath(String fileName) => null;

  @override
  String get location => 'nowhere - nothing is being saved';
}
