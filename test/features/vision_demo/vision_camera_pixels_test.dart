import 'dart:typed_data';

import 'package:flutter_app/features/vision_demo/vision_camera_pixels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compacts padded Android luminance plane', () {
    final pixels = compactLumaPlane(
      Uint8List.fromList([1, 2, 3, 99, 4, 5, 6, 99]),
      width: 3,
      height: 2,
      rowStride: 4,
      pixelStride: 1,
    );
    expect(pixels, [1, 2, 3, 4, 5, 6]);
  });

  test('supports pixel stride and rejects malformed buffers', () {
    expect(
      compactLumaPlane(
        Uint8List.fromList([7, 0, 8, 0, 9, 0]),
        width: 2,
        height: 1,
        rowStride: 4,
        pixelStride: 2,
      ),
      [7, 8],
    );
    expect(
      () => compactLumaPlane(
        Uint8List(2),
        width: 3,
        height: 2,
        rowStride: 3,
        pixelStride: 1,
      ),
      throwsFormatException,
    );
  });
}
