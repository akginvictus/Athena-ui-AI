# Mac archive and dependency licence audit — 2027-01-02

## Verified published artifacts

Both GitHub repository ZIP blobs were retrieved, decoded, verified against Git object IDs, and fully CRC-checked. In each, the embedded Python SHA-256 also matches the included Start Here guide. Neither ZIP contains a compiled executable, .app bundle, shared library, Python wheel, model checkpoint, or separate third-party asset file.

| Archive | SHA-256 | Contents |
| --- | --- | --- |
| [Athena-1.0-Mac.zip](../releases/Athena-1.0-Mac.zip) | `da29f37e61e7161556cd0fb73f216ad1dcb51525c997a0f14d86ef914096ef90` | Python v8.1 source, shell launcher, guide |
| [Athena-1.0.1-Mac.zip](../releases/Athena-1.0.1-Mac.zip) | `9835cee4a634d05a4bcf688e9867b07d2e05dbf3549f1fb0441e1c980b5be1b0` | Python v8.2 source, shell launcher, guide |

The Python import scan found standard-library imports only in these two historical archives; they call separately installed Python, Ollama, browsers and optional tools. These ZIPs predate Apache-2.0 adoption and do not contain the new LICENSE or NOTICE. Keep the original artifacts intact and distribute the companion [LICENSE](../LICENSE), [NOTICE](../NOTICE) and [third-party notices](../THIRD_PARTY_NOTICES.md) alongside them.

## Current v13.4 Mac source and installation boundary

The updater downloads versioned Python and gateway source; it patches and re-signs an existing user-local AppKit launcher. It does not publish a complete v13.4 .app binary. Its installed environment (including any bundled native launcher/runtime/frameworks and third-party Python packages) is not present in the audit workspace. The optional TinyASR installer compiles the pinned upstream code and copies its Apache-2.0 LICENSE on the user's machine. The current installer does not copy the repository's project notices into the existing .app; include them in future redistributed Mac packages.

Static imports add optional dependencies including NumPy (BSD-3-Clause), hnswlib (Apache-2.0), sentence-transformers (Apache-2.0), watchdog (Apache-2.0), qrcode (BSD-3-Clause), plus the existing document packages. They are separately installed, not present in the two published archives; exact local wheels may contain additional licensed components. Optional embedding models and local model weights keep their own terms.

**Unverified:** actual installed v13.4 `Athena.app`, its native executable/linked libraries, and the precise local environment. A physical-device audit may inspect the app alone using this read-only Terminal command:

```sh
APP="$HOME/Desktop/Athena.app"
codesign --verify --deep --strict "$APP" &&
find "$APP/Contents" -type f -print0 | xargs -0 file
find "$APP/Contents" -type f -exec shasum -a 256 {} +
```

These commands do not access Athena's chat history, RAG library, model directory or other personal files. Review output locally before sharing it. For each native Mach-O file, use `otool -L` to enumerate linked libraries. Local model and Python environment licensing must be reviewed separately if redistributed.

## Android licence follow-up

- Flutter build pin 3.32.8 resolves to engine [ef0cd000916d64fa0c5d09cc809fa7ad244a5767](https://github.com/flutter/flutter/blob/3.32.8/bin/internal/engine.version); the corresponding Dart SDK is 3.8.1. Exact-source links: [Dart fallback certificates at 3.8.1](https://github.com/dart-lang/sdk/tree/3.8.1/third_party/fallback_root_certificates), [dbus 0.7.15](https://pub.dev/packages/dbus/versions/0.7.15). Preserve MPL-2.0 rights and source access where covered material is shipped. The APK notice text names both packages; this is not proof every notice-labelled dependency is linked.
- Flutter's notice bundle includes FreeType, ICU/Unicode, SQLite, zlib, MIT/BSD/Apache notices, among others. Retain the complete generated bundle; acknowledge use of the FreeType Project in redistributed binaries as required by its license. Material Icons are [Apache-2.0](https://github.com/google/material-design-icons/blob/master/LICENSE).
- The Google GenAI Prompt API 1.0.0 is [generally available](https://developers.google.com/ml-kit/release-notes). It is subject to [ML Kit terms](https://developers.google.com/ml-kit/terms), [GenAI additional terms](https://developers.google.com/ml-kit/genai-terms) and the Google APIs terms, not Athena's Apache license. Applicable terms include adult-use restrictions, restrictions on competing model/product development using the service, and prohibitions on bypassing safeguards or extracting models. ML Kit processes inputs and outputs on-device according to Google, but it may contact Google servers and transmit performance/utilisation metrics; user disclosure is required where applicable. Do not promise zero network activity.
- Android licence clearance remains pending the newly instrumented build's resolved Gradle graph, exact binary notices, third-party SDK/asset distribution conditions and review of any unresolved dependencies. An archive inventory cannot certify legal compliance.

No application/runtime changes were made for this review. No new production release has been certified.
