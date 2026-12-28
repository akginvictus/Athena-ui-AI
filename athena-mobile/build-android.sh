#!/usr/bin/env bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$SRC/build-workspace}"
flutter create --platforms android --org com.akgadvisory --project-name athena_mobile --no-pub "$OUT"
cp "$SRC/pubspec.yaml" "$OUT/pubspec.yaml"
cp "$SRC/lib/"*.dart "$OUT/lib/"
mkdir -p "$OUT/assets" "$OUT/test"
cp "$SRC/assets/"* "$OUT/assets/"
cp "$SRC/test/"*.dart "$OUT/test/"
KOTLIN="$OUT/android/app/src/main/kotlin/com/akgadvisory/athena_mobile"
mkdir -p "$KOTLIN" "$OUT/android/app/src/main/res/drawable"
cp "$SRC/native/MainActivity.kt" "$KOTLIN/"
cp "$SRC/native/AndroidManifest.xml" "$OUT/android/app/src/main/"
cp "$SRC/native/athena_icon.xml" "$OUT/android/app/src/main/res/drawable/"
mkdir -p "$OUT/android/app/src/main/res/xml"
cp "$SRC/native/network_security_config.xml" "$OUT/android/app/src/main/res/xml/"
python3 - "$OUT/android/app/build.gradle.kts" <<'PYBUILD'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text();p.write_text(s.replace("minSdk = flutter.minSdkVersion", "minSdk = 26"))
PYBUILD
cd "$OUT"
flutter pub get
dart format lib test
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter build apk --debug
echo "APK: $OUT/build/app/outputs/flutter-apk/app-debug.apk"

