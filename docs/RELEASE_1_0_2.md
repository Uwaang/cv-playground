# v1.0.2 — Android live camera MVP

## Scope

- Android-only camera preview and image stream using the Flutter `camera` plugin.
- Front/back camera switching, pause/resume, error/retry, processed FPS.
- Sampled luminance (Y) frames processed by the **existing OpenCV C++ FFI** through a worker isolate; PNG result shown below native camera preview.
- Six single-frame operations (Canny, grayscale, Gaussian blur, Sobel, Laplacian, contours).
- Camera acquisition starts only after opening the live camera screen. No upload, storage, background capture, or new backend.
- Non-Android targets show an unsupported-platform message.

## Constraints / validation

- Uses `ResolutionPreset.low` and skips frames when busy; frame sampling capped at about 8 requests/s.
- Processing FPS is **completed** output frames/s, not sensor preview FPS.
- The initial pipeline creates PNG output per sampled frame. Color data, 30 FPS, image-space rotation/mirror parity, and GPU rendering are *not* promised.
- Camera plugin reports permission errors; users can retry after granting camera permission.
- CI includes Flutter format, analyze, tests, and Android compile, but actual camera hardware and lens orientation must be verified on a device before tagging v1.0.2.
- No automatic release until CI passes and device smoke test is considered.
