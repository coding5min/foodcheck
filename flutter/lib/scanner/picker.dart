// Camera / gallery access through image_picker (system camera and photo
// picker UI). Failures are mapped to [PickFailure] so the scanner can show a
// clear message; cancelling returns null.

import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

enum PhotoSource { camera, gallery }

enum PickFailureKind { cameraDenied, galleryDenied, noCamera, other }

class PickFailure implements Exception {
  const PickFailure(this.kind, [this.detail]);
  final PickFailureKind kind;
  final String? detail;
  @override
  String toString() => 'PickFailure($kind, $detail)';
}

/// Returns the photo bytes, or null when the user cancelled.
typedef PickImage = Future<Uint8List?> Function(PhotoSource source);

final _picker = ImagePicker();

/// Large photos are scaled down by the picker: the model only needs 224 px,
/// and decoding a 12 MP photo in Dart would be slow.
const _maxSide = 1024.0;

Future<Uint8List?> pickImageWithPlugin(PhotoSource source) async {
  try {
    final file = await _picker.pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: _maxSide,
      maxHeight: _maxSide,
      imageQuality: 92,
      requestFullMetadata: false,
    );
    return file == null ? null : await file.readAsBytes();
  } on PlatformException catch (e) {
    throw mapPickError(e.code, source, e.message);
  }
}

/// Android can kill the app while the camera is open; the photo is then
/// delivered on the next start.
Future<Uint8List?> retrieveLostPhoto() async {
  if (defaultTargetPlatform != TargetPlatform.android) return null;
  final lost = await _picker.retrieveLostData();
  if (lost.isEmpty || lost.file == null) return null;
  return lost.file!.readAsBytes();
}

PickFailure mapPickError(String code, PhotoSource source, [String? message]) {
  switch (code) {
    case 'camera_access_denied':
      return PickFailure(PickFailureKind.cameraDenied, message);
    case 'photo_access_denied':
    case 'photo_access_restricted':
      return PickFailure(PickFailureKind.galleryDenied, message);
    case 'no_available_camera':
      return PickFailure(PickFailureKind.noCamera, message);
    default:
      // Some Android versions report a generic error for a denied permission.
      final m = (message ?? '').toLowerCase();
      if (m.contains('permission') || m.contains('denied')) {
        return PickFailure(
          source == PhotoSource.camera
              ? PickFailureKind.cameraDenied
              : PickFailureKind.galleryDenied,
          message,
        );
      }
      return PickFailure(PickFailureKind.other, '$code: $message');
  }
}
