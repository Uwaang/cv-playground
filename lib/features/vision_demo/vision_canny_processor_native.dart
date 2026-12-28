import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_app/features/vision_demo/canny_result.dart';
import 'package:flutter_app/features/vision_demo/vision_models.dart';
import 'package:flutter_app/features/vision_demo/vision_operations.dart';
import 'package:flutter_app/features/vision_demo/vision_pixels.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:vision_engine/vision_engine.dart' as vision;

bool get isNativeCannySupported => true;
bool get isNativeVisionSupported => true;

/// Null on platforms without a bundled ONNX Runtime.
String? get onnxRuntimeVersion => vision.onnxRuntimeVersion;

vision.VisionBackend toBackend(VisionRuntime runtime) => vision.VisionBackend.values.byName(runtime.name);

vision.VisionModelTask toModelTask(VisionOperation operation) => switch (operation) {
  VisionOperation.yolo => vision.VisionModelTask.yolo,
  VisionOperation.depth => vision.VisionModelTask.depth,
  _ => throw ArgumentError.value(operation, 'operation', 'does not use a model'),
};

/// Stage local model weights for mobile file pickers that return content URIs.
Future<String> stageOnnxModel(Uint8List bytes) async {
  if (bytes.isEmpty || bytes.length > 128 * 1024 * 1024) {
    throw const FormatException('Choose an ONNX model under 128 MB.');
  }
  final directory = await getTemporaryDirectory();
  final file = File('${directory.path}/cv-playground-model.onnx');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// Keeps decoding, OpenCV FFI and PNG encoding off the Flutter UI isolate.
Future<VisionResult> runVision(
  Uint8List encodedImage, {
  required VisionOperation operation,
  required double parameterA,
  required double parameterB,
  Uint8List? secondImage,
  String? modelPath,
  VisionRuntime runtime = VisionRuntime.openCv,
}) {
  return Isolate.run(
    () => _processImage(
      encodedImage,
      operation,
      parameterA,
      parameterB,
      secondImage,
      modelPath,
      runtime,
    ),
  );
}

/// Latency and output difference of both CPU runtimes for the same model.
Future<String> compareRuntimes(
  Uint8List encodedImage, {
  required VisionOperation operation,
  required double parameterA,
  required String modelPath,
}) {
  return Isolate.run(() {
    final image = _decodeInput(encodedImage);
    return vision.compareBackends(
      toRgb888(image),
      width: image.width,
      height: image.height,
      task: toModelTask(operation),
      modelPath: modelPath,
      parameterA: parameterA,
    );
  });
}

Future<CannyResult> runCanny(
  Uint8List encodedImage, {
  required int lowThreshold,
  required int highThreshold,
}) async {
  final result = await runVision(
    encodedImage,
    operation: VisionOperation.canny,
    parameterA: lowThreshold.toDouble(),
    parameterB: highThreshold.toDouble(),
  );
  return CannyResult(
    png: result.png,
    width: result.width,
    height: result.height,
    openCvVersion: result.openCvVersion,
  );
}

/// Upright input limited to 1024 pixels on the longest side.
img.Image _decodeInput(Uint8List encoded) {
  final decoded = img.decodeImage(encoded);
  if (decoded == null) {
    throw const FormatException('Could not decode image as PNG or JPEG.');
  }
  final upright = img.bakeOrientation(decoded);
  const maxDimension = 1024;
  final longest = upright.width > upright.height ? upright.width : upright.height;
  if (longest <= maxDimension) return upright;
  final scale = maxDimension / longest;
  return img.copyResize(
    upright,
    width: (upright.width * scale).round().clamp(1, maxDimension),
    height: (upright.height * scale).round().clamp(1, maxDimension),
  );
}

VisionResult _processImage(
  Uint8List encoded,
  VisionOperation operation,
  double a,
  double b,
  Uint8List? secondImage,
  String? modelPath,
  VisionRuntime runtime,
) {
  final image = _decodeInput(encoded);
  final width = image.width;
  final height = image.height;
  final useColor = operation.needsModel;
  final grayscale = useColor ? null : _toGray(image);

  Uint8List? second;
  if (secondImage != null) {
    final pairedDecoded = img.decodeImage(secondImage);
    if (pairedDecoded == null) {
      throw const FormatException('Could not decode second image.');
    }
    final paired = img.bakeOrientation(pairedDecoded);
    second = _toGray(img.copyResize(paired, width: width, height: height));
  }

  final nativeResult = useColor
      ? vision.inferRgb(
          toRgb888(image),
          width: width,
          height: height,
          task: toModelTask(operation),
          backend: toBackend(runtime),
          modelPath: modelPath!,
          parameterA: a,
          parameterB: b,
        )
      : vision.processGray(
          grayscale!,
          width: width,
          height: height,
          operation: operation.id,
          parameterA: a,
          parameterB: b,
          second: second,
          modelPath: modelPath,
        );
  final output = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final index = y * width + x;
      if (useColor) {
        final rgbIndex = index * 3;
        output.setPixelRgb(
          x,
          y,
          nativeResult.pixels[rgbIndex],
          nativeResult.pixels[rgbIndex + 1],
          nativeResult.pixels[rgbIndex + 2],
        );
      } else {
        final value = nativeResult.pixels[index];
        output.setPixelRgb(x, y, value, value, value);
      }
    }
  }
  return VisionResult(
    png: Uint8List.fromList(img.encodePng(output)),
    width: width,
    height: height,
    openCvVersion: vision.openCvVersion,
    metadata: nativeResult is vision.VisionInferenceResult
        ? '${runtime.label} · ${nativeResult.inferenceMs.round()} ms inference\n${nativeResult.metadata}'
        : nativeResult.metadata,
  );
}

Uint8List _toGray(img.Image image) {
  final width = image.width;
  final height = image.height;
  final grayscale = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final pixel = image.getPixel(x, y);
      // Composite transparent source pixels onto white.
      final maxValue = pixel.maxChannelValue;
      final alpha = pixel.a.toDouble() / maxValue;
      final r = (pixel.r.toDouble() / maxValue) * 255 * alpha + 255 * (1 - alpha);
      final g = (pixel.g.toDouble() / maxValue) * 255 * alpha + 255 * (1 - alpha);
      final b = (pixel.b.toDouble() / maxValue) * 255 * alpha + 255 * (1 - alpha);
      grayscale[y * width + x] = ((77 * r + 150 * g + 29 * b) / 256).round().clamp(0, 255);
    }
  }
  return grayscale;
}
