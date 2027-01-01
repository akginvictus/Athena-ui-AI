# Athena v13.4 — runtime foundation candidate

Parent 67bcb75b425c16ccf47da2376f883bbd16d31242. This is a staged candidate, not an accepted production release.

- Android: in-process ARM64/x86-64 CPU llama.cpp, pinned to d979f2b176217a062c57c24355db8c1dc3dfc7d5; native text-only generation, streaming UTF-8, cancellation during loading and decode, one model resident for up to five minutes, token-count-based context sizing. No foreground Termux, loopback HTTP, cloud or Android service required for the native route. Existing Nano/Ollama/llama server paths remain available. No automatic migration or download of Termux models. Only instruct GGUF with a supported chat template; vision remains available through existing compatible engines.
- Import: Android system picker, magic check, 5 GiB hard cap, bounded streaming copy to app-private no-backup directory; never modifies original file. Publisher page is optional. No verified checksum from publisher; use trusted files. Models are not included in workspace backup. This first candidate lacks an in-app model deletion manager (Android app data reset deletes everything, so not recommended).
- Android result details expose numeric request latency, first visible text, load/prefill/decode durations, tokens/s; no prompt or response content in metrics. Council runs remain bounded and separate models may unload as before. Mac stores last inference's timing breakdown in existing reply details without changing its established model transport. Mac first-stream-text is from stream opening, not end-to-end TTFT.
- Native runtime uses CPU only. GPU/NPU, sustained thermal performance, actual GGUF quality and cold/warm latency must be measured on Fold7. Existing user Golden Dataset and hardware not available in CI. No claimed physical performance gain.
- CI builds both ABIs and verifies ARM64 library + license inside APK; Flutter tests cover native mocked wire, context, UTF-8, numeric receipt, vision rejection, existing regressions. Real native inference requires a model and physical validation.

## Acceptance checklist
1. Install over existing APK (matching signing key), import Qwen2.5 1.5B Instruct Q4_K_M or 3B Q4_K_M GGUF through Settings > Phone AI. Do not uninstall previous app; export encrypted workspace first. Close Termux and disconnect internet; select Native CPU. Use a substantive prompt, not the instant greeting path.
2. Run five cold and 20 warm short prompts; record first text, load, prefill, decode, tokens/s. Repeat same GGUF/quantization and prompt on optional Ollama with Termux foreground/background; compare medians and p95. No cloud requests during local test.
3. Switch chats and models, verify full recent turn carried forward; test cancellation during load and stream, restart, fold/unfold, screen lock and thermal pressure for 15 minutes. Native foreground chat must not require external app or system battery exemptions; Android can suspend background work.
4. Verify current chat, memory, attachments, reminders, Council, Mac connection and rollback. Run owner's Golden Dataset. Stage remains open until 100% essential context, no critical regressions and agreed performance targets (warm TTFT <=3 s and suitable 3B >=15 tok/s) are measured.

## Incremental intelligence contract
See root AGENTS.md. No production claim until all gates pass.

| ID | Status | Implementation / test |
|---|---|---|
| P0-1 | PARTIAL | Embedded pinned CPU runtime; native device performance UNVERIFIED |
| P0-2 | PARTIAL | Native timing, app PSS before/after, Android thermal status and severe thermal admission guard; Mac inference timing. Peak RSS, battery and hardware counters UNVERIFIED |
| P0-3 / ATH-QA-039 | PARTIAL | Exact local civil date and bounded arithmetic before model lookup, including disconnected general chat and Council. Shared 20-case utility fixture, year rollover. Full device/long-chat gate UNVERIFIED |
| ATH-QA-040/041 | PARTIAL | Ambiguous tasks go to existing model/context route; explicit corrections depend on model and history. No universal deterministic semantic reducer. |
| P0-4 | PARTIAL | Existing memory/context and evidence checks preserved; Golden Dataset pending |
| P0-5 | PARTIAL | Existing verified PDF receipts; Android reminder confirmation requires schedule result and matching stored ID/time. Native cancellation retained. OS delivery is not guaranteed by readback. |
| P1-router/cache/residency | PARTIAL | Direct utility router and existing explicit model selection, bounded context, idle model residency. KV reuse/adaptive semantic router not yet implemented |
| P1-voice | BLOCKED | Existing voice preserved; TinyASR integration requires verified upstream ABI, offline packs and device tests |
| P1-acceleration | BLOCKED | CPU baseline first; no GPU/NPU claim |
| GATE-Mac | TESTED | Self-test and extracted browser contracts executed locally |
| GATE-Android | UNVERIFIED | Changed candidate requires fresh Flutter/native APK CI |
| GATE-device | BLOCKED | Physical M5/Fold7 and owner Golden Dataset not available here |

Direct date uses the device's local civil clock, not a model or network. Unsupported/ambiguous arithmetic, timezone requests, attachment-dependent questions and explicit web requests are not intercepted. A read-back is verification of the stored reminder, not proof it will fire. Native PSS samples describe this application process, not peak memory or GPU/NPU utilisation.

## Indexed dispatch slice
- P0/P1 routing: fresh per-discovery model index on Mac and Android; one pass to build, average constant-time exact selection, no stale capability trust. Android Council probes only explicit member provider families (Nano-only skips both loopback servers; native preference for automatic Nano+native). Still verify installed Ollama metadata before sending prompts. No silent model swap.
- P0 deterministic: shared utility cases extended to local time and strict numeric output requests; unknown time zones and complex instructions remain model/clarification tasks. No caching of time, private model answers, evidence or authority decisions; a cached answer can otherwise be stale or escape scope. Arithmetic is cheap enough not to warrant a response cache.
- P0 measurements: Mac reports time from send to first displayed text separately from first raw stream piece; review-gated outputs can intentionally delay display. Native CPU app PSS and thermal samples remain separate from peak device RSS/battery/hardware counters.
- Tests: extracted browser model-index and time/utility fixtures, Android immutable catalog/index and explicit provider selection fixtures. Previous regressions unchanged.
- UNVERIFIED: actual device inference, sustained thermal/power/latency, Golden Dataset and semantic correction accuracy; native GPU/NPU and TinyASR integration require verified upstream interfaces and physical acceptance. KV/prompt caching requires an isolated session-aware cache design and hardware measurements, not cached private answer reuse. No production sign-off.

## Optional voice and isolated prefill candidate (supersedes earlier pending entries)

- **Android KV:** exact token prefix only, per conversation UUID, matching model/capacity/thread configuration; re-decodes final prompt token for logits. Requires intact sequence from position zero and successful llama.cpp suffix removal; otherwise rebuilds. No persisted cache, no Council cache, clear on new/deleted chat, background, cancellation/error, model switch or idle unload. Counts reused prompt tokens; comparison is O(n), not O(1). Device-level equivalence and acceleration measurements pending.
- **Mac voice:** optional TinyASR API v10, pinned source 82df8aaa266baacd80f54f80459028dd24e55b31. Run `bash athena12/install-tinyasr-mac.sh` (requires Rust) and place trusted uncompressed model as en.tzf, hi.tzf or fr.tzf and silero_vad.onnx in ~/Library/Application Support/Athena/TinyASR. Choose TinyASR in Voice settings. Authenticated localhost endpoint, bounded PCM, subprocess timeout, no saved audio. Existing recognition remains default.
- **Android voice:** candidate APK CI builds pinned static library for both ABIs; Settings > Offline speech engine imports the same language/VAD files. Local AudioRecord, bounded 30-second capture, silence stop, explicit cancellation/foreground lifecycle. Fixed English/Hindi/French language; not tested with real weights, not a simultaneous duplex engine. Existing offline recognition is the default.
- **GPU:** opt-in experimental `ATHENA_VULKAN=1` build, llama.cpp offload admission and CPU retry only on failed initial accelerated model load; actual utilisation/speed not inferred from requested layers. Mac Ollama controls Metal and its own internal prefix cache; application-level KV isolation there is not verified. Hexagon NPU requires the vendor SDK, HTP libraries/signing and device compatibility; not enabled. Do not equate Nano's device inference with Qwen NPU support.
- **Golden Dataset:** use existing file in fixture schema (`athena12/intelligence_benchmark.py` CASES fields). Mac: `python3 athena12/intelligence_benchmark.py --dataset /path/to/golden.json --models MODEL1 MODEL2`. Score Fold7 recorded responses in matching fixture order with `python3 athena12/intelligence_benchmark.py --dataset /path/to/golden.json --answers /path/to/phone-answers.json`. Both require all ten categories and fail below 95%; output omits actual response text unless explicitly requested on Mac. Human semantic adjudication remains separate. No personal dataset was located; synthetic tests are not Golden acceptance.

### Remaining release gates
Physical M5/Fold7 TTFT, decode rate, battery/thermal, TinyASR accuracy and true cache equivalence, optional Vulkan validation, Hexagon SDK/runtime packaging, Mac KV isolation, Golden Dataset and ATH-QA-039–041 repetitions remain UNVERIFIED. Previous signed APK is kept as rollback; candidate is not yet a production release.
