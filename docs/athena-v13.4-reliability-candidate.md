# v13.4 reliability candidate — 2027-01-02

Baseline: 6970b87ff1357a01d38af9082031e179424ce61e. Android version 0.17.1+18. No new model, dependency, external service, migration or provider default.

| Backlog | Status | Change / evidence |
|---|---|---|
| AF-01 / QA-ANDROID-LATENCY-0134 | Partial | Explicit provider badge, Ollama metadata timing, disable hidden thinking when capability advertised (except GPT-OSS). Existing residency and privacy checks retained. No claim of faster inference without controlled Fold7 traces. |
| AF-61 | Partial / local tests pass | Gateway preserves whole accepted prior turns within 24 KB; explicit warning for omitted older pairs. Local and paired general/knowledge replies expose known token-limit termination; desktop reviewed/knowledge replies show limit and retrieval-budget omissions. Council, full semantic RAG coverage and evidence across sessions remain open. |
| AF-62/63 | Partial / CI pending | Waveform-only Talk centre, visible stop, no stale caption on entry, persistent ASR/TTS error, pack guidance and British voice preview. No silent cloud fallback. Actual speech, female voice identity, long speech and device lifecycle remain unverified. |
| Release gates | Partial | 116 core, 21 gateway, 11 browser-context, 4 document execution, 3 runtime, 4 evaluator self-tests passed locally (159); native prefix-cache fixture passed; 50/50 synthetic retrieval. Flutter/native APK CI pending. Physical acceptance and owner's Golden Dataset not available. |

Baseline fixture: new full-history gateway test fails on old code because the final fact is removed at character 800; passes after patch. Tests exercise full-turn budget, length limit, citation warning, provider metadata, and Talk controls; not a model-backed benchmark.

Next physical gate (not executed): same GGUF/quantization and exact fixed 64-token prompt, 10 cold/warm fresh and warm long trials on direct native, Athena embedded, optional Ollama; log provider, load, prefill, TTFT, decode, memory, thermal and cancellation. Target warm fresh TTFT ≤1.5 s, ≥22 tok/s and 50-token answer ≤5 s. Preserve working Nano option. Verify actual offline voice pack with headset/no headset and airplane mode, Mac equivalent, cancel and repeat. No forced new engine. Remaining backlog stays open until individually evidenced.

Rollback: prior source SHA and APK preserved; installer checksum updated for new Python and gateway. Do not promote main until release gates pass.
