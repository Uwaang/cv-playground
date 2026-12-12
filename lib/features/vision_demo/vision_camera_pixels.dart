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

/// Clockwise rotation that turns an Android camera frame upright for the
/// current device orientation (the same compensation CameraX applies).
/// [deviceDegrees] is 0, 90, 180 or 270 for portraitUp, landscapeLeft,
/// portraitDown and landscapeRight.
int cameraFrameRotation({
  required int sensorOrientation,
  required int deviceDegrees,
  required bool frontFacing,
}) {
  final rotation = frontFacing ? (sensorOrientation + deviceDegrees) % 360 : (sensorOrientation - deviceDegrees + 360) % 360;
  if (rotation % 90 != 0) {
    throw ArgumentError.value(rotation, 'rotation', 'must be a multiple of 90');
  }
  return rotation;
}

/// A packed pixel buffer with its dimensions after [orientPixels].
class OrientedPixels {
  const OrientedPixels(this.pixels, this.width, this.height);

  final Uint8List pixels;
  final int width;
  final int height;
}

/// Rotate a packed buffer clockwise by [rotation] degrees, then optionally
/// mirror it horizontally (front cameras show a mirrored preview).
OrientedPixels orientPixels(
  Uint8List source, {
  required int width,
  required int height,
  required int channels,
  required int rotation,
  required bool mirror,
}) {
  if (width <= 0 || height <= 0 || channels <= 0 || source.length != width * height * channels) {
    throw const FormatException('Invalid packed pixel buffer');
  }
  if (rotation % 90 != 0) {
    throw ArgumentError.value(rotation, 'rotation', 'must be a multiple of 90');
  }
  final turns = (rotation ~/ 90) % 4;
  if (turns == 0 && !mirror) return OrientedPixels(source, width, height);
  final outWidth = turns.isOdd ? height : width;
  final outHeight = turns.isOdd ? width : height;
  final output = Uint8List(source.length);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      // Destination of source (x, y) after a clockwise rotation.
      var dx = x;
      var dy = y;
      switch (turns) {
        case 1:
          dx = height - 1 - y;
          dy = x;
        case 2:
          dx = width - 1 - x;
          dy = height - 1 - y;
        case 3:
          dx = y;
          dy = width - 1 - x;
      }
      if (mirror) dx = outWidth - 1 - dx;
      final from = (y * width + x) * channels;
      final to = (dy * outWidth + dx) * channels;
      for (var c = 0; c < channels; c++) {
        output[to + c] = source[from + c];
      }
    }
  }
  return OrientedPixels(output, outWidth, outHeight);
}
