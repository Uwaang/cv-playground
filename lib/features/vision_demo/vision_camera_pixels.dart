import 'dart:typed_data';

/// Strip Android camera Y-plane padding/pixel stride before native processing.
/// Fail closed for corrupt buffers rather than reading beyond plane data.
Uint8List compactLumaPlane(
  Uint8List plane, {
  required int width,
  required int height,
  required int rowStride,
  required int pixelStride,
}) {
  if (width <= 0 ||
      height <= 0 ||
      rowStride < width ||
      pixelStride <= 0 ||
      width > 4096 ||
      height > 4096 ||
      (height - 1) * rowStride + (width - 1) * pixelStride >= plane.length) {
    throw const FormatException('Invalid camera luminance plane');
  }
  final output = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    final base = y * rowStride;
    for (var x = 0; x < width; x++) {
      output[y * width + x] = plane[base + x * pixelStride];
    }
  }
  return output;
}
