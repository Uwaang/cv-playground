# v1.1.0 — ONNX Runtime and depth estimation

## Intended behavior
- Add **Depth Anything V2 Small** for still images and the Android live camera. The 27 MB model is downloaded only on request, verified and removable.
- Add ONNX Runtime 1.32.0 (CPU) next to OpenCV DNN. YOLO can use either; **Compare runtimes** reports speed and output difference on the image screen.
- Show the runtime's own message when a model cannot be loaded or run.
- New app icon and splash screen; the name is CV Playground on every platform.
- Linux and Windows apps now contain the native libraries. Earlier desktop CI builds lacked them, so their image processing could not work.
- GPU and NPU acceleration is not part of this release. Details: [Model runtimes](VISION_ENGINE.md#model-runtimes).

## Acceptance / risks
- [x] Linux x64 container: native smoke test; real YOLOv8n and depth models on both runtimes (OpenCV DNN cannot load the depth model).
- [x] Linux CI bundle run in a container with a virtual display: model download, image selection and depth output.
- [ ] Windows and macOS apps: run the same flow on a real machine.
- [ ] CI: format, analyze, tests, 7-platform matrix, native C++ builds.
- [ ] Android device: download, cancel and delete the model; depth on an image and on both cameras; YOLO with each runtime; compare runtimes; offline error.
- [ ] Android device: icon in round and square launcher masks, splash in light and dark mode.
- [ ] Several minutes of live depth: temperature and memory.
- [ ] The release APK drops x86_64 (emulators only). ONNX Runtime still adds about 36 MB for arm64 and 26 MB for 32-bit ARM; record the final size.
- [ ] Publish signed v1.1.0 only after review; check Obtainium v1.0.3 → v1.1.0.
