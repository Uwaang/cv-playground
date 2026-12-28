/// CPU runtimes for ONNX models. Names match VisionBackend in vision_engine,
/// which cannot be imported on the web because it uses dart:ffi.
enum VisionRuntime {
  openCv('OpenCV DNN'),
  onnxRuntime('ONNX Runtime');

  const VisionRuntime(this.label);

  final String label;
}

/// A model that the user can download. Weights are never bundled with the app.
class DownloadableModel {
  const DownloadableModel({
    required this.name,
    required this.license,
    required this.source,
    required this.url,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
  });

  final String name;
  final String license;
  final String source;

  /// Points to a fixed revision, so that size and hash stay valid.
  final String url;
  final String fileName;
  final int sizeBytes;
  final String sha256;

  String get sizeLabel => '${(sizeBytes / 1000000).round()} MB';
}

/// Only the Small variant of Depth Anything V2 is licensed under Apache-2.0.
const depthAnythingV2Small = DownloadableModel(
  name: 'Depth Anything V2 Small (int8)',
  license: 'Apache-2.0',
  source: 'huggingface.co/onnx-community/depth-anything-v2-small',
  url:
      'https://huggingface.co/onnx-community/depth-anything-v2-small/resolve/'
      '4472b7362082ad9968fee890ca0f1e5aca36b93d/onnx/model_quantized.onnx',
  fileName: 'depth-anything-v2-small-int8.onnx',
  sizeBytes: 27258801,
  sha256: 'fcf51f1b230362b28690bb9d1809bf0431f29cad20534e3f589bd7285547f20d',
);

class ModelDownloadCancelled implements Exception {
  const ModelDownloadCancelled();
}
