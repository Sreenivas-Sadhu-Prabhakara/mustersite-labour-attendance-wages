/// The check-in photo.
///
/// What the photo is for, and what it is not, is in
/// [kPhotoEvidence] — it is shown on the capture screen itself, not buried in a
/// README. A photo recorded here is bound into the register's hash chain by its
/// own sha256, so it cannot be swapped afterwards without the chain breaking.
/// That is the whole of its strength. It is not identity and it is not proof
/// that the worker stood on the site.
library;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// A photo taken, or the reason there is none.
class PhotoShot {
  const PhotoShot.taken(this.bytes) : problem = '', cancelled = false;

  const PhotoShot.cancelled() : bytes = null, problem = '', cancelled = true;

  const PhotoShot.failed(this.problem) : bytes = null, cancelled = false;

  final Uint8List? bytes;

  /// Non-empty when the camera could not be used. Shown as-is: a day recorded
  /// without a photo says so in the register, rather than pretending.
  final String problem;

  final bool cancelled;

  bool get hasPhoto => bytes != null;
}

/// Wraps the platform camera. One instance per app.
class PhotoCapture {
  PhotoCapture([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Takes a photo with the camera. [front] prefers the selfie camera.
  ///
  /// The image is shrunk before it is stored: a muster roll photo needs to show
  /// a face at arm's length, not fill a phone with 4 MB files.
  Future<PhotoShot> take({bool front = true}) async {
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: front ? CameraDevice.front : CameraDevice.rear,
        maxWidth: 1280,
        imageQuality: 70,
      );
      if (shot == null) return const PhotoShot.cancelled();
      return PhotoShot.taken(await shot.readAsBytes());
    } on Object catch (e) {
      return PhotoShot.failed(
        'The camera could not be used on this device ($e). '
        'You can still record the day; the register will show that no photo '
        'was taken.',
      );
    }
  }
}
