import 'dart:typed_data';
import 'package:flutter_app/features/vision_demo/vision_camera_yolo_result.dart';
import 'package:flutter_app/features/vision_demo/vision_camera_yuv.dart';
import 'package:flutter_app/features/vision_demo/vision_models.dart';
import 'package:flutter_app/features/vision_demo/vision_operations.dart';

Future<String> stageCameraYoloModel(Uint8List bytes) => Future.error(UnsupportedError('Android camera only'));

Future<CameraYoloResult> processCameraModelFrame({
  required int width,
  required int height,
  required CameraYuvPlane y,
  required CameraYuvPlane u,
  required CameraYuvPlane v,
  required String modelPath,
  required VisionOperation operation,
  required VisionRuntime runtime,
  required double parameterA,
  required double parameterB,
  int rotation = 0,
  bool mirror = false,
}) => Future.error(UnsupportedError('Android camera only'));
