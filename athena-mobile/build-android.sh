#!/usr/bin/env bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$SRC/build-workspace}"
flutter create --platforms android --org com.akgadvisory --project-name athena_mobile --no-pub "$OUT"
cp "$SRC/pubspec.yaml" "$OUT/pubspec.yaml"
cp "$SRC/lib/"*.dart "$OUT/lib/"
mkdir -p "$OUT/assets" "$OUT/test"
cp "$SRC/assets/"* "$OUT/assets/"
cp "$SRC/../docs/athena.svg" "$OUT/assets/ouroboros.svg"
cp "$SRC/test/"*.dart "$SRC/test/"*.json "$OUT/test/"
KOTLIN="$OUT/android/app/src/main/kotlin/com/akgadvisory/athena_mobile"
mkdir -p "$KOTLIN" "$OUT/android/app/src/main/res/drawable"
cp "$SRC/native/"*.kt "$KOTLIN/"
TEST_KOTLIN="$OUT/android/app/src/test/kotlin/com/akgadvisory/athena_mobile"
mkdir -p "$TEST_KOTLIN"
cp "$SRC/native-tests/"*.kt "$TEST_KOTLIN/"
cp "$SRC/native/AndroidManifest.xml" "$OUT/android/app/src/main/"
mkdir -p "$OUT/android/app/src/main/res/drawable-nodpi" "$OUT/android/app/src/main/res/drawable-v21"
cp "$SRC/native/athena_icon.png" "$OUT/android/app/src/main/res/drawable-nodpi/"
for D in drawable drawable-v21; do cp "$SRC/native/launch_background.xml" "$OUT/android/app/src/main/res/$D/launch_background.xml"; done
mkdir -p "$OUT/android/app/src/main/res/xml"
cp "$SRC/native/network_security_config.xml" "$OUT/android/app/src/main/res/xml/"
python3 - "$OUT/android/app/build.gradle.kts" <<'PYBUILD'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text();p.write_text(s.replace("minSdk = flutter.minSdkVersion", "minSdk = 26").replace("android {", "android {\n    externalNativeBuild { cmake { path = file(\"src/main/cpp/CMakeLists.txt\"); version = \"3.22.1\" } }",1) + '\ndependencies { implementation("com.google.mlkit:genai-prompt:1.0.0"); implementation("com.google.mlkit:text-recognition:16.0.1"); testImplementation("junit:junit:4.13.2") }\n')
PYBUILD
# Pinned upstream llama.cpp, compiled into the application; no runtime downloads.
CPP="$OUT/android/app/src/main/cpp"
mkdir -p "$CPP"
cp "$SRC/native/cpp/"* "$CPP/"
git init -q "$CPP/llama.cpp"
git -C "$CPP/llama.cpp" remote add origin https://github.com/ggml-org/llama.cpp.git
git -C "$CPP/llama.cpp" fetch --depth 1 origin d979f2b176217a062c57c24355db8c1dc3dfc7d5
git -C "$CPP/llama.cpp" checkout --detach FETCH_HEAD
test "$(git -C "$CPP/llama.cpp" rev-parse HEAD)" = d979f2b176217a062c57c24355db8c1dc3dfc7d5
mkdir -p "$OUT/android/app/src/main/assets"
cp "$CPP/llama.cpp/LICENSE" "$OUT/android/app/src/main/assets/llama-cpp-LICENSE"
cp -R "$CPP/llama.cpp/licenses" "$OUT/android/app/src/main/assets/llama-cpp-licenses"
for F in LICENSE NOTICE THIRD_PARTY_NOTICES.md; do
  cp "$SRC/../$F" "$OUT/android/app/src/main/assets/athena-$F"
done
# Optional engine; model weights are imported by the user, never bundled.
if [[ "${ATHENA_TINYASR:-0}" == 1 ]]; then
  PIN=82df8aaa266baacd80f54f80459028dd24e55b31
  TINY="$OUT/tinyasr-source"
  git init -q "$TINY"
  git -C "$TINY" remote add origin https://github.com/dkaraush/tinyasr.git
  git -C "$TINY" fetch --depth 1 origin "$PIN"
  git -C "$TINY" checkout --detach FETCH_HEAD
  test "$(git -C "$TINY" rev-parse HEAD)" = "$PIN"
  SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?Android SDK missing}}"
  NDK="${ANDROID_NDK_HOME:-$(find "$SDK/ndk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)}"
  HOST="$(find "$NDK/toolchains/llvm/prebuilt" -mindepth 1 -maxdepth 1 -type d | head -1)/bin"
  test -x "$HOST/aarch64-linux-android26-clang"
  rustup target add aarch64-linux-android x86_64-linux-android
  mkdir -p "$CPP/tinyasr/include" "$CPP/tinyasr/arm64-v8a" "$CPP/tinyasr/x86_64"
  cp "$TINY/include/tinyasr.h" "$CPP/tinyasr/include/"
  (cd "$TINY" && CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$HOST/aarch64-linux-android26-clang" cargo build --release --features c-api --target aarch64-linux-android)
  (cd "$TINY" && CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$HOST/x86_64-linux-android26-clang" cargo build --release --features c-api --target x86_64-linux-android)
  cp "$TINY/target/aarch64-linux-android/release/libtinyasr.a" "$CPP/tinyasr/arm64-v8a/"
  cp "$TINY/target/x86_64-linux-android/release/libtinyasr.a" "$CPP/tinyasr/x86_64/"
  cp "$TINY/LICENSE" "$OUT/android/app/src/main/assets/tinyasr-LICENSE"
fi
# Explicit experimental Vulkan build. Default remains validated CPU.
if [[ "${ATHENA_VULKAN:-0}" == 1 ]]; then
  python3 - "$OUT/android/app/build.gradle.kts" <<'PYGPU'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
anchor='android {'
p.write_text(s.replace(anchor,anchor+'\n    defaultConfig { externalNativeBuild { cmake { arguments += listOf("-DGGML_VULKAN=ON") } } }',1))
PYGPU
fi
cd "$OUT"
flutter pub get
dart format lib test
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test --concurrency=1
flutter build apk --debug --target-platform android-arm64,android-x64
(cd android && ./gradlew :app:testDebugUnitTest --no-daemon)
python3 - <<'PYAPK'
import os, zipfile
with zipfile.ZipFile("build/app/outputs/flutter-apk/app-debug.apk") as apk:
    assert "lib/arm64-v8a/libathena_native.so" in apk.namelist(), "Native ARM64 runtime missing"
    assert "assets/llama-cpp-LICENSE" in apk.namelist(), "Native dependency license missing"
    assert "assets/llama-cpp-licenses/LICENSE-jsonhpp" in apk.namelist(), "Upstream license missing"
    for name in ("LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md"):
        assert apk.read("assets/athena-" + name), "Project notice missing: " + name
    if os.environ.get("ATHENA_TINYASR")=="1":
        assert "assets/tinyasr-LICENSE" in apk.namelist(), "TinyASR licence missing"
PYAPK
echo "APK: $OUT/build/app/outputs/flutter-apk/app-debug.apk"

