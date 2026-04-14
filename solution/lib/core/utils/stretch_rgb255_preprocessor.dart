// core/utils/stretch_rgb255_preprocessor.dart
//
// Dart port of STRETCH_RGB255 from SimpleTfliteRunner.runOnBitmap (Android).
//
// Android original (Kotlin):
//   val scaled = Bitmap.createScaledBitmap(src, inWidth, inHeight, true)
//   scaled.getPixels(pixels, 0, inWidth, 0, 0, inWidth, inHeight)
//   for (pixel in pixels) {
//       val r = (pixel ushr 16) and 0xFF
//       val g = (pixel ushr  8) and 0xFF
//       val b =  pixel          and 0xFF
//       inputBuffer.putFloat(r / 255f)
//       inputBuffer.putFloat(g / 255f)
//       inputBuffer.putFloat(b / 255f)
//   }

import 'dart:typed_data';
import 'package:image/image.dart' as img;

class StretchRgb255Preprocessor {
  const StretchRgb255Preprocessor._();

  /// Target size used by all three Orbit models.
  static const int modelWidth  = 640;
  static const int modelHeight = 640;
  static const int channels    = 3;

  /// Preprocess [source] into a Float32List shaped [1, 640, 640, 3].
  ///
  /// Steps (exactly matches the Android pipeline):
  ///   1. Resize to 640 × 640 using bilinear interpolation.
  ///   2. Convert to RGB (drop alpha if present).
  ///   3. For every pixel, write R/255, G/255, B/255 as float32.
  ///   4. Layout: HWC interleaved — all channels for pixel (0,0) first,
  ///              then pixel (0,1), etc.  Batch dimension = 1.
  static Float32List preprocess(img.Image source) {
    // Step 1 & 2 — resize + ensure RGB
    final resized = img.copyResize(
      source,
      width: modelWidth,
      height: modelHeight,
      interpolation: img.Interpolation.linear,
    );

    // Step 3 & 4 — fill buffer
    final buffer = Float32List(modelHeight * modelWidth * channels);
    int idx = 0;
    for (int y = 0; y < modelHeight; y++) {
      for (int x = 0; x < modelWidth; x++) {
        final pixel = resized.getPixel(x, y);
        buffer[idx++] = pixel.r / 255.0;
        buffer[idx++] = pixel.g / 255.0;
        buffer[idx++] = pixel.b / 255.0;
      }
    }
    return buffer; // reshape to [1, 640, 640, 3] in the datasource
  }

  /// Quick sanity check — all values must be in [0.0, 1.0].
  static bool validate(Float32List buffer) {
    for (final v in buffer) {
      if (v < 0.0 || v > 1.0) return false;
    }
    return true;
  }
}
