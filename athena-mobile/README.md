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
