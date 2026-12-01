import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Inspect the original or processed pixels without the small preview card.
Future<void> showVisionImageViewer(
  BuildContext context, {
  required Uint8List bytes,
  required String title,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => VisionImageViewer(bytes: bytes, title: title),
    ),
  );
}

class VisionImageViewer extends StatefulWidget {
  const VisionImageViewer({
    required this.bytes,
    required this.title,
    super.key,
  });

  final Uint8List bytes;
  final String title;

  @override
  State<VisionImageViewer> createState() => _VisionImageViewerState();
}

class _VisionImageViewerState extends State<VisionImageViewer> {
  final TransformationController _transformation = TransformationController();
  Offset? _doubleTapPosition;

  void _toggleZoom() {
    if (_transformation.value.getMaxScaleOnAxis() > 1.01) {
      _transformation.value = Matrix4.identity();
      return;
    }
    const scale = 2.5;
    final point = _doubleTapPosition ?? Offset.zero;
    final matrix = Matrix4.identity();
    matrix.setEntry(0, 0, scale);
    matrix.setEntry(1, 1, scale);
    matrix.setEntry(0, 3, -point.dx * (scale - 1));
    matrix.setEntry(1, 3, -point.dy * (scale - 1));
    _transformation.value = matrix;
  }

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
        actions: [
          IconButton(
            key: const Key('vision_viewer_reset'),
            tooltip: 'Fit image',
            onPressed: () => _transformation.value = Matrix4.identity(),
            icon: const Icon(Icons.fit_screen),
          ),
        ],
      ),
      body: SafeArea(
        child: GestureDetector(
          onDoubleTapDown: (details) => _doubleTapPosition = details.localPosition,
          onDoubleTap: _toggleZoom,
          child: InteractiveViewer(
            key: const Key('vision_image_viewer'),
            transformationController: _transformation,
            minScale: 0.5,
            maxScale: 8,
            child: Center(
              child: Image.memory(
                widget.bytes,
                key: const Key('vision_viewer_image'),
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
