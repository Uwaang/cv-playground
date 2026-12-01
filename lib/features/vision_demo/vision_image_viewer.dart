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
    );
  }
}
