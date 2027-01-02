<p align="center"><img src="docs/athena.svg" width="86" alt="Athena logo"></p>
<h1 align="center">Athena</h1>
<p align="center">Your personal intelligence. Your devices. Your data.</p>

Athena is a lifelong, noncommercial personal AI engineering project by Aakash Gupta. It builds a local-first intelligence workspace for macOS and Android, with interchangeable models, persistent knowledge, document retrieval, voice and optional private device connectivity. Its goal is dependable everyday use, not competition with hosted AI services.

**Privacy first · Maximum intelligence · Minimum resources · Preserve what works.**

## Status and downloads

| Platform | Latest development candidate | Evidence |
| --- | --- | --- |
| macOS | [Athena v13.4 Python source](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/Athena.v13.4.py) | Desktop regression passed |
| Android | [Athena Mobile APK ZIP](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53277123208/artifacts/18457372338) | Debug-signed; build and regression workflows passed |

**Candidate, not a production release.** The default branch retains the older v12.4 application; current development is on [athena-v13-foundation](https://github.com/akginvictus/Athena-ui-AI/tree/b911b6a21997058c2dd1885c8ea98159a6dbe826). The exact tested code is [`b911b6a21997`](https://github.com/akginvictus/Athena-ui-AI/commit/b911b6a21997058c2dd1885c8ea98159a6dbe826). Android artifact ZIP may require GitHub sign-in and expires on 2 April 2027. Extract `Athena.Mobile.apk` and check its included SHA256SUMS before installing. Back up existing data; do not uninstall to work around signature conflicts.

- [APK build and QA](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53277123208)
- [Context regression](https://github.com/akginvictus/Athena-ui-AI/actions/runs/53277123308)
- [Release and rollback instructions](docs/RELEASES.md)
- [Historical v12.4 and 1.0.1 documentation](README.legacy.md)

## What Athena does

- **Ask:** local chat, model switching, contextual follow-ups and optional public web search.
- **Talk:** offline speech recognition and speech playback where supported by installed engines and packs.
- **Knowledge:** authorised local files, memory, source-linked retrieval and evidence-aware responses.
- **Council:** configurable local/paired model comparison and synthesis; outputs remain model assessments, not independently guaranteed facts.
- **Hub:** reminders, knowledge and productivity workflows. Supported actions must produce verifiable results.
- **Continuity:** independent desktop and mobile routes, optional authenticated Mac pairing, encrypted Android workspace export and restore.

Feature availability depends on model capabilities, device, platform and configuration. See [architecture](docs/ARCHITECTURE.md) and [release gates](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.4-release-gates.md).

## Quick start (test candidate)

Mac with Python and a locally installed Ollama model:

```bash
git clone --branch athena-v13-foundation https://github.com/akginvictus/Athena-ui-AI.git
cd Athena-ui-AI
git checkout --detach b911b6a21997058c2dd1885c8ea98159a6dbe826
python3 Athena.v13.4.py --self-test
python3 Athena.v13.4.py --data-dir "$HOME/Documents/Athena Candidate Profile"
```

This uses a separate profile. For optional PDF/document dependencies, install the pinned [document requirements](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/athena12/document-requirements.txt) in a virtual environment. For updates to an existing native Mac app, use the [release guide](docs/RELEASES.md), not a fresh profile overwrite.

Android: after installing the test APK, select **Settings → Phone AI → Import local GGUF model**. An instruct GGUF is required for embedded CPU inference; weights are not bundled. Gemini Nano is device-dependent; existing Ollama/llama.cpp loopback runtimes are optional. [Phone setup](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/athena-mobile/PHONE-SETUP.md). Pairing is optional for local inference.

## Quality and transparency

The v13.4 candidate passed the desktop and Flutter regression workflows and Android APK compilation. The retrieval fixture has 53/53 synthetic hits, including scope isolation and deletion. This does **not** establish semantic RAG accuracy, actual device latency, voice quality or the owner's private Golden Dataset score. Real-device and semantic acceptance are still open. See [release gates](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.4-release-gates.md) and [changelog](CHANGELOG.md).

## Project community

- [Contribution and development guide](CONTRIBUTING.md)
- [Security and reporting](SECURITY.md)
- [Code of conduct](CODE_OF_CONDUCT.md)
- [Engineering principles](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/AGENTS.md)
- [Issues](https://github.com/akginvictus/Athena-ui-AI/issues)

**License status:** the source repository is publicly viewable, but no repository-wide license has been selected. Do not assume open-source reuse or redistribution permission. The maintainer will clarify the licensing terms before accepting code contributions. Third-party components and model weights have separate terms.

Athena remains an independent personal project, and ongoing development prioritises reliability, owner sovereignty and measurable progress.
