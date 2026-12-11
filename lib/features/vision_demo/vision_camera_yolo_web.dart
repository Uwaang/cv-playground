import 'dart:typed_data';
import 'package:flutter_app/features/vision_demo/vision_camera_yolo_result.dart';
import 'package:flutter_app/features/vision_demo/vision_camera_yuv.dart';

Future<String> stageCameraYoloModel(Uint8List bytes) => Future.error(UnsupportedError('Android camera only'));

Future<CameraYoloResult> processCameraYoloFrame({
  required int width,
  required int height,
  required CameraYuvPlane y,
  required CameraYuvPlane u,
  required CameraYuvPlane v,
  required String modelPath,
  double confidence = 40,
  double nms = 45,
  int rotation = 0,
  bool mirror = false,
}) => Future.error(UnsupportedError('Android camera only'));
