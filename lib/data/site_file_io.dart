/// The phone case: the app's own documents folder.
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'site_file.dart';

Future<SiteFile> openSiteFile() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final photos = Directory('${dir.path}/photos');
    if (!photos.existsSync()) photos.createSync(recursive: true);
    return _IoFile(dir.path);
  } on Object catch (e) {
    return _BrokenFile('$e');
  }
}

class _IoFile implements SiteFile {
  _IoFile(this.root);

  final String root;

  String get _registerPath => '$root/mustersite-register.json';

  @override
  bool get available => true;

  @override
  String get problem => '';

  @override
  Future<String?> readRegister() async {
    final f = File(_registerPath);
    if (!f.existsSync()) return null;
    return f.readAsString();
  }

  @override
  Future<bool> writeRegister(String json) async {
    try {
      // Written beside the real file and renamed over it, so a phone that dies
      // mid-write leaves the previous register intact rather than half of one.
      final tmp = File('$_registerPath.writing');
      await tmp.writeAsString(json, flush: true);
      await tmp.rename(_registerPath);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<String?> savePhoto(String fileName, List<int> bytes) async {
    try {
      final f = File('$root/photos/$fileName');
      await f.writeAsBytes(bytes, flush: true);
      return fileName;
    } on Object {
      return null;
    }
  }

  @override
  String? photoPath(String fileName) =>
      fileName.isEmpty ? null : '$root/photos/$fileName';

  @override
  String get location => '$root/mustersite-register.json';
}

class _BrokenFile implements SiteFile {
  _BrokenFile(this.reason);

  final String reason;

  @override
  bool get available => false;

  @override
  String get problem =>
      'This device would not give the app its own folder ($reason), so nothing '
      'entered here can be kept. Do not use it for a register you need.';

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
