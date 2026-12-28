import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vision_engine/vision_engine.dart';

void main() {
  test('native engine ABI and OpenCV source version', () {
    expect(visionEngineAbiVersion, 1);
    expect(openCvVersion, startsWith('4.14.0'));
  });

  test('Canny produces a nonempty edge map for a white square', () {
    const side = 64;
    final pixels = Uint8List(side * side);
    for (var y = 16; y < 48; y++) {
      for (var x = 16; x < 48; x++) {
        pixels[y * side + x] = 255;
      }
    }
    final result = cannyGray(pixels, width: side, height: side, lowThreshold: 50, highThreshold: 150);
    expect(result.length, side * side);
    expect(result.any((value) => value != 0), isTrue);
  });

  test('bundled ONNX Runtime loads on Linux and Windows', () {
    expect(onnxRuntimeVersion, '1.32.0');
  }, testOn: 'linux || windows');

  test('native inference errors reach Dart', () {
    expect(
      () => inferRgb(
        Uint8List(32 * 32 * 3),
        width: 32,
        height: 32,
        task: VisionModelTask.depth,
        backend: VisionBackend.onnxRuntime,
        modelPath: 'missing.onnx',
        parameterA: 252,
      ),
      throwsStateError,
    );
  }, testOn: 'linux || windows');
}
