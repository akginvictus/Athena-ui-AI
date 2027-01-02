# Releases and reproducibility

## Current testing candidate

- Commit: `b911b6a21997058c2dd1885c8ea98159a6dbe826`
- [Android APK artifact ZIP](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53277123208/artifacts/18457372338); debug-signed, expires 2 April 2027. The ZIP includes the APK and its SHA256SUMS.
- [Mac Python source](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/Athena.v13.4.py)
- [Android build workflow](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53277123208) — success.
- [Context regression workflow](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53277123308) — success.
- Android artifact ZIP SHA-256: `c4d1ead57b7d4c26ba510be951e4ccce8cf0da294351323fde993f2e8e069a4e`.

No production release or independent security certification. A signed stable APK distribution, permanent assets and release-specific third-party binary/SBOM verification remain release tasks. The source is [Apache-2.0](../LICENSE); see [third-party notices](../THIRD_PARTY_NOTICES.md). The default branch's legacy application is not replaced by this documentation update.

## Mac upgrade (existing native installation)

Quit Athena. This installer requires the existing Desktop Athena.app layout and checks the source hashes; if the layout differs, it refuses the update. Back up your local profile first.

```bash
PIN="b911b6a21997058c2dd1885c8ea98159a6dbe826"
curl -fL "https://raw.githubusercontent.com/akginvictus/Athena-ui-AI/$PIN/athena12/install-v13.4-mac.sh" -o /tmp/install-athena-v13.4.sh
bash /tmp/install-athena-v13.4.sh "$PIN"
```

It creates an application backup; retain it and the data backup. For a fresh isolated candidate, use the source-based quick start on the [README](../README.md).

## Android installation

Export encrypted workspace first. Extract the APK and verify the included checksum. Install over existing Athena only if Android accepts the matching signature. Do not uninstall or reset app data to bypass a mismatch. Model files are not included in workspace backup. Use the existing known-good candidate if the upgrade or setup fails.

## Release gate

Report automated checks, exact pin, actual device measurements, semantic evaluation and remaining limitations separately. Owner tests physical devices and the private Golden Dataset locally. Until all relevant P0 gates are accepted, do not promote the application candidate to stable main. See the [full release gates](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.4-release-gates.md).

Previous compiled artifact: [prior candidate APK](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53273805261/artifacts/18456980814). Preserve compatible backups and known-good installers locally before future updates.
