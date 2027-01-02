# Third-party licensing

Athena's own source code is Apache-2.0. This does not relicense upstream code, SDKs, models, media, trademarks or user data. Preserve their original copyright and license notices. No user-selected LLM, speech or image-generation checkpoint is bundled by the current v13 Android build. The inspected APK does include Google ML Kit OCR/barcode model assets subject to separate SDK terms.

## Direct dependency screening

| Component | Upstream license / terms | Distribution |
| --- | --- | --- |
| [llama.cpp](https://github.com/ggml-org/llama.cpp/blob/d979f2b176217a062c57c24355db8c1dc3dfc7d5/LICENSE) | MIT | Pinned, compiled native Android runtime; retain LICENSE and upstream licenses/ |
| [TinyASR](https://github.com/dkaraush/tinyasr/blob/82df8aaa266baacd80f54f80459028dd24e55b31/LICENSE) | Apache-2.0 | Optional pinned native library on Android/Mac; preserve source license; language packs separately licensed |
| [Flutter](https://github.com/flutter/flutter/blob/master/LICENSE) / Dart | BSD-style | Flutter runtime and packages retain their own licenses |
| [html](https://pub.dev/packages/html/license), [flutter_svg](https://pub.dev/packages/flutter_svg/license), [file_picker](https://pub.dev/packages/file_picker/license) | MIT | Dart dependencies |
| [crypto](https://pub.dev/packages/crypto/license), [flutter_markdown](https://pub.dev/packages/flutter_markdown/license), [mobile_scanner](https://pub.dev/packages/mobile_scanner/license), [video_player](https://pub.dev/packages/video_player/license), [path_provider](https://pub.dev/packages/path_provider/license), [image_picker](https://pub.dev/packages/image_picker/license), [flutter_lints](https://pub.dev/packages/flutter_lints/license) | BSD-style | Dart dependencies; flutter_lints development only |
| [pypdf](https://pypi.org/project/pypdf/), [ReportLab](https://pypi.org/project/reportlab/) | BSD-style | Optional Python document dependencies |
| [Pillow](https://pillow.readthedocs.io/en/stable/about.html#license) | HPND-style | Optional Python document/image dependency |
| [Google ML Kit](https://developers.google.com/ml-kit/terms) (GenAI Prompt 1.0.0, text-recognition 16.0.1) / Gemini Nano / AICore | Google SDK and service terms | Separate conditions; not relicensed as Apache-2.0; APK is not necessarily wholly open source |
| [JUnit 4](https://github.com/junit-team/junit4/blob/main/LICENSE-junit.txt) | EPL-1.0 | Test-only; not application runtime |

MIT, BSD-style, HPND-style and Apache-2.0 components can generally coexist with Apache-2.0 project code if all applicable upstream conditions are satisfied. This is a direct-dependency screening, not a legal certification. Exact pinned native license texts were inspected; package license pages describe upstream projects, not an exhaustive audit of every resolved version or binary.

## External runtimes, models and assets

Ollama, ComfyUI, operating-system frameworks, speech voices, Tailscale, FFmpeg and other independently installed tools retain their own terms. ComfyUI is not incorporated into Athena's Apache-licensed source merely by calling its local API. Model weights (including GGUF imports, Gemini Nano, TinyASR packs and image/video checkpoints) must be checked at the exact model/version and source before downloading or redistribution. Do not assume a model's code license applies to its weights. Do not redistribute restricted weights, credentials, personal data or third-party assets without permission. Athena branding is not a trademark license.

## Release requirements

- Keep this file, the project LICENSE and NOTICE, and all applicable upstream license texts with redistributions. Keep Flutter-generated license notices and native dependency notices in the APK; include project and relevant third-party notices in future Mac packages. Preserve upstream NOTICE text where required.
- Before a new public binary release, resolve the exact dependency graph (Flutter, Gradle, native and Python), record versions and an SBOM, audit transitive and bundled native dependencies and SDK/asset/model redistribution rights, and verify notices inside the actual archive. Review any unknown or incompatible license before publishing.
- Legacy APKs and Mac archives predate these repository notices; they are not retroactively repackaged. Source licensing does not certify their contents.
- Check every dependency change; do not overwrite or remove copyright notices. Contributions must be authorized for Apache-2.0 distribution.

Review scope: 2027-01-02; v13.4 direct manifests and pinned native sources. Full resolved-artifact audit remains open.

## Binary-specific audit (2027-01-02)

See [verified APK inventory](docs/athena-apk-audit-2027-01-02.json) and [audit findings](docs/athena-apk-audit-2027-01-02.md).
Flutter's generated notice bundle includes MPL-2.0 notices for dbus and fallback_root_certificates. MPL-covered source, when distributed in executable form, must remain available under MPL terms; this does not relicense Athena. See [dbus 0.7.15 license/source](https://pub.dev/packages/dbus/versions/0.7.15/license), [Dart 3.8.1 fallback certificate source](https://github.com/dart-lang/sdk/tree/3.8.1/third_party/fallback_root_certificates), and [MPL 2.0](https://www.mozilla.org/en-US/MPL/2.0/). Verify the exact Flutter/Dart engine source and coverage before release.

## Mac archive and supplemental dependency review

See the [Mac archive audit](docs/athena-mac-licence-audit-2027-01-02.md). Published historical ZIPs contain source only, not a prebuilt Mac binary. For redistribution, keep project licensing files with them. The current Mac updater relies on an existing installation; its installed native components are not part of this archive audit.

Separately installed optional components screened: [NumPy](https://github.com/numpy/numpy/blob/main/LICENSE.txt) (BSD-3-Clause), [hnswlib](https://github.com/nmslib/hnswlib) (Apache-2.0), [sentence-transformers](https://github.com/huggingface/sentence-transformers/blob/main/LICENSE) (Apache-2.0), [watchdog](https://github.com/gorakhargosh/watchdog/blob/master/COPYING) (Apache-2.0) and [qrcode](https://github.com/lincolnloop/python-qrcode) (BSD-3-Clause). Exact installed binary distributions and dependencies remain separately licensed.

Flutter engine notice obligations include attribution to the FreeType Project. The Material Icons font uses Apache-2.0. Preserve the full Flutter notice bundle. The Google GenAI SDK is subject to [additional terms](https://developers.google.com/ml-kit/genai-terms); Google says input/output processing is on-device, but SDK performance/use metrics may be transmitted to Google. Inform users and do not claim zero SDK network activity.

## Resolved Android licence evidence

The tested v13.4 APK now has a [resolved dependency review](docs/legal/athena-v13.4-binary-licence-review.md), [per-component licence evidence](docs/legal/athena-v13.4-dependency-licences.json) and [exact Maven notice companion](docs/legal/athena-v13.4-maven-notices.zip). Distribute the companion alongside the identified debug APK; retain the embedded Flutter/native notices. Google SDK conditions and the actual installed Mac environment require separate maintainer review. No legal certification is claimed.
