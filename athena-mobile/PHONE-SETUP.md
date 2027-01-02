# Native phone intelligence (v13.4 candidate)

Open Settings → Phone AI → Get Qwen model. Download an instruct GGUF (Q4_K_M, 1.5B recommended first), then select Import local GGUF model. No terminal is needed. The model stays in app-private storage; inference is offline. Native CPU is text only; use Nano or another verified vision model for images. Import copies the file; reserve space. Existing external engines remain optional below.

# Athena on the phone — 0.3 candidate
Athena uses a local model process; the app does not bundle model weights. The previous client only looked at llama.cpp port 8080, which is why installing or running Ollama on its default port did not work. The new client discovers both fixed loopback endpoints:
- Ollama at 127.0.0.1:11434 (native tags/show/chat API, streaming).
- Trusted llama.cpp or compatible offline runtime at 127.0.0.1:8080 (buffered replies).
Models are discovered without sending a question. Cloud-tagged/remote and embedding models are excluded from Ollama discovery; metadata is checked again before inference. The user must run Ollama in local-only mode and trust the local runtime: a third-party loopback service could itself make network requests, so test in airplane mode after downloading. No endpoint entry, proxy, redirects, automatic downloads, external model APIs or silent cloud fallback.

## One-time setup on the actual Fold7
Install Termux from its [official installation instructions](https://github.com/termux/termux-app#installation). In Termux, run:
```sh
pkg update && pkg install -y ollama
export OLLAMA_HOST=127.0.0.1:11434 OLLAMA_NO_CLOUD=1 OLLAMA_NUM_PARALLEL=1 OLLAMA_MAX_LOADED_MODELS=1
ollama serve > ~/athena-ollama.log 2>&1 &
sleep 4
ollama pull qwen2.5:3b
ollama list
```
The official Termux package is community-maintained, not a separately certified Android Ollama app. The download needs internet. Keep the local server running; phone battery restrictions/process termination can stop it. On an emulator, install the runtime **inside the emulator**; localhost does not refer to your Mac. Open Athena, select Phone intelligence and choose the detected model. Send "hey" and expect a real generated answer; "Detected" means catalog success, "Verified reply" means a completed inference. Test with airplane mode once downloads are complete. If server exits, restart the export and serve commands; inspect ~/athena-ollama.log. Smaller models may be faster. No claim of actual device performance.

## Durable architecture
Canonical brand asset: docs/athena.svg (web, Flutter and raster Android launcher; raster uses the same SVG with padding). Native launch image and Flutter startup/working animation respect Flutter reduced-motion settings. Future iOS uses the same loopback adapter contract only with a tested supported runtime; no iOS target yet. Preserve portable JSON protocol and replaceable adapters. Embedded runtime, device-tested voice, full desktop parity and controlled automation remain future work.
