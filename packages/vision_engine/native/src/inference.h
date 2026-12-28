#ifndef VISION_ENGINE_INFERENCE_H_
#define VISION_ENGINE_INFERENCE_H_

#include <cstdint>
#include <string>
#include <vector>

#include <opencv2/core.hpp>

namespace vision {

// Values are part of the C ABI (vision_engine_infer_rgb).
enum class Backend { kOpenCv = 0, kOnnxRuntime = 1 };

struct Tensor {
  std::vector<int> shape;
  std::vector<float> data;
  double milliseconds = 0;  // Inference only, without pre/post-processing.
};

// Registers the OrtApiBase of a separately loaded ONNX Runtime library.
bool setOrtApi(const void* api_base);
std::string ortVersion();  // Empty until setOrtApi succeeded.

// Runs a single-input model and returns its first output. The last model of
// each backend stays loaded. Calls are serialized; throws on failure.
Tensor infer(Backend backend, const char* path, const cv::Mat& nchw);

}  // namespace vision

#endif  // VISION_ENGINE_INFERENCE_H_
