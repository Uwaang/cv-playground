cmake_minimum_required(VERSION 3.24)
project(vision_engine LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

option(VISION_ENGINE_BUNDLED_OPENCV "Compile OpenCV from the pinned submodule" ON)

if(VISION_ENGINE_BUNDLED_OPENCV)
  # CMake's iOS cross-compilation setup can leave CMAKE_SYSTEM_PROCESSOR blank.
  # OpenCV then omits its ARM64/NEON kernel objects while DNN still refers
  # to them, causing unresolved opt_NEON::convBlock_* symbols at link time.
  # Only fill in the missing processor for the explicit single-arch target.
  if(CMAKE_SYSTEM_NAME STREQUAL "iOS"
      AND NOT CMAKE_SYSTEM_PROCESSOR
      AND CMAKE_OSX_ARCHITECTURES STREQUAL "arm64")
    set(CMAKE_SYSTEM_PROCESSOR arm64)
    message(STATUS "iOS arm64: supply missing CMAKE_SYSTEM_PROCESSOR to OpenCV")
  endif()
  set(OPENCV_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../../third_party/opencv"
      CACHE PATH "Pinned OpenCV submodule path")
  if(NOT EXISTS "${OPENCV_SOURCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "OpenCV submodule missing. Run: git submodule update --init --recursive")
  endif()

  # OpenCV becomes static code inside our one FFI shared library.
  set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
  # The engine DLL uses MSVC's dynamic CRT (/MD); use the same CRT for
  # static OpenCV libraries to avoid LNK2038 and duplicate CRT symbols.
  set(BUILD_WITH_STATIC_CRT OFF CACHE BOOL "" FORCE)
  set(BUILD_LIST "core,imgproc,flann,features2d,calib3d,objdetect,dnn,video,photo" CACHE STRING "" FORCE)
  set(BUILD_TESTS OFF CACHE BOOL "" FORCE)
  set(BUILD_PERF_TESTS OFF CACHE BOOL "" FORCE)
  set(BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
  # BUILD_EXAMPLES does not control OpenCV's separate Android sample projects.
  set(BUILD_ANDROID_EXAMPLES OFF CACHE BOOL "" FORCE)
  set(INSTALL_ANDROID_EXAMPLES OFF CACHE BOOL "" FORCE)
  set(BUILD_opencv_apps OFF CACHE BOOL "" FORCE)
  set(BUILD_JAVA OFF CACHE BOOL "" FORCE)
  set(BUILD_opencv_python2 OFF CACHE BOOL "" FORCE)
  set(BUILD_opencv_python3 OFF CACHE BOOL "" FORCE)
  set(WITH_FFMPEG OFF CACHE BOOL "" FORCE)
  set(WITH_GSTREAMER OFF CACHE BOOL "" FORCE)
  set(WITH_GTK OFF CACHE BOOL "" FORCE)
  set(WITH_QT OFF CACHE BOOL "" FORCE)
  # Minimal cross-platform first build: avoid optional Intel IPP/IPP HAL
  # libraries (also eliminates the current Linux ipphal header failure).
  set(WITH_IPP OFF CACHE BOOL "" FORCE)
  set(BUILD_IPP_IW OFF CACHE BOOL "" FORCE)

  add_subdirectory("${OPENCV_SOURCE_DIR}"
                   "${CMAKE_CURRENT_BINARY_DIR}/opencv-build"
                   EXCLUDE_FROM_ALL)
  set(VISION_OPENCV_LIBS opencv_core opencv_imgproc opencv_features2d
      opencv_calib3d opencv_objdetect opencv_dnn opencv_video opencv_photo
       opencv_flann)
else()
  find_package(OpenCV REQUIRED COMPONENTS core imgproc flann features2d calib3d objdetect dnn video photo)
  set(VISION_OPENCV_LIBS ${OpenCV_LIBS})
endif()

# ONNX Runtime: official prebuilt CPU libraries, verified by SHA-256. The app
# bundles the library next to vision_engine, which receives its API at runtime.
set(ORT_VERSION 1.32.0)
set(ORT_GITHUB "https://github.com/microsoft/onnxruntime/releases/download/v${ORT_VERSION}")
set(ORT_URL "")
if(ANDROID)
  set(ORT_URL "https://repo1.maven.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/${ORT_VERSION}/onnxruntime-android-${ORT_VERSION}.aar")
  set(ORT_SHA256 8e8dbb412ed4939675a157702f0c1e3621b436a645af7f7244536ac20bfad628)
  set(ORT_INCLUDE headers)
  set(ORT_LIBRARY "jni/${ANDROID_ABI}/libonnxruntime.so")
elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux")
  if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64)$")
    set(ORT_NAME onnxruntime-linux-aarch64-${ORT_VERSION})
    set(ORT_SHA256 81a46251dd90da4122f4b9ceb4433f836fbc79ee1eddffca7c09033af81a1939)
  else()
    set(ORT_NAME onnxruntime-linux-x64-${ORT_VERSION})
    set(ORT_SHA256 bb169b7e374731730d2ae406fb39de7be4b315f413a9132efe896261c31bb503)
  endif()
  set(ORT_URL "${ORT_GITHUB}/${ORT_NAME}.tgz")
  set(ORT_INCLUDE ${ORT_NAME}/include)
  set(ORT_LIBRARY ${ORT_NAME}/lib/libonnxruntime.so.${ORT_VERSION})
elseif(WIN32)
  if("${CMAKE_GENERATOR_PLATFORM}${CMAKE_VS_PLATFORM_NAME}" MATCHES "ARM64")
    set(ORT_NAME onnxruntime-win-arm64-${ORT_VERSION})
    set(ORT_SHA256 5eacf4eb3bee0cc99e280ddef563c90c561de61b1e08809fe648922326e3ce50)
  else()
    set(ORT_NAME onnxruntime-win-x64-${ORT_VERSION})
    set(ORT_SHA256 aaa1d04fcf86bd31e84b90bc0cbde80e632bd0720dcc5d8ba05c4fe45c09d127)
  endif()
  set(ORT_URL "${ORT_GITHUB}/${ORT_NAME}.zip")
  set(ORT_INCLUDE ${ORT_NAME}/include)
  set(ORT_LIBRARY ${ORT_NAME}/lib/onnxruntime.dll)
elseif(CMAKE_SYSTEM_NAME STREQUAL "Darwin")
  # Upstream no longer publishes an Intel macOS build.
  if(CMAKE_OSX_ARCHITECTURES STREQUAL "arm64" OR
     (NOT CMAKE_OSX_ARCHITECTURES AND CMAKE_SYSTEM_PROCESSOR STREQUAL "arm64"))
    set(ORT_NAME onnxruntime-osx-arm64-${ORT_VERSION})
    set(ORT_SHA256 8ddca23f532b9d4fbb279ba9b08dab6c0ac94fdc9aec2eb44a1db7049216c043)
    set(ORT_URL "${ORT_GITHUB}/${ORT_NAME}.tgz")
    set(ORT_INCLUDE ${ORT_NAME}/include)
    set(ORT_LIBRARY ${ORT_NAME}/lib/libonnxruntime.${ORT_VERSION}.dylib)
  endif()
endif()

if(ORT_URL)
  set(ORT_DIR "${CMAKE_CURRENT_BINARY_DIR}/onnxruntime")
  set(ORT_ARCHIVE "${CMAKE_CURRENT_BINARY_DIR}/onnxruntime-${ORT_VERSION}.archive")
  if(NOT EXISTS "${ORT_DIR}/${ORT_LIBRARY}")
    # Hosted CI runners regularly get HTTP 429 from public registries.
    foreach(attempt RANGE 1 4)
      file(DOWNLOAD "${ORT_URL}" "${ORT_ARCHIVE}" STATUS ORT_STATUS)
      set(ORT_ACTUAL "")
      if(EXISTS "${ORT_ARCHIVE}")
        file(SHA256 "${ORT_ARCHIVE}" ORT_ACTUAL)
      endif()
      if(ORT_ACTUAL STREQUAL ORT_SHA256)
        break()
      endif()
      message(STATUS "ONNX Runtime download attempt ${attempt} failed: ${ORT_STATUS}")
      math(EXPR ORT_DELAY "${attempt} * 5")
      execute_process(COMMAND "${CMAKE_COMMAND}" -E sleep ${ORT_DELAY})
    endforeach()
    if(NOT ORT_ACTUAL STREQUAL ORT_SHA256)
      message(FATAL_ERROR "Could not download a verified ONNX Runtime from ${ORT_URL}")
    endif()
    file(ARCHIVE_EXTRACT INPUT "${ORT_ARCHIVE}" DESTINATION "${ORT_DIR}")
    file(REMOVE "${ORT_ARCHIVE}")
  endif()
endif()

add_library(vision_engine SHARED src/vision_engine.cpp src/inference.cpp)
if(ORT_URL)
  target_compile_definitions(vision_engine PRIVATE VISION_ENGINE_HAS_ORT)
  target_include_directories(vision_engine SYSTEM PRIVATE "${ORT_DIR}/${ORT_INCLUDE}")
  if(WIN32)
    set(ORT_INSTALL_NAME onnxruntime.dll)
  elseif(APPLE)
    set(ORT_INSTALL_NAME libonnxruntime.dylib)
  else()
    set(ORT_INSTALL_NAME libonnxruntime.so)
  endif()
  install(FILES "${ORT_DIR}/${ORT_LIBRARY}" DESTINATION lib RENAME ${ORT_INSTALL_NAME})
endif()
target_compile_definitions(vision_engine PRIVATE VISION_ENGINE_BUILD)
target_include_directories(vision_engine PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
if(VISION_ENGINE_BUNDLED_OPENCV)
  # OpenCV's in-tree static targets do not consistently export the public
  # headers to external targets in every platform/SDK configuration.
  target_include_directories(vision_engine PRIVATE
    "${OPENCV_SOURCE_DIR}/modules/core/include"
    "${OPENCV_SOURCE_DIR}/modules/imgproc/include"
    "${OPENCV_SOURCE_DIR}/modules/flann/include"
    "${OPENCV_SOURCE_DIR}/modules/features2d/include"
    "${OPENCV_SOURCE_DIR}/modules/calib3d/include"
    "${OPENCV_SOURCE_DIR}/modules/objdetect/include"
    "${OPENCV_SOURCE_DIR}/modules/dnn/include"
    "${OPENCV_SOURCE_DIR}/modules/video/include"
    "${OPENCV_SOURCE_DIR}/modules/photo/include"
    # OpenCV generates opencv2/opencv_modules.hpp under CMAKE_BINARY_DIR.
    "${CMAKE_CURRENT_BINARY_DIR}"
    "${CMAKE_CURRENT_BINARY_DIR}/opencv-build"
  )
endif()
target_link_libraries(vision_engine PRIVATE ${VISION_OPENCV_LIBS})

set_target_properties(vision_engine PROPERTIES
  CXX_VISIBILITY_PRESET hidden
  VISIBILITY_INLINES_HIDDEN YES
)

install(TARGETS vision_engine
  RUNTIME DESTINATION lib
  LIBRARY DESTINATION lib
  ARCHIVE DESTINATION lib)

# Native host smoke checks. Cross-compiled mobile targets remain compile-only.
include(CTest)
if(BUILD_TESTING AND NOT CMAKE_CROSSCOMPILING)
  add_executable(vision_engine_smoke test/vision_engine_smoke.cpp)
  target_link_libraries(vision_engine_smoke PRIVATE vision_engine)
  if(WIN32)
    # The Windows test executable lives under bin/Release, while our DLL
    # is built under Release. Put the DLL next to the test for CTest.
    add_custom_command(TARGET vision_engine_smoke POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:vision_engine>"
              "$<TARGET_FILE_DIR:vision_engine_smoke>"
      VERBATIM
    )
  endif()
  add_test(NAME vision_engine_smoke COMMAND vision_engine_smoke)
endif()
