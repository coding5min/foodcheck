// Image → model input, the same way as the web scanner and ml/common.mjs
// (Teachable Machine preprocessing): apply EXIF orientation, crop the centre
// square, resize to size×size with bilinear interpolation (align corners),
// scale pixels to [-1, 1] with x / 127 − 1.

import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'tfjs_layers_model.dart';

class UnsupportedImageException implements Exception {
  const UnsupportedImageException();
  @override
  String toString() => 'UnsupportedImageException';
}

/// Decodes JPEG/PNG/WebP/GIF/BMP bytes. Throws [UnsupportedImageException]
/// when the bytes are not a readable image.
img.Image decodeImage(Uint8List bytes) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null || decoded.width < 2 || decoded.height < 2) {
    throw const UnsupportedImageException();
  }
  return img.bakeOrientation(decoded);
}

Tensor imageToInput(img.Image image, int size) {
  final side = image.width < image.height ? image.width : image.height;
  final x0 = (image.width - side) ~/ 2;
  final y0 = (image.height - side) ~/ 2;

  // Read the crop into a flat RGB float buffer (alpha is ignored, as in TF.js
  // decodeImage with 3 channels).
  final src = Float32List(side * side * 3);
  var i = 0;
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      final p = image.getPixel(x0 + x, y0 + y);
      src[i++] = p.rNormalized * 255;
      src[i++] = p.gNormalized * 255;
      src[i++] = p.bNormalized * 255;
    }
  }

  final out = Tensor(size, size, 3);
  final o = out.data;
  final scale = size > 1 ? (side - 1) / (size - 1) : 0.0;
  var j = 0;
  for (var oy = 0; oy < size; oy++) {
    final fy = oy * scale;
    final y1 = fy.floor();
    final y2 = y1 + 1 < side ? y1 + 1 : side - 1;
    final dy = fy - y1;
    for (var ox = 0; ox < size; ox++) {
      final fx = ox * scale;
      final x1 = fx.floor();
      final x2 = x1 + 1 < side ? x1 + 1 : side - 1;
      final dx = fx - x1;
      final a = (y1 * side + x1) * 3, b = (y1 * side + x2) * 3;
      final c = (y2 * side + x1) * 3, d = (y2 * side + x2) * 3;
      for (var ch = 0; ch < 3; ch++) {
        final top = src[a + ch] + (src[b + ch] - src[a + ch]) * dx;
        final bottom = src[c + ch] + (src[d + ch] - src[c + ch]) * dx;
        o[j++] = (top + (bottom - top) * dy) / 127 - 1;
      }
    }
  }
  return out;
}
