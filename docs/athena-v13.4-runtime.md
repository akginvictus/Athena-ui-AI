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
