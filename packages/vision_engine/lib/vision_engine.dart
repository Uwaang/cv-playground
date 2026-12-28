/// Minimal public API to the in-repository OpenCV C++ engine.
/// Camera integration and Web support are intentionally separate decisions.
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

@Native<Int32 Function()>(symbol: 'vision_engine_abi_version')
external int _abiVersion();

@Native<Pointer<Char> Function()>(symbol: 'vision_engine_opencv_version')
external Pointer<Char> _opencvVersion();

@Native<Int32 Function(Pointer<Uint8>, Int32, Int32, Int32, Pointer<Uint8>, Int32, Double, Double)>(symbol: 'vision_engine_canny_gray')
external int _cannyGray(
  Pointer<Uint8> input,
  int width,
  int height,
  int inputStride,
  Pointer<Uint8> output,
  int outputStride,
  double lowThreshold,
  double highThreshold,
);

int get visionEngineAbiVersion => _abiVersion();

String get openCvVersion => _opencvVersion().cast<Utf8>().toDartString();

/// Canny on a packed 8-bit grayscale image (not RGB/YUV camera planes).
///
/// This first implementation copies both buffers across FFI. It is suitable
/// for still-image validation; real-time streaming needs a separate buffer API.
Uint8List cannyGray(
  Uint8List grayscale, {
  required int width,
  required int height,
  required double lowThreshold,
  required double highThreshold,
}) {
  if (width <= 0 || height <= 0 || grayscale.length != width * height || lowThreshold < 0 || highThreshold < lowThreshold) {
    throw ArgumentError('Invalid dimensions, input length or Canny thresholds.');
  }

  final input = calloc<Uint8>(grayscale.length);
  final output = calloc<Uint8>(grayscale.length);
  try {
    input.asTypedList(grayscale.length).setAll(0, grayscale);
    final status = _cannyGray(input, width, height, width, output, width, lowThreshold, highThreshold);
    if (status != 0) {
      throw StateError('OpenCV Canny failed: native error $status');
    }
    return Uint8List.fromList(output.asTypedList(grayscale.length));
  } finally {
    calloc.free(output);
    calloc.free(input);
  }
}

/// A grayscale output owned by Dart and optional native diagnostic summary.
class VisionNativeResult {
  const VisionNativeResult({required this.pixels, required this.metadata});

  final Uint8List pixels;
  final String metadata;
}

@Native<
  Int32 Function(
    Pointer<Uint8>,
    Int32,
    Int32,
    Int32,
    Pointer<Uint8>,
    Int32,
    Pointer<Uint8>,
    Int32,
    Int32,
    Double,
    Double,
    Pointer<Utf8>,
    Pointer<Uint8>,
    Int32,
  )
>(symbol: 'vision_engine_process_gray')
external int _processGray(
  Pointer<Uint8> input,
  int width,
  int height,
  int inputStride,
  Pointer<Uint8> second,
  int secondStride,
  Pointer<Uint8> output,
  int outputStride,
  int operation,
  double parameterA,
  double parameterB,
  Pointer<Utf8> modelPath,
  Pointer<Uint8> metadata,
  int metadataCapacity,
);

/// Executes the native operation registry. The second image must have the
/// same dimensions; optional model weights are a local .onnx file, not bundled.
VisionNativeResult processGray(
  Uint8List grayscale, {
  required int width,
  required int height,
  required int operation,
  double parameterA = 0,
  double parameterB = 0,
  Uint8List? second,
  String? modelPath,
}) {
  if (width <= 0 ||
      height <= 0 ||
      width > 4096 ||
      height > 4096 ||
      grayscale.length != width * height ||
      (second != null && second.length != grayscale.length) ||
      operation < 0 ||
      operation > 36 ||
      !parameterA.isFinite ||
      !parameterB.isFinite) {
    throw ArgumentError('Invalid image size, pair, or operation parameters.');
  }
  final input = calloc<Uint8>(grayscale.length);
  final output = calloc<Uint8>(grayscale.length);
  final paired = second == null ? nullptr.cast<Uint8>() : calloc<Uint8>(second.length);
  final model = modelPath == null ? nullptr.cast<Utf8>() : modelPath.toNativeUtf8();
  const metadataCapacity = 2048;
  final metadata = calloc<Uint8>(metadataCapacity);
  try {
    input.asTypedList(grayscale.length).setAll(0, grayscale);
    if (second != null) paired.asTypedList(second.length).setAll(0, second);
    final status = _processGray(
      input,
      width,
      height,
      width,
      paired,
      second == null ? 0 : width,
      output,
      width,
      operation,
      parameterA,
      parameterB,
      model,
      metadata,
      metadataCapacity,
    );
    if (status != 0) {
      if (status == -4) {
        throw StateError(
          'Not enough image features, or unsupported ONNX output shape. '
          'Try another image pair or standard raw YOLOv8/YOLO11 ONNX export.',
        );
      }
      throw StateError('OpenCV operation $operation failed (native error $status).');
    }
    return VisionNativeResult(
      pixels: Uint8List.fromList(output.asTypedList(grayscale.length)),
      metadata: metadata.cast<Utf8>().toDartString(),
    );
  } finally {
    calloc.free(metadata);
    if (modelPath != null) calloc.free(model);
    if (second != null) calloc.free(paired);
    calloc.free(output);
    calloc.free(input);
  }
}

/// CPU runtimes for ONNX models. Indexes are the native backend values.
enum VisionBackend {
  openCv('OpenCV DNN'),
  onnxRuntime('ONNX Runtime');

  const VisionBackend(this.label);

  final String label;
}

/// Model families with native pre- and post-processing. Indexes are the
/// native task values.
enum VisionModelTask { yolo, depth }

@Native<Pointer<Void> Function()>(symbol: 'OrtGetApiBase', assetId: 'package:vision_engine/onnxruntime.dart')
external Pointer<Void> _ortGetApiBase();

@Native<Int32 Function(Pointer<Void>)>(symbol: 'vision_engine_set_ort_api')
external int _setOrtApi(Pointer<Void> apiBase);

@Native<Int32 Function(Pointer<Uint8>, Int32)>(symbol: 'vision_engine_ort_version')
external int _ortVersion(Pointer<Uint8> version, int capacity);

/// Version of the bundled ONNX Runtime, or null where it is not available
/// (currently iOS and Intel Macs).
final String? onnxRuntimeVersion = _loadOnnxRuntime();

String? _loadOnnxRuntime() {
  try {
    if (_setOrtApi(_ortGetApiBase()) != 0) return null;
  } on ArgumentError {
    return null; // No bundled library for this platform.
  }
  const capacity = 32;
  final version = calloc<Uint8>(capacity);
  try {
    if (_ortVersion(version, capacity) != 0) return null;
    return version.cast<Utf8>().toDartString();
  } finally {
    calloc.free(version);
  }
}

/// RGB888 pixels owned by Dart, a summary and the pure inference time.
class VisionInferenceResult extends VisionNativeResult {
  const VisionInferenceResult({required super.pixels, required super.metadata, required this.inferenceMs});

  final double inferenceMs;
}

@Native<
  Int32 Function(
    Pointer<Uint8>,
    Int32,
    Int32,
    Int32,
    Pointer<Uint8>,
    Int32,
    Int32,
    Int32,
    Double,
    Double,
    Pointer<Utf8>,
    Pointer<Double>,
    Pointer<Uint8>,
    Int32,
  )
>(symbol: 'vision_engine_infer_rgb')
external int _inferRgb(
  Pointer<Uint8> input,
  int width,
  int height,
  int inputStride,
  Pointer<Uint8> output,
  int outputStride,
  int task,
  int backend,
  double parameterA,
  double parameterB,
  Pointer<Utf8> modelPath,
  Pointer<Double> milliseconds,
  Pointer<Uint8> metadata,
  int metadataCapacity,
);

@Native<Int32 Function(Pointer<Uint8>, Int32, Int32, Int32, Int32, Double, Int32, Pointer<Utf8>, Pointer<Uint8>, Int32)>(
  symbol: 'vision_engine_compare_rgb',
)
external int _compareRgb(
  Pointer<Uint8> input,
  int width,
  int height,
  int inputStride,
  int task,
  double parameterA,
  int runs,
  Pointer<Utf8> modelPath,
  Pointer<Uint8> metadata,
  int metadataCapacity,
);

void _checkRgb(Uint8List rgb, int width, int height, String modelPath) {
  if (width <= 0 || height <= 0 || width > 4096 || height > 4096 || rgb.length != width * height * 3 || modelPath.isEmpty) {
    throw ArgumentError('Invalid RGB888 input or model path.');
  }
}

void _requireBackend(VisionBackend backend) {
  if (backend == VisionBackend.onnxRuntime && onnxRuntimeVersion == null) {
    throw UnsupportedError('ONNX Runtime is not available on this platform.');
  }
}

StateError _inferenceError(int status, String details) => StateError(
  status == -4
      ? 'Unsupported ONNX output shape for this operation.'
      : 'Model inference failed (native error $status)${details.isEmpty ? '' : ': $details'}',
);

/// Runs a local ONNX model on RGB888 pixels and returns an RGB888 image of
/// the same size: annotated boxes for YOLO, a color map for depth.
///
/// [parameterA] is the confidence in percent for YOLO and the longest model
/// input side in pixels for depth. [parameterB] is the YOLO NMS percentage.
VisionInferenceResult inferRgb(
  Uint8List rgb, {
  required int width,
  required int height,
  required VisionModelTask task,
  required VisionBackend backend,
  required String modelPath,
  required double parameterA,
  double parameterB = 0,
}) {
  _checkRgb(rgb, width, height, modelPath);
  _requireBackend(backend);
  return using((arena) {
    const metadataCapacity = 2048;
    final input = arena<Uint8>(rgb.length)..asTypedList(rgb.length).setAll(0, rgb);
    final output = arena<Uint8>(rgb.length);
    final milliseconds = arena<Double>();
    final metadata = arena<Uint8>(metadataCapacity)..value = 0;
    final status = _inferRgb(
      input,
      width,
      height,
      width * 3,
      output,
      width * 3,
      task.index,
      backend.index,
      parameterA,
      parameterB,
      modelPath.toNativeUtf8(allocator: arena),
      milliseconds,
      metadata,
      metadataCapacity,
    );
    final details = _readMetadata(metadata, metadataCapacity);
    if (status != 0) throw _inferenceError(status, details);
    return VisionInferenceResult(
      pixels: Uint8List.fromList(output.asTypedList(rgb.length)),
      metadata: details,
      inferenceMs: milliseconds.value,
    );
  });
}

/// Times both CPU runtimes with the same model and preprocessed input.
String compareBackends(
  Uint8List rgb, {
  required int width,
  required int height,
  required VisionModelTask task,
  required String modelPath,
  double parameterA = 0,
  int runs = 5,
}) {
  _checkRgb(rgb, width, height, modelPath);
  _requireBackend(VisionBackend.onnxRuntime);
  return using((arena) {
    const metadataCapacity = 2048;
    final input = arena<Uint8>(rgb.length)..asTypedList(rgb.length).setAll(0, rgb);
    final metadata = arena<Uint8>(metadataCapacity)..value = 0;
    final status = _compareRgb(
      input,
      width,
      height,
      width * 3,
      task.index,
      parameterA,
      runs,
      modelPath.toNativeUtf8(allocator: arena),
      metadata,
      metadataCapacity,
    );
    final details = _readMetadata(metadata, metadataCapacity);
    if (status != 0) throw _inferenceError(status, details);
    return details;
  });
}

// Native code truncates long messages by bytes, possibly inside a character.
String _readMetadata(Pointer<Uint8> metadata, int capacity) {
  final bytes = metadata.asTypedList(capacity);
  return utf8.decode(bytes.sublist(0, bytes.indexOf(0)), allowMalformed: true);
}
