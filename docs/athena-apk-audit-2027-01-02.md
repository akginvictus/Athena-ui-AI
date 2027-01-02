# Android binary licensing audit — 2027-01-02

**Status: inventory verified; full licence clearance OPEN.** Scope: actual prior successful debug APK [run 53277123208](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53277123208/artifacts/18457372338), commit `b911b6a21997058c2dd1885c8ea98159a6dbe826`. ZIP digest matches Actions metadata; APK matches shipped SHA256SUMS; ZIP CRC passed. This is not the newer licensing build. No Mac binary was available in this audit.

| Evidence | Finding |
|---|---|
| APK entries | 555, no duplicate paths |
| Native binaries | 23, individually hashed; Athena JNI, Flutter, ML Kit and Vulkan validation layer |
| Flutter notice bundle | 132 component labels, including non-Android/development dependencies; labels are not proof of actual linked code |
| SDK model files | 24 Google OCR/barcode assets; no user-selected GGUF/TinyASR/ONNX/safetensors checkpoints |
| Dependency metadata | 67 embedded version/properties entries; prior CI Dart package versions recorded |
| Native license texts | llama.cpp MIT, TinyASR Apache-2.0 present |
| Project notices | Missing from prior binary; newer packaging build adds them |

## Outstanding obligations

- Google ML Kit / Play services / GenAI SDK binary terms (including the bundled OCR/barcode assets) remain separate. See [ML Kit terms](https://developers.google.com/ml-kit/terms). A mixed proprietary/open-source APK is not wholly Apache-licensed. Do not separately redistribute SDK model assets.
- AndroidX/Kotlin/Vulkan source projects are generally Apache-2.0 or otherwise permissively licensed. Exact resolved Gradle dependencies, native build provenance and their notices must still be reconciled. The archive's metadata is not a complete dependency graph.
- Flutter notices include MPL-2.0 for dbus and fallback_root_certificates. Preserve notices and exact upstream source availability for any covered files actually distributed. See [dbus 0.7.15](https://pub.dev/packages/dbus/versions/0.7.15/license) and [MPL 2.0](https://www.mozilla.org/en-US/MPL/2.0/). Presence of an MPL text alone does not establish that the dependency's executable is shipped. 
- Confirm exact versions, corresponding source availability, applicable license texts, bundled font/image provenance, SDK redistribution permissions and signed-release archive contents. Mac packages require separate inspection. Existing debug APK is not a production or legal-compliance certification.

## Automated evidence

The JSON inventory records every native library, notice file, Google model asset and embedded version record by exact path, with SHA-256 for binary/notice/model files. The audit script validates ZIP integrity, checks required project/upstream notices and collects the same metadata on future builds. CI exports the resolved Dart lock/graph and Gradle runtime graph alongside the APK inventory. Missing notices fail the evidence step; completing that step does not automatically clear legal review.
