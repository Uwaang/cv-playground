import 'dart:typed_data';

/// Immutable snapshot of one Android YUV_420_888 plane.
/// The caller copies camera buffers before handing them to an isolate.
class CameraYuvPlane {
  const CameraYuvPlane({
    required this.bytes,
    required this.rowStride,
    required this.pixelStride,
  });

  final Uint8List bytes;
  final int rowStride;
  final int pixelStride;
}

/// Convert planar Android camera YUV_420_888 to packed RGB888.
/// Handles padded rows and interleaved U/V planes (pixelStride = 2).
Uint8List cameraYuv420ToRgb({
  required int width,
  required int height,
  required CameraYuvPlane y,
  required CameraYuvPlane u,
  required CameraYuvPlane v,
}) {
  if (width <= 0 || height <= 0 || width > 4096 || height > 4096) {
    throw const FormatException('Invalid camera dimensions');
  }
  void check(CameraYuvPlane p, int w, int h) {
    if (p.pixelStride <= 0 ||
        p.rowStride < (w - 1) * p.pixelStride + 1 ||
        p.bytes.length < (h - 1) * p.rowStride + (w - 1) * p.pixelStride + 1) {
      throw const FormatException('Invalid YUV camera plane');
    }
  }

  check(y, width, height);
  final chromaWidth = (width + 1) ~/ 2;
  final chromaHeight = (height + 1) ~/ 2;
  check(u, chromaWidth, chromaHeight);
  check(v, chromaWidth, chromaHeight);

  final out = Uint8List(width * height * 3);
  for (var row = 0; row < height; row++) {
    for (var col = 0; col < width; col++) {
      final yy = y.bytes[row * y.rowStride + col * y.pixelStride];
      final uvRow = row ~/ 2;
      final uvCol = col ~/ 2;
      final uu = u.bytes[uvRow * u.rowStride + uvCol * u.pixelStride];
      final vv = v.bytes[uvRow * v.rowStride + uvCol * v.pixelStride];
      final c = (yy - 16).clamp(0, 255);
      final d = uu - 128;
      final e = vv - 128;
      final index = (row * width + col) * 3;
      out[index] = ((298 * c + 409 * e + 128) >> 8).clamp(0, 255);
      out[index + 1] = ((298 * c - 100 * d - 208 * e + 128) >> 8).clamp(0, 255);
      out[index + 2] = ((298 * c + 516 * d + 128) >> 8).clamp(0, 255);
    }
  }
  return out;
}
