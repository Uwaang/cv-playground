import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Interleaved RGB888 with transparent pixels composited over white.
Uint8List toRgb888(img.Image image) {
  final rgb = Uint8List(image.width * image.height * 3);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      final maximum = pixel.maxChannelValue.toDouble();
      final alpha = maximum > 0 ? pixel.a.toDouble() / maximum : 0.0;
      final offset = (y * image.width + x) * 3;
      final r = maximum > 0 ? pixel.r.toDouble() / maximum : 0.0;
      final g = maximum > 0 ? pixel.g.toDouble() / maximum : 0.0;
      final b = maximum > 0 ? pixel.b.toDouble() / maximum : 0.0;
      rgb[offset] =
          (r * 255 * alpha + 255 * (1 - alpha)).round().clamp(0, 255);
      rgb[offset + 1] =
          (g * 255 * alpha + 255 * (1 - alpha)).round().clamp(0, 255);
      rgb[offset + 2] =
          (b * 255 * alpha + 255 * (1 - alpha)).round().clamp(0, 255);
    }
  }
  return rgb;
}
