# CV Playground

CV experimentation application bootstrapped from [Uwaang/flutter-template](https://github.com/Uwaang/flutter-template) (originally adapted from STRV). The Flutter demo screens and Supabase Auth scaffolding remain for now; this is not yet a finished camera or OpenCV app.

## Native OpenCV bootstrap

- **Source:** Official OpenCV Git Submodule at `third_party/opencv`, pinned to **4.14.0**.
- **Engine:** Local C++ package under `packages/vision_engine`, built with CMake; OpenCV is linked statically into the FFI shared engine.
- **Native ABI:** C-compatible Canny grayscale smoke test and version query. Flutter image and Android live-camera screens call the native C++ OpenCV engine through Dart FFI (camera performance needs real-device validation).
- **Actions:** Inherited seven-target Flutter matrix plus the new native C++ engine build matrix; native runtime and Web OpenCV/WASM remain unverified.

```sh
git submodule update --init --recursive
cmake -S packages/vision_engine/native -B build/vision-native
cmake --build build/vision-native --config Release
```

See [Vision Engine](docs/VISION_ENGINE.md) for the native build, CI boundaries, and planned integration.

## Current capabilities

- **Platforms:** Android, iOS, Web (JavaScript and WebAssembly), Windows, Linux and macOS. Hosted CI checks compilation across these platforms, **not** production distribution or interactive GUI readiness.
- **Architecture:** Flutter, Riverpod, AutoRoute, Freezed/code generation, Material 3, theme/localization, shared UI components and example routes.
- **Authentication:** Supabase anonymous Auth and session handling when a URL and publishable key are configured. Without both, the first-screen **Mock Sign In** is a UI-only demo.
- **Not included:** application database schema, migrations or CRUD; Firebase Auth/Messaging/Crashlytics/Analytics/Remote Config as active SDKs; production signing; store deployment; verified Google/Apple OAuth on physical devices.
- **Examples:** Home, Events, Profile, Debug Tools and authentication screens. No preconfigured notification, analytics, mobile threat-detection or proprietary REST API service.

## Quick start

Use the Flutter SDK pinned in `.fvmrc` (FVM recommended):

```sh
fvm flutter pub get
make gen
fvm flutter run -t lib/main_develop.dart
```

Flutter tooling requires local ignored `.env` and flavor-specific `.env-*` assets. Configure your own environment according to [Supabase Auth setup](docs/SUPABASE_FIRST.md); never commit secrets or personal project credentials. The CI-only `tool/create_ci_env.dart` generates non-secret placeholders for isolated compile checks, **not** production settings.

Useful commands:

```sh
make gen
fvm flutter analyze
fvm flutter test
```

For icons, splash screens and application renaming, use [Project setup](docs/PROJECT_SETUP.md). `make install` now only installs the pinned SDK and resolves dependencies.

The app exposes example Home, Events, Profile and Debug Tools screens. Android's opt-in GitHub Releases signing workflow requires private secrets; store distribution, analytics, notifications and custom REST APIs are **not bundled**.

## Android updates without the Play Store

Android's private-signed release workflow will publish a single GitHub Release
APK per `vMAJOR.MINOR.PATCH` tag for Obtainium. Signing and the first Android GitHub Releases channel have been configured; PR build artifacts remain compile-only.
See [Android Obtainium setup](docs/PROJECT_SETUP.md#obtainium-android-release-setup-one-time)
for key backup, GitHub Actions secrets, tags and the one-time migration from the
old test APK. Other platform release channels can be added later.

## Documentation

| Guide | Purpose |
| --- | --- |
| [AGENTS.md](AGENTS.md) | AI agent working rules and documentation ownership |
| [Project overview](docs/PROJECT_OVERVIEW.md) | Repository map, startup and feature inventory |
| [Project guidelines](docs/PROJECT_GUIDELINES.md) | Implementation conventions and test practices |
| [Project setup](docs/PROJECT_SETUP.md) | App icons, splash, rebranding and signing setup |
| [CI and publication](docs/CI.md) | GitHub-hosted builds, conditional runtime QA and public/private boundaries |
| [Runtime QA](docs/QA.md) | Web and Android optional smoke checks, live-test boundaries |
| [Vision engine](docs/VISION_ENGINE.md) | OpenCV Submodule, C++ CMake, FFI ABI, future integration |
| [Supabase-first setup](docs/SUPABASE_FIRST.md) | Public configuration, Auth sessions, OAuth boundaries and one-time evidence |

Documentation belongs under `docs/` except these two root entrypoints (`README.md` and `AGENTS.md`). Tool-required files such as `.agents/skills/**/SKILL.md` are exceptions. Prefer revising the existing canonical guide over adding a separate README near a feature.

## Release and security boundaries

- **GitHub `main` is canonical.** Submit changes through GitHub branches and pull requests. Never copy personal NAS, workstation or private CI details into the public repository.
- Public CI is secret-free. Hosted Android AAB/iOS compilation artifacts are **not** signed store releases. See [CI](docs/CI.md).
- Inherited Firebase-era app distribution and Play Store pipelines are **not shipped** in the active public CI. Do not re-enable these SDKs or release jobs without a separate decision. See [Supabase-first setup](docs/SUPABASE_FIRST.md).
- Real anonymous Auth smoke tests may create users; they require explicit opt-in and a disposable test project. See [QA](docs/QA.md).

## Origins

This project derives from [STRV Flutter Template](https://github.com/strvcom/flutter-template). Preserve the original license and contributor attribution in [LICENSE](LICENSE). Unused STRV runtime and distribution scaffolding has been removed; this attribution and the existing LICENSE remain.

## Downloadable CI builds

The [Platform Builds Actions workflow](https://github.com/Uwaang/flutter-template/actions/workflows/platform-builds.yml) uploads build results after quality checks. Each run includes an **Artifact download guide** summary. For manual checks, use `compile-only-android` (profile APK plus AAB), `compile-only-windows` (extract the full ZIP, including the runtime files) or the appropriate Linux/Web/macOS/iOS bundle. Artifacts expire after **7 days** and are built with non-secret placeholder configuration: they are **not** production-signed, installer packages, full runtime QA, or Google/Apple OAuth builds. The macOS and iOS bundles are unsigned. See [CI](docs/CI.md).

## CV experiments

The **OpenCV Playground** image screen offers filters, features and matching,
QR/ArUco, frame-pair optical flow and stereo disparity, photography demos,
locally selected YOLO ONNX detection and Depth Anything V2 depth estimation
(native CPU). See
[Vision engine](docs/VISION_ENGINE.md) for input expectations, platform limits,
model licensing and testing requirements. No model weights are included; the depth model is downloaded on request. The Android live camera runs six lightweight operations, YOLO and depth on sampled frames; see [v1.1.0 scope](docs/RELEASE_1_1_0.md) and [roadmap](https://github.com/Uwaang/cv-playground/issues/9).
