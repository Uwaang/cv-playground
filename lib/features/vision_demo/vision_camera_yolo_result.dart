import 'dart:typed_data';

/// Output of a locally processed camera inference frame.
class CameraYoloResult {
  const CameraYoloResult({
    required this.png,
    required this.metadata,
    required this.elapsedMs,
  });

  final Uint8List png;
  final String metadata;
  final int elapsedMs;
}
