import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_app/features/vision_demo/vision_camera_processor_native.dart'
    if (dart.library.js_interop) 'vision_camera_processor_web.dart'
    as processing;
import 'package:flutter_app/features/vision_demo/vision_operations.dart';

/// Android-first proof of the live camera -> OpenCV native FFI path.
/// Frames are sampled with backpressure; no frame queue or network upload.
class VisionCameraPage extends StatefulWidget {
  const VisionCameraPage({super.key});

  @override
  State<VisionCameraPage> createState() => _VisionCameraPageState();
}

class _VisionCameraPageState extends State<VisionCameraPage> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  int _generation = 0;
  bool _processing = false;
  bool _initializing = false;
  bool _paused = false;
  String? _error;
  Uint8List? _processed;
  VisionOperation _operation = VisionOperation.canny;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastSubmitMs = 0;
  int _completed = 0;
  int _lastFpsMs = 0;
  double _fps = 0;

  static const _liveOperations = [
    VisionOperation.canny,
    VisionOperation.grayscale,
    VisionOperation.gaussian,
    VisionOperation.sobel,
    VisionOperation.laplacian,
    VisionOperation.contours,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(_setup());
    }
  }

  Future<void> _setup({int? cameraIndex}) async {
    final epoch = ++_generation;
    if (mounted) {
      setState(() {
        _initializing = true;
        _error = null;
        _processed = null;
      });
    }
    final previous = _controller;
    _controller = null;
    try {
      if (previous != null) {
        if (previous.value.isStreamingImages) await previous.stopImageStream();
        await previous.dispose();
      }
      if (_cameras.isEmpty) _cameras = await availableCameras();
      if (_cameras.isEmpty) throw StateError('No cameras found on this device.');
      final selected = cameraIndex ?? _cameraIndex;
      _cameraIndex = selected % _cameras.length;
      final controller = CameraController(
        _cameras[_cameraIndex],
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (!mounted || epoch != _generation) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      await controller.startImageStream((frame) => _onFrame(frame, epoch));
      if (mounted && epoch == _generation) {
        setState(() {
          _initializing = false;
          _paused = false;
        });
      }
    } on CameraException catch (error) {
      if (mounted && epoch == _generation) {
        setState(() {
          _error = 'Camera unavailable: ${error.description ?? error.code}';
          _initializing = false;
        });
      }
    } on Object catch (error) {
      if (mounted && epoch == _generation) {
        setState(() {
          _error = 'Camera could not start: $error';
          _initializing = false;
        });
      }
    }
  }

  void _onFrame(CameraImage frame, int epoch) {
    if (_processing || _paused || !mounted || epoch != _generation) return;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastSubmitMs < 120) return; // At most ~8 requested frames/s.
    if (frame.planes.isEmpty || frame.format.group != ImageFormatGroup.yuv420) {
      if (_error == null) setState(() => _error = 'Unsupported camera image format.');
      return;
    }
    _lastSubmitMs = now;
    _processing = true;
    final plane = frame.planes.first;
    // Copy the luminance plane before the camera plugin reuses its buffers.
    final yBytes = Uint8List.fromList(plane.bytes);
    final width = frame.width;
    final height = frame.height;
    final rowStride = plane.bytesPerRow;
    final pixelStride = plane.bytesPerPixel ?? 1;
    final operation = _operation;
    unawaited(
      processing
          .processCameraGrayFrame(
            yBytes,
            width: width,
            height: height,
            rowStride: rowStride,
            pixelStride: pixelStride,
            operation: operation,
          )
          .then((png) {
            if (!mounted || epoch != _generation) return;
            final stamp = _clock.elapsedMilliseconds;
            _completed++;
            if (stamp - _lastFpsMs >= 1000) {
              _fps = _completed * 1000 / (stamp - _lastFpsMs);
              _completed = 0;
              _lastFpsMs = stamp;
            }
            setState(() {
              _processed = png;
              _error = null;
            });
          })
          .catchError((Object error) {
            if (mounted && epoch == _generation) {
              setState(() => _error = 'OpenCV frame failed: $error');
            }
          })
          .whenComplete(() {
            _processing = false;
          }),
    );
  }

  Future<void> _togglePause() async {
    final camera = _controller;
    if (camera == null) return;
    try {
      if (_paused) {
        await camera.startImageStream((frame) => _onFrame(frame, _generation));
      } else if (camera.value.isStreamingImages) {
        await camera.stopImageStream();
      }
      if (mounted) setState(() => _paused = !_paused);
    } on Object catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _generation++;
      final old = _controller;
      _controller = null;
      if (old != null) unawaited(old.dispose());
      if (mounted) {
        setState(() {
          _paused = true;
          _processed = null;
        });
      }
    } else if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_setup());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    final old = _controller;
    if (old != null) unawaited(old.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final supported = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Live OpenCV camera')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!supported)
              const Text('Live camera processing is currently Android-only.')
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  DropdownButton<VisionOperation>(
                    value: _operation,
                    items: [for (final op in _liveOperations) DropdownMenuItem(value: op, child: Text(op.label))],
                    onChanged: (op) {
                      if (op != null) {
                        setState(() {
                          _operation = op;
                          _processed = null;
                        });
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'Switch camera',
                    onPressed: _initializing || _cameras.length < 2 ? null : () => _setup(cameraIndex: _cameraIndex + 1),
                    icon: const Icon(Icons.flip_camera_android),
                  ),
                  IconButton(
                    tooltip: _paused ? 'Resume' : 'Pause',
                    onPressed: (controller?.value.isInitialized ?? false) && !_initializing ? _togglePause : null,
                    icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                  ),
                ],
              ),
              if (_initializing) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              if (_error != null)
                TextButton.icon(
                  onPressed: _initializing ? null : _setup,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry camera'),
                ),
              Text('Processed FPS: ${_fps.toStringAsFixed(1)} · low-resolution CPU mode', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              if (controller != null && controller.value.isInitialized)
                AspectRatio(
                  aspectRatio: controller.value.aspectRatio,
                  child: CameraPreview(controller),
                )
              else
                const SizedBox(height: 200, child: Center(child: Text('Camera preview'))),
              const SizedBox(height: 16),
              Text('OpenCV processed output', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              AspectRatio(
                aspectRatio: 4 / 3,
                child: ColoredBox(
                  color: Colors.black,
                  child: _processed == null
                      ? const Center(
                          child: Text('Awaiting frames', style: TextStyle(color: Colors.white)),
                        )
                      : Image.memory(_processed!, fit: BoxFit.contain, gaplessPlayback: true),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The preview is direct from the camera; the result is sampled grayscale OpenCV output. '
                'This is a correctness-first CPU pipeline, not a 30 FPS production renderer.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
