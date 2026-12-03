import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_app/features/vision_demo/vision_camera_yolo_result.dart';
import 'package:flutter_app/features/vision_demo/vision_camera_yuv.dart';
import 'package:flutter_app/features/vision_demo/vision_canny_processor_native.dart'
    as images;
import 'package:image/image.dart' as img;
import 'package:vision_engine/vision_engine.dart' as vision;

/// Reuse the existing local file staging policy. No remote model download.
Future<String> stageCameraYoloModel(Uint8List bytes) =>
    images.stageOnnxModel(bytes);

/// CPU-bound conversion and OpenCV DNN inference are off the UI isolate.
/// The caller serializes requests and drops incoming camera frames while busy.
Future<CameraYoloResult> processCameraYoloFrame({
  required int width,
  required int height,
  required CameraYuvPlane y,
  required CameraYuvPlane u,
  required CameraYuvPlane v,
  required String modelPath,
  double confidence = 40,
  double nms = 45,
}) {
  return Isolate.run(() {
    final clock = Stopwatch()..start();
    final rgb = cameraYuv420ToRgb(
      width: width,
      height: height,
      y: y,
      u: u,
      v: v,
    );
    final output = vision.detectYoloRgb(
      rgb,
      width: width,
      height: height,
      confidence: confidence,
      nms: nms,
      modelPath: modelPath,
    );
    final image = img.Image(width: width, height: height);
    for (var row = 0; row < height; row++) {
      for (var col = 0; col < width; col++) {
        final index = (row * width + col) * 3;
        image.setPixelRgb(
          col,
          row,
          output.pixels[index],
          output.pixels[index + 1],
          output.pixels[index + 2],
        );
      }
    }
    final png = Uint8List.fromList(img.encodePng(image));
    clock.stop();
    return CameraYoloResult(
      png: png,
      metadata: output.metadata,
      elapsedMs: clock.elapsedMilliseconds,
    );
  });
}
