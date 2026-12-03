import 'dart:typed_data';

import 'package:flutter_app/features/vision_demo/vision_camera_yuv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converts limited range neutral YUV420 to grayscale RGB', () {
    final rgb = cameraYuv420ToRgb(
      width: 2,
      height: 2,
      y: CameraYuvPlane(
        bytes: Uint8List.fromList([16, 235, 99, 81, 145, 99]),
        rowStride: 3,
        pixelStride: 1,
      ),
      u: CameraYuvPlane(
        bytes: Uint8List.fromList([128]),
        rowStride: 1,
        pixelStride: 1,
      ),
      v: CameraYuvPlane(
        bytes: Uint8List.fromList([128]),
        rowStride: 1,
        pixelStride: 1,
      ),
    );
    expect(rgb.length, 12);
    expect(rgb.sublist(0, 3), [0, 0, 0]);
    expect(rgb.sublist(3, 6), [255, 255, 255]);
  });

  test('reads padded and pixel-strided chroma planes', () {
    final rgb = cameraYuv420ToRgb(
      width: 4,
      height: 2,
      y: CameraYuvPlane(
        bytes: Uint8List.fromList(List<int>.filled(8, 128)),
        rowStride: 4,
        pixelStride: 1,
      ),
      u: CameraYuvPlane(
        bytes: Uint8List.fromList([128, 77, 128]),
        rowStride: 3,
        pixelStride: 2,
      ),
      v: CameraYuvPlane(
        bytes: Uint8List.fromList([128, 88, 128]),
        rowStride: 3,
        pixelStride: 2,
      ),
    );
    expect(rgb.length, 24);
    expect(rgb.sublist(0, 3), rgb.sublist(6, 9));
  });

  test('rejects malformed camera buffers', () {
    expect(
      () => cameraYuv420ToRgb(
        width: 2,
        height: 2,
        y: CameraYuvPlane(bytes: Uint8List(1), rowStride: 2, pixelStride: 1),
        u: CameraYuvPlane(bytes: Uint8List(1), rowStride: 1, pixelStride: 1),
        v: CameraYuvPlane(bytes: Uint8List(1), rowStride: 1, pixelStride: 1),
      ),
      throwsFormatException,
    );
  });
}
