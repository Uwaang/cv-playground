import 'dart:typed_data';
import 'package:flutter_app/features/vision_demo/vision_operations.dart';

Future<Uint8List> processCameraGrayFrame(
  Uint8List plane, {
  required int width,
  required int height,
  required int rowStride,
  required int pixelStride,
  required VisionOperation operation,
  int rotation = 0,
  bool mirror = false,
}) => Future.error(UnsupportedError('Android camera only'));
