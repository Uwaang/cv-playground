import 'dart:typed_data';

import 'package:flutter_app/features/vision_demo/vision_camera_pixels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cameraFrameRotation', () {
    test('back camera compensates sensor against device orientation', () {
      expect(cameraFrameRotation(sensorOrientation: 90, deviceDegrees: 0, frontFacing: false), 90);
      expect(cameraFrameRotation(sensorOrientation: 90, deviceDegrees: 90, frontFacing: false), 0);
      expect(cameraFrameRotation(sensorOrientation: 90, deviceDegrees: 270, frontFacing: false), 180);
    });

    test('front camera adds device orientation', () {
      expect(cameraFrameRotation(sensorOrientation: 270, deviceDegrees: 0, frontFacing: true), 270);
      expect(cameraFrameRotation(sensorOrientation: 270, deviceDegrees: 90, frontFacing: true), 0);
    });
  });

  group('orientPixels', () {
    // 3x2 source:
    // 1 2 3
    // 4 5 6
    final source = Uint8List.fromList([1, 2, 3, 4, 5, 6]);

    OrientedPixels orient(int rotation, {bool mirror = false}) =>
        orientPixels(source, width: 3, height: 2, channels: 1, rotation: rotation, mirror: mirror);

    test('keeps the buffer when no change is needed', () {
      final result = orient(0);
      expect(result.pixels, same(source));
      expect([result.width, result.height], [3, 2]);
    });

    test('rotates 90 degrees clockwise', () {
      final result = orient(90);
      expect([result.width, result.height], [2, 3]);
      expect(result.pixels, [4, 1, 5, 2, 6, 3]);
    });

    test('rotates 180 and 270 degrees clockwise', () {
      expect(orient(180).pixels, [6, 5, 4, 3, 2, 1]);
      final result = orient(270);
      expect([result.width, result.height], [2, 3]);
      expect(result.pixels, [3, 6, 2, 5, 1, 4]);
    });

    test('mirrors after rotating', () {
      expect(orient(0, mirror: true).pixels, [3, 2, 1, 6, 5, 4]);
      expect(orient(270, mirror: true).pixels, [6, 3, 5, 2, 4, 1]);
    });

    test('moves whole RGB pixels', () {
      final rgb = Uint8List.fromList([1, 1, 1, 2, 2, 2]);
      final result = orientPixels(rgb, width: 2, height: 1, channels: 3, rotation: 90, mirror: false);
      expect([result.width, result.height], [1, 2]);
      expect(result.pixels, [1, 1, 1, 2, 2, 2]);
    });

    test('rejects malformed input', () {
      expect(
        () => orientPixels(Uint8List(5), width: 3, height: 2, channels: 1, rotation: 0, mirror: false),
        throwsFormatException,
      );
    });
  });
}
