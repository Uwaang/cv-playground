import 'dart:async';

import 'package:camera/camera.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_app/features/vision_demo/vision_camera_pixels.dart';
import 'package:flutter_app/features/vision_demo/vision_camera_processor_native.dart'
    if (dart.library.js_interop) 'vision_camera_processor_web.dart'
    as processing;
import 'package:flutter_app/features/vision_demo/vision_camera_yolo_native.dart'
    if (dart.library.js_interop) 'vision_camera_yolo_web.dart'
    as yolo;
import 'package:flutter_app/features/vision_demo/vision_camera_yolo_result.dart';
import 'package:flutter_app/features/vision_demo/vision_camera_yuv.dart';
import 'package:flutter_app/features/vision_demo/vision_canny_processor_native.dart'
    if (dart.library.js_interop) 'vision_canny_processor_web.dart'
    as images;
import 'package:flutter_app/features/vision_demo/vision_model_download.dart';
import 'package:flutter_app/features/vision_demo/vision_models.dart';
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
  String? _modelPath;
  String? _modelName;
  String? _depthModelPath;
  VisionRuntime _yoloRuntime = VisionRuntime.openCv;
  int _modelRevision = 0;
  bool _stagingModel = false;
  String _inferenceMetadata = '';
  int? _inferenceMilliseconds;
  Uint8List? _processed;
  double _processedAspect = 3 / 4;
  VisionOperation _operation = VisionOperation.canny;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastSubmitMs = 0;
  int _completed = 0;
  int _lastFpsMs = 0;
  double _fps = 0;

  static const _deviceDegrees = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  static const _liveOperations = [
    VisionOperation.canny,
    VisionOperation.grayscale,
    VisionOperation.gaussian,
    VisionOperation.sobel,
    VisionOperation.laplacian,
    VisionOperation.contours,
    VisionOperation.yolo,
    VisionOperation.depth,
  ];

  // Smaller than the still-image default, to keep live depth usable on a CPU.
  static const _liveDepthInputSize = 252.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(_setup());
    }
  }

  Future<void> _chooseOnnxModel() async {
    if (_stagingModel || _initializing) return;
    try {
      const types = XTypeGroup(label: 'ONNX model', extensions: ['onnx']);
      final selected = await openFile(acceptedTypeGroups: [types]);
      if (selected == null) return;
      if (await selected.length() > 128 * 1024 * 1024) {
        throw const FormatException('Choose a YOLO .onnx file under 128 MB.');
      }
      final bytes = await selected.readAsBytes();
      // Every selection is staged to the same file, so stop submitting YOLO
      // frames while it is rewritten and drop results of the previous model.
      // Do not bump _generation here: the picker pauses and resumes the app,
      // and a concurrent _setup() would treat its own epoch as stale and stop.
      _stagingModel = true;
      _modelRevision++;
      final path = await yolo.stageCameraYoloModel(bytes);
      if (!mounted) return;
      setState(() {
        _modelPath = path;
        _modelName = selected.name;
        _error = null;
        _processed = null;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'ONNX model selection failed: $error');
    } finally {
      _stagingModel = false;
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

  /// Whether a finished frame still matches what the user is looking at.
  bool _isCurrent(int epoch, VisionOperation operation, int modelRevision) =>
      mounted && epoch == _generation && !_paused && operation == _operation && (!operation.needsModel || modelRevision == _modelRevision);

  void _onFrame(CameraImage frame, int epoch) {
    if (_processing || _paused || !mounted || epoch != _generation) return;
    final operation = _operation;
    final modelPath = operation == VisionOperation.depth ? _depthModelPath : _modelPath;
    if (operation.needsModel && modelPath == null) return;
    if (operation == VisionOperation.yolo && _stagingModel) return;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastSubmitMs < (operation.needsModel ? 500 : 120)) {
      return;
    }
    if (frame.planes.isEmpty || frame.format.group != ImageFormatGroup.yuv420) {
      if (_error == null) {
        setState(() => _error = 'Unsupported camera image format.');
      }
      return;
    }
    if (operation.needsModel && frame.planes.length != 3) {
      if (_error == null) {
        setState(
          () => _error = 'Models require a 3-plane Android YUV420 camera frame.',
        );
      }
      return;
    }
    _lastSubmitMs = now;
    _processing = true;
    final plane = frame.planes.first;
    final yBytes = Uint8List.fromList(plane.bytes);
    final width = frame.width;
    final height = frame.height;
    final rowStride = plane.bytesPerRow;
    final pixelStride = plane.bytesPerPixel ?? 1;
    final modelRevision = _modelRevision;
    // CameraPreview rotates the sensor image for display; rotate the frame
    // the same way so the OpenCV output matches it.
    final camera = _cameras[_cameraIndex];
    final frontFacing = camera.lensDirection == CameraLensDirection.front;
    final rotation = cameraFrameRotation(
      sensorOrientation: camera.sensorOrientation,
      deviceDegrees: _deviceDegrees[_controller?.value.deviceOrientation] ?? 0,
      frontFacing: frontFacing,
    );
    final aspect = rotation % 180 == 0 ? width / height : height / width;
    final Future<CameraYoloResult> request;
    if (operation.needsModel) {
      CameraYuvPlane snapshot(Plane p) => CameraYuvPlane(
        bytes: Uint8List.fromList(p.bytes),
        rowStride: p.bytesPerRow,
        pixelStride: p.bytesPerPixel ?? 1,
      );
      request = yolo.processCameraModelFrame(
        width: width,
        height: height,
        y: snapshot(frame.planes[0]),
        u: snapshot(frame.planes[1]),
        v: snapshot(frame.planes[2]),
        modelPath: modelPath!,
        operation: operation,
        runtime: operation == VisionOperation.depth ? VisionRuntime.onnxRuntime : _yoloRuntime,
        parameterA: operation == VisionOperation.depth ? _liveDepthInputSize : operation.defaultA,
        parameterB: operation.defaultB,
        rotation: rotation,
        mirror: frontFacing,
      );
    } else {
      request = processing
          .processCameraGrayFrame(
            yBytes,
            width: width,
            height: height,
            rowStride: rowStride,
            pixelStride: pixelStride,
            operation: operation,
            rotation: rotation,
            mirror: frontFacing,
          )
          .then(
            (png) => CameraYoloResult(png: png, metadata: '', elapsedMs: 0),
          );
    }
    unawaited(
      request
          .then((result) {
            if (!_isCurrent(epoch, operation, modelRevision)) return;
            final stamp = _clock.elapsedMilliseconds;
            _completed++;
            if (stamp - _lastFpsMs >= 1000) {
              _fps = _completed * 1000 / (stamp - _lastFpsMs);
              _completed = 0;
              _lastFpsMs = stamp;
            }
            setState(() {
              _processed = result.png;
              _processedAspect = aspect;
              _inferenceMetadata = result.metadata;
              _inferenceMilliseconds = operation.needsModel ? result.elapsedMs : null;
              _error = null;
            });
          })
          .catchError((Object error) {
            if (_isCurrent(epoch, operation, modelRevision)) {
              setState(() => _error = 'Frame processing failed: $error');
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
                    items: [
                      for (final op in _liveOperations) DropdownMenuItem(value: op, child: Text(op.label)),
                    ],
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
              if (_operation == VisionOperation.yolo) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _initializing ? null : _chooseOnnxModel,
                  icon: const Icon(Icons.model_training),
                  label: Text(_modelName ?? 'Choose local YOLO .onnx'),
                ),
                const Text(
                  'Raw YOLOv8/YOLO11 640×640 ONNX on CPU; no model is bundled or uploaded.',
                ),
                if (_modelPath == null) const Text('Choose a model to start inference.'),
                if (images.onnxRuntimeVersion != null)
                  VisionRuntimeSelector(
                    value: _yoloRuntime,
                    onChanged: (runtime) => setState(() {
                      // Drop a pending result of the previous runtime.
                      _modelRevision++;
                      _yoloRuntime = runtime;
                    }),
                  ),
              ],
              if (_operation == VisionOperation.depth) ...[
                const SizedBox(height: 8),
                if (images.onnxRuntimeVersion == null)
                  const Text('This operation needs ONNX Runtime, which is not available on this device.')
                else
                  VisionModelDownload(
                    model: depthAnythingV2Small,
                    enabled: !_initializing,
                    onChanged: (path) => setState(() {
                      _modelRevision++;
                      _depthModelPath = path;
                      _processed = null;
                    }),
                  ),
              ],
              if (_initializing) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_error != null)
                TextButton.icon(
                  onPressed: _initializing ? null : _setup,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry camera'),
                ),
              Text(
                'Processed FPS: ${_fps.toStringAsFixed(1)} · low-resolution CPU mode',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              // CameraPreview sizes itself for the current orientation;
              // a fixed landscape box would distort it in portrait.
              if (controller != null && controller.value.isInitialized)
                CameraPreview(controller)
              else
                const SizedBox(
                  height: 200,
                  child: Center(child: Text('Camera preview')),
                ),
              const SizedBox(height: 16),
              Text(
                'OpenCV processed output',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              AspectRatio(
                aspectRatio: _processedAspect,
                child: ColoredBox(
                  color: Colors.black,
                  child: _processed == null
                      ? const Center(
                          child: Text(
                            'Awaiting frames',
                            style: TextStyle(color: Colors.white),
                          ),
                        )
                      : Image.memory(
                          _processed!,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        ),
                ),
              ),
              if (_operation.needsModel && _inferenceMilliseconds != null)
                Text(
                  'Whole frame: ${_inferenceMilliseconds}ms · $_inferenceMetadata',
                ),
              const SizedBox(height: 8),
              const Text(
                'The preview is direct from the camera; the result is sampled OpenCV output '
                '(grayscale, color boxes for YOLO, or a depth color map). '
                'This is a correctness-first CPU pipeline, not a 30 FPS production renderer.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
