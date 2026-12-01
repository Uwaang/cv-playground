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
}) => Isolate.run(() {
  final gray = compactLumaPlane(plane, width: width, height: height, rowStride: rowStride, pixelStride: pixelStride);
  final output = vision.processGray(
    gray,
    width: width,
    height: height,
    operation: operation.id,
    parameterA: operation.defaultA,
    parameterB: operation.defaultB,
  );
  final png = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final intensity = output.pixels[y * width + x];
      png.setPixelRgb(x, y, intensity, intensity, intensity);
    }
  }
  return Uint8List.fromList(img.encodePng(png));
});
