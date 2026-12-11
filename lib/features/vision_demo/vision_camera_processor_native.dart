import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter_app/features/vision_demo/vision_camera_pixels.dart';
import 'package:flutter_app/features/vision_demo/vision_operations.dart';
import 'package:image/image.dart' as img;
import 'package:vision_engine/vision_engine.dart' as vision;

/// Uses the existing C++ OpenCV processGray ABI; avoids JPEG encode/decode.
Future<Uint8List> processCameraGrayFrame(
  Uint8List plane, {
  required int width,
  required int height,
  required int rowStride,
  required int pixelStride,
  required VisionOperation operation,
  int rotation = 0,
  bool mirror = false,
}) => Isolate.run(() {
  final compact = compactLumaPlane(plane, width: width, height: height, rowStride: rowStride, pixelStride: pixelStride);
  // Match CameraPreview: OpenCV sees the frame as it is shown on screen.
  final upright = orientPixels(
    compact,
    width: width,
    height: height,
    channels: 1,
    rotation: rotation,
    mirror: mirror,
  );
  final outWidth = upright.width;
  final outHeight = upright.height;
  final output = vision.processGray(
    upright.pixels,
    width: outWidth,
    height: outHeight,
    operation: operation.id,
    parameterA: operation.defaultA,
    parameterB: operation.defaultB,
  );
  final png = img.Image(width: outWidth, height: outHeight);
  for (var y = 0; y < outHeight; y++) {
    for (var x = 0; x < outWidth; x++) {
      final intensity = output.pixels[y * outWidth + x];
      png.setPixelRgb(x, y, intensity, intensity, intensity);
    }
  }
  return Uint8List.fromList(img.encodePng(png));
});
