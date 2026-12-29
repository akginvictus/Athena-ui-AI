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
cp "$SRC/test/"*.dart "$SRC/test/context_dna_cases.json" "$OUT/test/"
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
p=Path(sys.argv[1]);s=p.read_text();p.write_text(s.replace("minSdk = flutter.minSdkVersion", "minSdk = 26") + '\ndependencies { implementation("com.google.mlkit:genai-prompt:1.0.0"); implementation("com.google.mlkit:text-recognition:16.0.1"); testImplementation("junit:junit:4.13.2") }\n')
PYBUILD
cd "$OUT"
flutter pub get
dart format lib test
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test --concurrency=1
flutter build apk --debug
(cd android && ./gradlew :app:testDebugUnitTest --no-daemon)
echo "APK: $OUT/build/app/outputs/flutter-apk/app-debug.apk"

