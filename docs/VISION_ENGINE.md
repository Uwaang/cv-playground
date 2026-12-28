# CV Playground Native Vision Engine

## Design

- **One application repository**: Flutter app and local Dart/C++ package.
- **OpenCV source**: official `opencv/opencv` Git submodule at `third_party/opencv`, pinned to release **4.14.0** (commit `0654a42e19`). Do not directly edit upstream OpenCV.
- **Compilation**: CMake builds OpenCV from source with `BUILD_SHARED_LIBS=OFF`; the enabled module list is `BUILD_LIST` in `packages/vision_engine/native/CMakeLists.txt` (see the operation suite below). The C++ FFI boundary is exported from one `vision_engine` shared library for platforms supporting that packaging model.
- **Initial dependency policy**: Disable Intel IPP and OpenCV Android example projects. These are optional for the first grayscale Canny smoke test and caused failures on the first Linux/Android Actions run.
- **CMake header propagation**: The bundled build exposes the public include directory of every enabled OpenCV module explicitly to `vision_engine`; linking OpenCV's static targets alone did not expose those headers on several GitHub-hosted platforms.
- **Generated headers**: OpenCV's generated `opencv2/opencv_modules.hpp` must also be reachable from the containing CMake build directory.
- **Windows CRT**: Keep OpenCV static libraries and the shared engine on the same MSVC dynamic CRT (`/MD`) using `BUILD_WITH_STATIC_CRT=OFF`. Static OpenCV linking is separate from the C runtime linking choice.
- **Native Assets logging**: The build hook uses an inherited logger level, rather than setting a named logger's level while hierarchical logging is disabled.
- **Windows smoke test**: CMake copies the engine DLL next to the CTest executable so the Windows loader can resolve it without modifying the runner's global PATH.
- **Dart integration**: `packages/vision_engine` contains `hook/build.dart` and a C ABI accessed through Dart `@Native` declarations. The native-assets CMake adapter is experimental: platform builds must verify hook output, packaging, and runtime loading before the app depends on it.
- **Current algorithm**: The new Flutter Image Playground picks PNG/JPEG with `file_selector`, downsizes to a maximum dimension of 1024 pixels, converts to grayscale in a Dart Isolate, and calls Canny through the C ABI. This is **not** a zero-copy real-time camera pipeline.
- **Web**: The page supports selecting and previewing an image, but native Canny is unavailable; WebAssembly OpenCV requires a separate bridge.
- **Camera**: Android-only live camera through the Flutter `camera` plugin (v1.0.2 grayscale operations, v1.0.3 local YOLO ONNX). Frames are sampled and copied into a worker isolate; see [v1.0.2](RELEASE_1_0_2.md) and [v1.0.3](RELEASE_1_0_3.md). Only add native camera capture if performance tests justify it.
- **ORT/Web**: not yet integrated. Web requires a separate WASM-compatible bridge; native `dart:ffi` cannot run in browsers.

## Source and build

After checkout:

```bash
git submodule update --init --recursive

# Build native engine directly (host platform; CMake 3.24+)
cmake -S packages/vision_engine/native -B build/vision-native -DCMAKE_BUILD_TYPE=Release
cmake --build build/vision-native --config Release --parallel
```

To exercise the Dart Native Assets adapter, resolve dependencies in `packages/vision_engine` and run `dart test` on a native platform. Native Flutter packaging and file selection still require independent platform CI and manual device validation.

## CI boundaries

The inherited Flutter template already compiles Web JS, Web WASM, Android, iOS, Windows, Linux and macOS. The new `native-vision.yml` separately attempts the 5 native target operating systems with source-built OpenCV. **No build or runtime pass is claimed until Actions runs succeed.** iOS packaging, Android C++ runtime bundling and loading, and browser WASM remain explicit follow-up validation tasks.

## Update policy

Change the submodule pointer in its own reviewable update. Test a normal native C++ build, the FFI ABI, and the affected platforms before adoption. Keep the C API backwards compatible where possible; version it if semantics or layout changes. Do not create per-platform code forks without a measured need.

## Remote repository

`origin` is `Uwaang/cv-playground`. The Flutter template this project was derived from is a separate repository: never push project changes to it.

## Expanded operation suite — Issue #4

The current feature branch adds a native grayscale operation registry with 37
selectable OpenCV functions. The original Canny C ABI remains available.
Input PNG/JPEG is decoded, orientation-corrected, limited to 1024 pixels on
the longest side, converted to grayscale and processed off the Flutter UI
isolate. Second images are resized to the first image size. The Dart caller
owns all buffers across the FFI boundary; metadata is copied to a bounded
caller-owned UTF-8 buffer.

Enabled modules: core, imgproc, features2d, calib3d, objdetect, dnn,
video and photo. These increase native compile time and binary size.

| Domain | Demo operations | Known limitations |
| --- | --- | --- |
| Image processing | Blur, threshold, Canny/Sobel/Laplacian, morphology, CLAHE, histogram, contours, Hough | 8-bit grayscale output |
| Features and geometry | ORB, QR, ArUco, matched keypoints, RANSAC homography | Pair matching requires suitable textured images |
| Video analysis | Dense Farneback flow and motion difference | Two selected frames only, no live camera or temporal tracker |
| Photography | Denoise, scratch inpaint, exposure fusion, blended aligned views | Scratch mask uses bright-pixel threshold; panorama is cropped to input size |
| Camera / 3D | Chessboard corner display, illustrative undistort, StereoBM disparity | No complete multi-view calibration, need rectified stereo pair |
| DNN | Local ONNX YOLO boxes and scores, CPU, COCO class names | Supports raw 640x640 YOLOv8/YOLO11-like detection outputs only |
| DNN | Depth Anything V2 Small, CPU, ONNX Runtime only | Relative depth (bright = near), no metric distance |

### Model runtimes

Models run on RGB888 through `vision_engine_infer_rgb` with one of two CPU
backends. Pre- and post-processing in `vision_engine.cpp` is shared;
`inference.cpp` only maps one float32 input tensor to one output tensor and
caches one loaded model per backend.

| Backend | Platforms | Models |
| --- | --- | --- |
| OpenCV DNN 4.14.0 | All native targets | YOLO |
| ONNX Runtime 1.32.0 | Android, Linux, Windows, macOS arm64 | YOLO, Depth Anything V2 |

- `native/CMakeLists.txt` downloads the official ONNX Runtime archive while
  building and checks its SHA-256. To upgrade, change the version and all
  hashes there, and refresh `packages/vision_engine/LICENSE`, which Flutter
  shows on the app's license page.
- The library is bundled as a second code asset, `onnxruntime.dart`. Dart passes
  its `OrtGetApiBase()` to the engine, so the engine still loads without it.
  iOS and Intel Macs have no ONNX Runtime yet and hide its features.
- OpenCV DNN 4.14.0 cannot load the depth model: its importer rejects both the
  int8 and the fp32 file (dynamic shapes). Depth therefore has no comparison.
- **Compare runtimes** (YOLO) feeds the same tensor to both backends and reports
  the median of five runs after a warm-up, plus the largest output difference.
  Memory is not measured. One Linux x64 container run with YOLOv8n and four
  threads gave 49 ms for OpenCV DNN and 32 ms for ONNX Runtime, with the same
  boxes. The same machine needed about 95 ms for int8 depth at 252 pixels and
  170 ms at 392. Phone numbers have not been recorded yet.

### Models and licensing

The app does not bundle, share or upload model weights. The depth model
(27 MB, int8, Apache-2.0) is downloaded from a pinned Hugging Face revision only
after the user presses the download button, which shows size, license and source.
It is stored after its SHA-256 matches and can be deleted in the app; the
catalog is `lib/features/vision_demo/vision_models.dart`.

For YOLO, choose a compatible local raw ONNX model (without baked-in NMS); the file is staged
in the app's temporary directory (128 MB limit). The input is resized to 640x640 and detections are drawn as color overlays and returned as RGB888. Operations without a model stay grayscale.
Other shapes, segmentation masks and model-specific preprocessing are not
supported. COCO labels are correct only for COCO-trained models. Verify
licenses for any third-party weights: Ultralytics YOLO models can be subject
to AGPL-3.0 or a commercial Enterprise license.

Web is preview-only: C++ Native Assets are not executed in JavaScript/WASM
builds. Live camera processing is Android-only (see Camera above); video
files, temporal tracking and real calibration are separate future features. Native CI, Dart FFI smoke, real images and a real
ONNX model are required before this proposed suite can be called verified.

## Accelerated inference plan (proposed, not implemented)

Status: proposal, last checked 2026-12-28. Only step 1 (CPU, see
[Model runtimes](#model-runtimes)) is implemented; no accelerator is available in the app yet. Version sequencing stays in
[issue #9](https://github.com/Uwaang/cv-playground/issues/9).

### Runtime

Use **ONNX Runtime (ORT)** as the model runtime everywhere except accelerated
Android, which uses **LiteRT**. Keep OpenCV for classical operations and
pre/post-processing. ORT platforms share one ONNX file and only change the
execution provider (EP); Android needs a converted model, but pre- and
post-processing stay shared. OpenCV DNN stays as the reference backend for YOLO.

| Platform | First accelerator | Fallback | Notes |
| --- | --- | --- | --- |
| Web | `onnxruntime-web`, WebGPU EP | WASM CPU | Separate JavaScript bridge; `dart:ffi` is unavailable |
| Windows, Linux | WebGPU plugin EP (Direct3D 12 / Vulkan) | CPU | Any GPU vendor, no vendor SDK; plugin wheels are about 7-18 MB |
| Windows, Linux with NVIDIA | TensorRT EP, opt-in | CUDA EP, WebGPU, CPU | Needs CUDA and TensorRT installed by the user; not in the default package |
| iOS, macOS | CoreML EP, MLProgram format | CPU | Covers GPU and Neural Engine; compute-unit choice is a hint |
| Android NPU | LiteRT, vendor NPU (Samsung, Qualcomm, MediaTek, Google Tensor) | LiteRT GPU, CPU | `.tflite` models; needs vendor runtime libraries |
| Android GPU | LiteRT GPU | CPU | Prebuilt, no Vulkan build of our own |

- **Android is the exception to "ORT everywhere"** because of the test device.
  Korean retail Galaxy S26 and S26+ are reported to use the Exynos 2600 (the
  Ultra uses Snapdragon). The ORT QNN EP is Qualcomm-only and we found no ORT EP
  for Exynos NPUs, while LiteRT documents Exynos 2500 and 2600 support. The
  LiteRT AAR 2.5.0 is about 8.5 MB; ORT Android 1.32.0 is about 59 MB (all ABIs).
- **Open risk on the S26 GPU**: a LiteRT-LM issue reports GPU initialization
  failing on the Exynos 2600 (Xclipse 960). Test it before relying on it.
- **ORT WebGPU (Vulkan) on Android needs no build of our own**: the official
  Android package that the app already bundles contains the WebGPU and XNNPACK
  EPs. We have not run them. Compare WebGPU with LiteRT GPU in v1.2.0; LiteRT
  remains the first choice because only it documents the Exynos NPU.
- **NNAPI is not used**: deprecated since Android 15.
- **iPhone GPU**: CoreML selects it with `CPUAndGPU`; compare it with
  `CPUAndNeuralEngine` and `ALL` on a device. LiteRT with Metal is the alternative.
- **TensorRT**: use the standard ORT TensorRT EP first. The test PC has a GTX 1660
  (Turing, compute capability 7.5), the oldest generation current TensorRT
  supports. The separate TensorRT RTX EP needs an RTX 30-series or newer GPU, so
  it is a later option. Compare fp16 output with fp32 on this card before using it.
- **DirectML is not used**: it is in sustained engineering, and WebGPU covers
  the same GPU vendors on Windows and Linux.
- **Android fallbacks** if LiteRT fails on the test device: ncnn (prebuilt
  Vulkan) for GPU, ExecuTorch for the Exynos NPU.
- **Triton Inference Server is not a local accelerator.** It is a server that
  clients call over HTTP/gRPC. Treat it as a possible later "remote inference"
  option: it needs a hosted GPU, authentication, and sending images off device.
- **Windows ML** is a later option for Windows NPUs; its hardware EPs need
  Windows 11 24H2 or newer.

### Models

| Task | First candidate | License (upstream card) | Size |
| --- | --- | --- | --- |
| Depth | Depth Anything V2 Small | Apache-2.0 (Small only) | 99 MB fp32, 50 MB fp16, 27 MB int8 |
| Instance segmentation | RF-DETR Seg Nano | Apache-2.0 | 134 MB safetensors; ONNX export to verify |
| Tap to segment | MobileSAM | Apache-2.0 (to verify upstream) | about 44 MB encoder + decoder |
| Super resolution | Real-ESRGAN General x4v3 | BSD-3-Clause | about 5 MB |
| Object removal | LaMa | Apache-2.0 code; weights to verify | 208 MB fp32 |

Full text-to-image is out of scope for now: SD-Turbo's fp16 weights are about
2.6 GB in total and FLUX.2 klein 4B is about 16 GB. Super resolution and
object removal are the first generative-style features instead.

Weights stay out of the repository and the APK. The present 128 MB model limit
has to be reviewed before larger models are supported.

### Steps

1. **v1.1.0** (implemented, not yet verified on a phone): ORT CPU backend next
   to OpenCV DNN, Depth Anything V2 Small as the first non-YOLO model, and a
   same-model latency and output comparison.
2. **v1.2.0**: first accelerator on each of Web, desktop and Android. Always
   show the EP that is really active and fall back to CPU on failure.
3. **v1.3.0**: segmentation and tap to segment; CoreML once an Apple device is
   available for testing.
4. **v1.4.0**: super resolution and object removal.

CI only proves that these backends compile: hosted runners have no phone NPU
and normally no usable GPU. Each accelerator needs a recorded run on a real
device before the documentation calls it supported.
