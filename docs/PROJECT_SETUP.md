# Project Setup

Use `project_setup/` to customize a new application from this starter. This project is Supabase-first, not the original STRV Firebase distribution template.

## Identity, icons and splash
1. Update `project_setup/lib/configuration.dart` with the desired app name, package ID and visual settings. The starter's generic `com.example.fluttertemplate` is a placeholder, not a deployable production identity.
2. Save a transparent 900 × 900 PNG at `project_setup/resources/icon.png` to generate icons. The current icon is drawn from `project_setup/resources/icon.svg`.
3. Save a transparent 768 × 768 PNG at `project_setup/resources/splash.png` for splash art, with the visible area inside a circle.
4. From the repository root, run `make setup` and choose the relevant option.

The tool owns the generated icon and splash files. After changing native identity or resources, run `make gen`, `make analyze` and the platform builds relevant to your app.

## Private signing and distribution
The default seven-platform GitHub Actions use synthetic, compile-only configuration. A separate Android tag-only release workflow publishes a privately signed APK **only after** one-time signing secrets are configured. No store credentials are included.

For an actual Android release, generate a private keystore using `keytool`, for example:

```sh
keytool -genkeypair -v -keystore release.keystore -keyalg RSA -keysize 2048 -validity 20000 -storetype PKCS12 -alias YOUR_PRIVATE_ALIAS
```

Enter a private password interactively. Never commit keystores, passwords, provisioning profiles, Google OAuth secrets, Apple private keys or any other signing material.

The inherited `extras/secrets` SOPS/age fixtures and Makefile decrypt/deploy commands have been removed. Store project-specific secrets in a separate private system and configure signing independently for each app. Do not treat compile-only AAB or unsigned iOS artifacts as store-ready releases.


## Obtainium Android release setup (one time)

1. **Back up a private release key** outside the public repository. In a
   secure local folder run:
   `keytool -genkeypair -v -keystore cv-playground-release.jks -alias cv-playground -keyalg RSA -keysize 3072 -validity 10000 -storetype PKCS12`.
   Enter and retain the store/key passwords. Never add this `.jks` file or
   passwords to source control, attachments, public issue comments or logs.
   Losing the key prevents seamless updates signed by it.
2. Encode the keystore on your own device: in PowerShell,
   `[Convert]::ToBase64String([IO.File]::ReadAllBytes("cv-playground-release.jks"))`
   (or on Linux, `base64 -w0 cv-playground-release.jks`). Do **not** post this
   base64 value publicly: it contains the private keystore.
3. In the repository **Settings → Secrets and variables → Actions**, add
   four repository secrets:
   - `CV_ANDROID_KEYSTORE_B64`: full base64 keystore
   - `CV_ANDROID_STORE_PASSWORD`: store password
   - `CV_ANDROID_KEY_ALIAS`: alias (`cv-playground` in the example)
   - `CV_ANDROID_KEY_PASSWORD`: private-key password
4. After merging into `main` and waiting for its **Platform Builds** to pass,
   open **Actions → Android Release (GitHub Releases / Obtainium) → Run
   workflow**, keep **Use workflow from: main**, and enter the new version
   (e.g. `1.0.4`). The workflow checks that main CI passed, builds and
   verifies the signed APK, then creates the `v1.0.4` tag and Release.
   Pushing a tag yourself still works:
   `git checkout main && git pull --ff-only && git tag v1.0.4 && git push origin v1.0.4`.
   Increment the version for every release; never reuse a published one.
5. Verify the GitHub Actions release job succeeded, then download the signed
   `.apk` from [GitHub Releases](https://github.com/Uwaang/cv-playground/releases).
   In **Obtainium**, add `https://github.com/Uwaang/cv-playground` as the
   GitHub source and select the APK asset. Future tags trigger update
   notifications and allow installing the next version, usually with Android
   installation confirmation.

**First-install migration:** Earlier `compile-only-android` Profile builds
have a different package ID and are signed by the repository's public
debug key. They are not upgrade-compatible with these Releases. You may
uninstall the old test build after checking the new app; app data is not
automatically migrated. The first privately signed release establishes the
stable signing identity. Do not publish Android packages with the bundled
debug key. A tag on an unmerged PR commit is intentionally rejected.

**Scope:** Android is the only release target now. Windows/Linux/macOS/iOS
remain compile-only. Additional platform installers/update frameworks can be
added as separate release workflows sharing the same GitHub tag.

## Documentation ownership
Keep this guide current when the setup tool or native build identity changes. Update `docs/CI.md` for build/QA gates and `docs/SUPABASE_FIRST.md` for authentication settings; do not reinstate historical Firebase/STRV provisioning by accident.
