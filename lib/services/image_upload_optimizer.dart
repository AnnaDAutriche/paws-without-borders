import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Compresses and resizes images before uploading to Firebase Storage.
///
/// Limits:
/// - Maximum original image: 15 MB
/// - Maximum output image: 1 MB
/// - Maximum width: 1200 pixels
/// - Default JPEG quality: 70
class ImageUploadOptimizer {
  static const int maxOriginalBytes = 15 * 1024 * 1024;
  static const int maxOutputBytes = 1024 * 1024;
  static const int maxWidth = 1200;
  static const int defaultQuality = 70;

  static Future<Uint8List> optimize(Uint8List originalBytes) async {
    if (originalBytes.lengthInBytes > maxOriginalBytes) {
      throw const ImageUploadException(ImageUploadError.tooLarge);
    }

    final decoded = await compute(_decodeImage, originalBytes);

    if (decoded == null) {
      throw const ImageUploadException(ImageUploadError.decodeFailed);
    }

    img.Image working = decoded;

    if (working.width > maxWidth) {
      final newHeight =
          (working.height * (maxWidth / working.width)).round();

      working = img.copyResize(
        working,
        width: maxWidth,
        height: newHeight,
        interpolation: img.Interpolation.cubic,
      );
    }

    int quality = defaultQuality;

    Uint8List encoded = Uint8List.fromList(
      img.encodeJpg(working, quality: quality),
    );

    while (encoded.lengthInBytes > maxOutputBytes && quality > 40) {
      quality = math.max(40, quality - 10);

      encoded = Uint8List.fromList(
        img.encodeJpg(working, quality: quality),
      );
    }

    int guard = 0;

    while (encoded.lengthInBytes > maxOutputBytes && guard < 6) {
      guard++;

      final nextWidth = (working.width * 0.85).round();

      if (nextWidth < 480) break;

      final nextHeight =
          (working.height * (nextWidth / working.width)).round();

      working = img.copyResize(
        working,
        width: nextWidth,
        height: nextHeight,
        interpolation: img.Interpolation.linear,
      );

      encoded = Uint8List.fromList(
        img.encodeJpg(working, quality: quality),
      );
    }

    if (encoded.lengthInBytes > maxOutputBytes) {
      throw const ImageUploadException(
        ImageUploadError.cannotMeetSizeBudget,
      );
    }

    return encoded;
  }

  static img.Image? _decodeImage(Uint8List bytes) {
    return img.decodeImage(bytes);
  }
}

enum ImageUploadError {
  tooLarge,
  decodeFailed,
  cannotMeetSizeBudget,
}

class ImageUploadException implements Exception {
  final ImageUploadError error;

  const ImageUploadException(this.error);

  @override
  String toString() => 'ImageUploadException($error)';
}
