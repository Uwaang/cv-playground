#include "inference.h"

#include <chrono>
#include <filesystem>
#include <fstream>
#include <memory>
#include <mutex>
#include <stdexcept>

#include <opencv2/dnn.hpp>

#if defined(VISION_ENGINE_HAS_ORT)
// The library is not linked: Dart loads it and passes OrtGetApiBase().
#define ORT_API_MANUAL_INIT
#include <onnxruntime_cxx_api.h>
#endif

namespace vision {
namespace {

namespace fs = std::filesystem;

std::mutex g_mutex;

// Identifies a model file, which may be rewritten in place by the app.
struct ModelKey {
  std::string path;
  fs::file_time_type modified{};
  uintmax_t size = 0;

  bool operator==(const ModelKey& other) const {
    return path == other.path && modified == other.modified && size == other.size;
  }
};

// Dart passes UTF-8, which differs from the narrow encoding on Windows.
fs::path modelPath(const char* path) { return fs::u8path(path); }

ModelKey keyOf(const char* path) {
  const auto file = modelPath(path);
  return {path, fs::last_write_time(file), fs::file_size(file)};
}

template <typename Run>
double timed(Run run) {
  const auto start = std::chrono::steady_clock::now();
  run();
  return std::chrono::duration<double, std::milli>(
             std::chrono::steady_clock::now() - start).count();
}

cv::dnn::Net loadOpenCv(const char* path) {
#if defined(_WIN32)
  std::ifstream file(modelPath(path), std::ios::binary);
  const std::vector<uchar> bytes((std::istreambuf_iterator<char>(file)),
                                 std::istreambuf_iterator<char>());
  auto net = cv::dnn::readNetFromONNX(bytes);
#else
  auto net = cv::dnn::readNetFromONNX(path);
#endif
  net.setPreferableBackend(cv::dnn::DNN_BACKEND_OPENCV);
  net.setPreferableTarget(cv::dnn::DNN_TARGET_CPU);
  return net;
}

Tensor inferOpenCv(const char* path, const cv::Mat& nchw) {
  static cv::dnn::Net net;
  static ModelKey loaded;
  const auto key = keyOf(path);
  if (net.empty() || !(loaded == key)) {
    net = cv::dnn::Net();
    net = loadOpenCv(path);
    loaded = key;
  }
  cv::Mat output;
  Tensor result;
  result.milliseconds = timed([&] {
    net.setInput(nchw);
    output = net.forward();
  });
  if (output.type() != CV_32F) throw std::runtime_error("Model output is not float32");
  if (!output.isContinuous()) output = output.clone();
  result.shape.assign(output.size.p, output.size.p + output.dims);
  result.data.assign(output.ptr<float>(), output.ptr<float>() + output.total());
  return result;
}

#if defined(VISION_ENGINE_HAS_ORT)
std::string g_ort_version;

Tensor inferOrt(const char* path, const cv::Mat& nchw) {
  if (g_ort_version.empty()) throw std::runtime_error("ONNX Runtime is not loaded");
  // Never destroyed: ONNX Runtime may already be unloaded at process exit.
  static auto* env = new Ort::Env(ORT_LOGGING_LEVEL_ERROR, "vision_engine");
  static auto* session = new std::unique_ptr<Ort::Session>();
  static ModelKey loaded;
  const auto key = keyOf(path);
  if (!*session || !(loaded == key)) {
    session->reset();
    Ort::SessionOptions options;
    // Same thread count as OpenCV, so that both backends are comparable.
    options.SetIntraOpNumThreads(cv::getNumThreads());
    // Idle worker threads would otherwise spin and heat up phones.
    options.AddConfigEntry("session.intra_op.allow_spinning", "0");
    *session = std::make_unique<Ort::Session>(*env, modelPath(path).c_str(), options);
    loaded = key;
  }
  auto& model = **session;
  if (model.GetInputCount() != 1) throw std::runtime_error("Model must have one input");
  Ort::AllocatorWithDefaultOptions allocator;
  const auto input_name = model.GetInputNameAllocated(0, allocator);
  const auto output_name = model.GetOutputNameAllocated(0, allocator);
  const char* inputs[] = {input_name.get()};
  const char* outputs[] = {output_name.get()};
  const std::vector<int64_t> shape(nchw.size.p, nchw.size.p + nchw.dims);
  const auto memory = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
  auto input = Ort::Value::CreateTensor<float>(
      memory, const_cast<float*>(nchw.ptr<float>()), nchw.total(),
      shape.data(), shape.size());
  std::vector<Ort::Value> values;
  Tensor result;
  result.milliseconds = timed([&] {
    values = model.Run(Ort::RunOptions{nullptr}, inputs, &input, 1, outputs, 1);
  });
  const auto info = values.front().GetTensorTypeAndShapeInfo();
  if (info.GetElementType() != ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT)
    throw std::runtime_error("Model output is not float32");
  for (const auto size : info.GetShape()) result.shape.push_back(static_cast<int>(size));
  const float* data = values.front().GetTensorData<float>();
  result.data.assign(data, data + info.GetElementCount());
  return result;
}
#endif

}  // namespace

bool setOrtApi(const void* api_base) {
#if defined(VISION_ENGINE_HAS_ORT)
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!g_ort_version.empty()) return true;
  if (!api_base) return false;
  const auto* base = static_cast<const OrtApiBase*>(api_base);
  // Null when the loaded library is older than the headers, for example the
  // onnxruntime.dll that ships with Windows.
  const OrtApi* api = base->GetApi(ORT_API_VERSION);
  if (!api) return false;
  Ort::InitApi(api);
  g_ort_version = base->GetVersionString();
  return true;
#else
  (void)api_base;
  return false;
#endif
}

std::string ortVersion() {
#if defined(VISION_ENGINE_HAS_ORT)
  std::lock_guard<std::mutex> lock(g_mutex);
  return g_ort_version;
#else
  return {};
#endif
}

Tensor infer(Backend backend, const char* path, const cv::Mat& nchw) {
  std::lock_guard<std::mutex> lock(g_mutex);
#if defined(VISION_ENGINE_HAS_ORT)
  if (backend == Backend::kOnnxRuntime) return inferOrt(path, nchw);
#endif
  if (backend != Backend::kOpenCv)
    throw std::runtime_error("ONNX Runtime is not available on this platform");
  return inferOpenCv(path, nchw);
}

}  // namespace vision
