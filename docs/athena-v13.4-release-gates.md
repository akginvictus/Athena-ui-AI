# v13.4 release evidence — 2027-01-02

Candidate only. Preserve the last working build. Repository tests cannot establish actual Fold7 latency, audible voice gender, owner knowledge accuracy or daily usability. Never send the private Golden Dataset or audio to CI.

## Backlog coverage ledger

All 76 IDs of the owner backlog remain tracked. A range means every ID in it, not completion. No P0 item is closed solely by compilation. The previous candidate adds context and stream diagnostics; this follow-up fixes offline voice selection and playback failure reporting, tests the current RAG engine, and adds a local trace gate.

| IDs | Scope | Remaining acceptance |
|---|---|---|
| AF-01–07 | Runtime, readiness, lifecycle, resources | Controlled physical traces, app switches/folds/locks, independent operation, thermal and memory stress |
| AF-08–10 | Long inputs and conversation | 500 turns, 50-page paste, 100-question batch, original-answer recall |
| AF-11–17 | Personal memory and model context | Folder update/delete, restart recall, cross-model evidence and private scope |
| AF-18–25 | Corrections, reference resolution, facts, provenance | Owner-labelled follow-ups, complete timelines, original evidence, arithmetic |
| AF-26–31 | Documents and vision | Local repeat uploads, 10 documents + 10 images, page coverage, active attachment and citations |
| AF-32–36 | Real file execution | Signed-copy synthetic and owner tests, unchanged original, actual artifact, cancel and privacy |
| AF-37–43 | Council | Physical model readiness, 0/1/2+ members, shared evidence, accuracy vs best single engine |
| AF-44–57 | UI, voice, privacy, backup, sync, release and workflows | Real usability, security, clean restore, compatibility and rollback; optional sync remains gated |
| AF-58–60 | Deterministic dates, ambiguity, instruction corrections | 20/20 per platform in fresh and long chats, zero model calls on supported exact tasks |
| AF-61 | Fragmented output / RAG | Current synthetic RAG and stream regression checks; real paired and standalone semantic coverage remains unverified |
| AF-62–65 | Talk and voice | Offline ASR/TTS, female UK preview, repeated turns, stop/interruption, actual waveform and Fold7/Mac owner check |
| AF-66–68 | Cache, acceleration, runtime lifecycle | Isolation, matched uncached/cached outputs, measured backend and model handling; no acceleration claims |
| AF-69 | Golden Dataset | Existing private dataset, >=95% with category counts, all critical facts correct, human semantic and physical acceptance |
| AF-70–72 | Connectivity, web, media | Pair/revoke/reconnect, local fallback, bounded search, verified artifacts and privacy |
| AF-73–75 | Future controlled autonomy, advanced intelligence, integrations | Deferred by backlog; do not expand before P0 stability |
| AF-76 | Governance and everyday use | Owner gym voice and working-day knowledge workflow, regression-free upgrade/rollback |

## Device evidence

Use the existing model/settings on both devices. Fold7: same GGUF checksum/quantization, fixed prompt `Explain TCP in 2 sentences.`, temperature 0, cap 64. Direct native and Athena embedded (optional external Ollama comparison), cold fresh/warm fresh/warm fixed long, 30 samples per condition. Match battery, temperature, fold state, history, and output length. Capture load, prefill, TTFT, total, generated tokens/sec, input/output tokens, PSS and thermal status; unsupported counters stay missing, not zero. `python3 athena12/device_latency_gate.py trace.json` evaluates the submitted redacted trace. It does not collect or authenticate hardware measurements. See its `Contract.fixture` for JSON shape (synthetic only). Warm fresh gate: p95 TTFT <=1.5 s, p05 decode >=22 tok/s, 50–64-token p95 completion <=5 s. Mac: record equivalent workload and Metal/backend evidence separately; no assumed NPU acceleration.

Voice: choose an installed offline English UK voice in Settings, preview and confirm by listening; Android voice identifiers do not reliably specify gender. Run airplane-mode mic-to-answer-to-speech, stop/replay and interruption on Fold7 and Mac. No silent substitution for an explicitly selected unavailable voice. Missing installed packs remain a guided error, not success.

Golden Dataset: `python3 athena12/intelligence_benchmark.py --dataset /private/owner-cases.json --answers /private/device-answers.json`. Run separately against each engine and platform with matched fixtures. Existing evaluator schema requires all ten categories and labelled regex checks; output includes per-category counts and failed case IDs. Pattern checks alone are not semantic acceptance; owner must assess critical facts, citations, execution and unsupported tasks. Do not upload the dataset or raw outputs. No owner dataset available in this environment.

The synthetic retrieval benchmark now imports v13.4, not v13.3. It tests 50 original facts, two collection-isolation cases and one deletion case. It does not measure hallucination, full document completeness, or semantic answer correctness.

## Follow-up P0 candidate

- AF-02/34/44: persist in-flight text before inference, checkpoint actual streamed text on backgrounding, retain failed/cancelled text and partial output, mark recovered requests interrupted; never replay automatically. Incomplete requests excluded from later inference and recall. Force-kill, attachment recovery and full device lifecycle still require testing.
- AF-50: restore accepts the current numeric inference metadata (`cached_prompt_tokens`, `requested_offload_layers`, `metadataMs`); unknown fields still fail validation. Added regression fixtures. Clean-device encrypted restore remains unverified.
- CI/build pending for these changes; no production promotion. Physical latency, offline ASR/TTS, semantic grounding and private Golden Dataset gates remain blocking, as do the other unevidenced P0 acceptance scenarios. No new dependency or model swap.
