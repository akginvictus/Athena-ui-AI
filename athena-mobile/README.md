# Athena Mobile 0.5 — candidate

See [12.2 release notes](../athena12/V12.2.md) for updated pairing, local encrypted history, voice and Council. Older pilot instructions below are historical.

# Athena Mobile — Flutter pilot 0.1.0

Baseline: Athena.v12.py at a19f8b46e6c4fc1713217bcc3bc866acff823677. Existing Mac desktop app unchanged; separate TLS mobile gateway.

## Fold7
Official Samsung specs: 6.5-inch 2520×1080 cover and 8-inch 2184×1968 unfolded display, adaptive up to 120 Hz. App uses available logical width (navigation rail >=600dp, bottom bar below), original Ouroboros, safe areas, selectable Markdown and light/dark themes. Widget tests target 320/393/720/840 logical widths. Real Fold7 validation remains necessary.

## Connect
1. Install Tailscale on both devices and keep Mac awake. Tailscale can coordinate connections externally and relay encrypted traffic. A self-managed private WireGuard interface is also supported by explicitly passing --allow-private-lan. No public forwarding.
2. Keep Ollama and Athena Desktop running. Download the branch with root Athena.v12.py and athena-mobile folder.
3. From repository root run `python3 athena-mobile/gateway/mobile_gateway.py --bind YOUR_MAC_TAILSCALE_IPV4`. Privately transfer the displayed pairing JSON to your Fold7 (verify certificate fingerprint out of band); paste in Settings. Pairing code expires after 5 minutes, one use. Restart gateway for a fresh pairing code. Device PIN/password required to store credentials.
4. For Knowledge, explicitly grant existing collection IDs using repeatable `--grant COLLECTION_ID`. Get IDs by running Athena.v12.py --knowledge-status with desktop closed; reopen before gateway search. Default: no document access. If desktop binds to another local port, use --desktop-port PORT.
5. For revocation: `python3 athena-mobile/gateway/mobile_gateway.py --revoke mobile-DEVICE_ID`. Device ID returned from authenticated models API. Forget locally is not remote revocation.
6. Mac must be online and awake for AI. Reminders are phone-local, including when off-network. Allow notifications and exact alarms in the app; inexact fallback is labelled.

## Build
GitHub Actions workflow Athena Mobile APK runs baseline and gateway regression tests, Flutter analyzer/widget tests, builds debug-signed APK and uploads Athena-Mobile-APK with SHA256. Unzip artifact to install. Needs stable signing key for production upgrades; never commit signing keys. Local build with installed Flutter 3.32.8 and Android SDK: `bash athena-mobile/build-android.sh /absolute/path/to/build-folder`.

## Pilot scope / limits
Native Flutter chat, scoped Knowledge/research, compare/synthesis Council, model picker, Mac-only opt-in mobile chat storage isolated per device, local encrypted Android credential and reminder storage, paired private TLS with certificate fingerprint, Origin/Host checks, one-time pairing and revocation. No cloud model API, telemetry, microphone/camera access, arbitrary tools or new desktop data permissions. Gateway tested using mock model inference. Flutter SDK, Android SDK and Fold7 hardware not available locally: APK, widgets, exact alarms, reboot behavior, folding, keyboard and performance require CI/device validation. Buffered replies, not streamed. Voice, QR scan, generative media, full desktop chat/memory sync, offline AI and advanced autonomous MCP/agent/scheduling remain incomplete. This is a staged personal pilot, not production-certified.

## Optional phone-only intelligence provision
Choose **On this phone** or explicitly enable **Phone AI fallback** for unsaved General chats. Install a trusted local Android OpenAI-compatible runtime (e.g. llama.cpp server with a compatible quantised GGUF file) yourself and bind it exclusively to 127.0.0.1:8080. The client never connects to arbitrary model hosts, never downloads models, never proxies prompts, and does not send desktop knowledge to the phone runtime. Model inference remains offline *if the chosen runtime itself is offline*. An embedded model runtime and model weights are not bundled in this APK. Test on airplane mode before trusting the setup. The only cleartext exception is device loopback; the Mac gateway remains certificate-pinned HTTPS. Processing of client-visible messages and indexing counts is linear in input size where practical; SQL grouping/sorting and model inference do not have a guaranteed O(n) bound.


## 0.2 candidate (new workflow)
The Ask / Work / Life interface preserves an unsent question if the Mac is not paired. Tap **Get started → Connect my Mac** and scan your private QR or paste a connection code. The revised gateway supports both legacy JSON and an opaque connection code. Run it with `--copy-pairing` on macOS to put the code on the clipboard, or `--qr` to print a local QR (optional Python qrcode package; otherwise use the code). Compare the certificate fingerprint with the Mac display. Pairing needs a device PIN, a private VPN or explicitly allowed private LAN, and Ollama on the Mac. QR camera access is requested only when the scanner is opened. Do not share the pairing code. Upgrade both gateway and APK for scoped Council and evidence safeguards. The code is sensitive and expires in five minutes.

General chat does not retrieve knowledge. Work offers Knowledge, Private Research and Council. Council's knowledge switch uses only the phone's granted folders. Copy current conversation and delete saved chats are explicit actions. Pause cancels client requests but already-started Mac work can finish. Offline phone model installation remains separate. See [roadmap and future iOS adapter](ROADMAP.md) for precise scope; this release is not full parity.

## 0.3 phone inference
[One-time Android Ollama setup and privacy details](PHONE-SETUP.md). The phone checks Ollama's native port 11434 as well as a local llama.cpp server on port 8080. It distinguishes model detection from a successfully generated reply, supports Ollama streaming, model selection, first-launch and working animations, and uses the canonical web Ouroboros for the launcher. Requires a separately installed local runtime; no weights or runtime bundled.

## 0.4 candidate — pocket intelligence and creation
- **+** in unsaved General chat: choose a document or take/select a photo. Send one explicit attachment to your paired Mac over pinned TLS; the gateway deletes temporary upload bytes after the request. Android system picker/cache may retain a local copy. No global RAG ingestion or automatic cloud transfer.
- PDFs: up to 1,000 pages and 64 MiB with Poppler installed on Mac (`brew install poppler`). Searches text in 50-page batches and retrieves a bounded evidence set. Not exhaustive long-document synthesis; scanned pages reported but not OCRed in this path. Office/text up to 20 MiB; JPEG/PNG up to 8 MiB. Choose an installed local vision model for photos (e.g. a compatible vision-capable Gemma model). Camera/vision and 1,000-page retrieval tests are not physical-phone validation.
- **Gemini Nano** is independent on-device chat using Google ML Kit/AICore. Select in Intelligence, check availability, approve one-time download when required. Hardware/software and regional availability vary; emulator may be unsupported. No hosted Gemini API or free Gemini consumer account reuse. Current question only. Embedded Ollama runtime still not bundled.
- **Create** menu opens image/video studio. Start Mac gateway with `--allow-media`, keep ComfyUI running and install its compatible models. Draft image and 1–2-second video renders; up to 12 MiB preview. Media remains on Mac, isolated per paired device; no cloud generator, no automatic downloads.
- Voice and offline attachments/media remain pending. No claim of full desktop parity.
