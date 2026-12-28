#ifndef VISION_ENGINE_H_
#define VISION_ENGINE_H_

#include <stdint.h>

#if defined(_WIN32)
  #if defined(VISION_ENGINE_BUILD)
    #define VISION_ENGINE_API __declspec(dllexport)
  #else
    #define VISION_ENGINE_API __declspec(dllimport)
  #endif
#else
  #define VISION_ENGINE_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

// ABI v1. C buffers are caller-owned: OpenCV objects never cross the boundary.
VISION_ENGINE_API int32_t vision_engine_abi_version(void);
VISION_ENGINE_API const char* vision_engine_opencv_version(void);

// Legacy Canny entry point. Strides are bytes; gray is 8-bit single channel.
VISION_ENGINE_API int32_t vision_engine_canny_gray(
    const uint8_t* input, int32_t width, int32_t height, int32_t input_stride,
    uint8_t* output, int32_t output_stride,
    double low_threshold, double high_threshold);

// Apply an operation from lib/features/vision_demo/vision_operations.dart.
// A second, already resized gray frame is required for pair-based operations.
// model_path is only required for operation 31 (YOLO ONNX).
// Input/output are width * height 8-bit grayscale; stride in bytes.
// metadata is a caller-owned NUL-terminated UTF-8 buffer.
// 0 success, -1 invalid arguments, -2 OpenCV error, -3 unexpected error,
// -4 insufficient feature matches or unsupported model output.
VISION_ENGINE_API int32_t vision_engine_process_gray(
    const uint8_t* input, int32_t width, int32_t height, int32_t input_stride,
    const uint8_t* second, int32_t second_stride,
    uint8_t* output, int32_t output_stride,
    int32_t operation, double parameter_a, double parameter_b,
    const char* model_path, char* metadata, int32_t metadata_capacity);

// YOLO-only RGB888 input and output. Strides count bytes (minimum width*3).
// The local ONNX model is supplied by the caller; no weights are bundled.
VISION_ENGINE_API int32_t vision_engine_detect_yolo_rgb(
    const uint8_t* rgb, int32_t width, int32_t height, int32_t rgb_stride,
    uint8_t* output_rgb, int32_t output_stride,
    double confidence_percent, double nms_percent,
    const char* model_path, char* metadata, int32_t metadata_capacity);

// ONNX Runtime is a separate library. Pass the result of its OrtGetApiBase()
// once per process. Returns 0 when usable, -1 when missing or too old.
VISION_ENGINE_API int32_t vision_engine_set_ort_api(const void* ort_api_base);
// Writes the version, or an empty string when ONNX Runtime is not in use.
VISION_ENGINE_API int32_t vision_engine_ort_version(char* version, int32_t capacity);

// Model inference on RGB888 with RGB888 output of the same size.
// task 0: YOLO boxes, parameter_a = confidence %, parameter_b = NMS %.
// task 1: Depth Anything V2, parameter_a = longest model input side (140-518).
// backend 0: OpenCV DNN, 1: ONNX Runtime; both run on the CPU.
// milliseconds receives the inference time without pre/post-processing.
// Status codes as above; for -2 and -3 metadata holds the error message.
VISION_ENGINE_API int32_t vision_engine_infer_rgb(
    const uint8_t* rgb, int32_t width, int32_t height, int32_t rgb_stride,
    uint8_t* output_rgb, int32_t output_stride,
    int32_t task, int32_t backend, double parameter_a, double parameter_b,
    const char* model_path, double* milliseconds,
    char* metadata, int32_t metadata_capacity);

// Times both backends with the same model and input. metadata receives the
// median latencies and the largest difference between the raw outputs.
VISION_ENGINE_API int32_t vision_engine_compare_rgb(
    const uint8_t* rgb, int32_t width, int32_t height, int32_t rgb_stride,
    int32_t task, double parameter_a, int32_t runs, const char* model_path,
    char* metadata, int32_t metadata_capacity);

#ifdef __cplusplus
}
#endif

#endif  // VISION_ENGINE_H_
