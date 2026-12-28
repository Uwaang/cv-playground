# v1.0.3 — Android camera + local YOLO inference

## Intended behavior
- Extend the v1.0.2 camera screen with an optional **YOLO ONNX detection** operation.
- User explicitly chooses a local raw 640×640 YOLOv8/YOLO11 ONNX file (<=128 MB). The app does not bundle, upload, or download weights.
- Convert CameraImage YUV_420_888 to RGB888 respecting plane row/pixel stride; run existing C++ OpenCV DNN on CPU via a worker isolate, draw annotated boxes, and display the result below the camera preview.
- Backpressure: at most one in-flight inference request. Sample no more than ~2 requested frames/second; actual throughput depends on phone/model.
- Show processed FPS, inference + PNG encode latency, and detection metadata. Preserve grayscale camera operations.
- Cache the OpenCV model for consecutive frames when path, file size and mtime have not changed. Choosing another model pauses YOLO submissions while it is staged and discards results computed with the previous model. Model inference is mutex-serialized to avoid sharing one cv::dnn::Net concurrently.

## Acceptance / risks
- [ ] CI: Flutter format, analyze/tests, 7-platform matrix, Web fallback and native C++ build.
- [x] Test on Android device (user report, 2026-12-28: camera orientation and YOLO work): select compatible .onnx, camera front/back, YUV color correctness, rotation/mirroring, boxes/labels and model switching.
- [ ] Not checked yet: multiple minutes of CPU and temperature behavior, errors with invalid model and background/foreground transitions.
- [x] Publish signed v1.0.3; check Obtainium v1.0.2 → v1.0.3.
- Frames are rotated by the camera sensor orientation and device orientation (and mirrored for the front camera) before OpenCV, so the result image has the same orientation as CameraPreview and YOLO sees upright objects. It is still a separate result image, **not an overlay drawn onto CameraPreview**; check orientation on a device for each lens and rotation.
- No ORT in this release; it is planned for v1.1.0.
