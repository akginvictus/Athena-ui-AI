# v13.1 Council candidate — 30 December 2026

One shared context packet per Council, independent local drafts and one bounded arbitration pass. No automatic external search, remote model calls, writes or new dependencies. Preserve individual chat, voice, existing local stores and rollback. Android Council uses the smallest selected model's budget; visual Council support is OCR-only, explicitly labelled. Mac uses existing selected text and authorized knowledge/profile. Unknown evidence IDs are rejected; this is not semantic entailment. Missing members, budget overflow and synthesis failure are disclosed. Original conversation remains stored.

## Executable QA
- Mac: 111 self-tests (including actual HTTP rejection tests on all 8 desktop routes, both team routes, GET and unknown route); 7 browser context/numeric tests.
- Gateway: 19 tests, including TLS, pairing, revocation, per-device isolation, every authenticated route's credential gate, invalid requests, 1,000-page PDF, vision capability checks, media consent and Council knowledge scope.
- Synthetic keyword retrieval benchmark: 50/50, not model accuracy.
- Android CI: existing Flutter/native tests and APK build, plus shared-context packet, budget, cancellation/fallback contracts (Mac), citation IDs and exact Ollama wire context. No automatic Markdown remote-image loads.
- Remaining physical/model gate: installed models, Gemini Nano capabilities, microphone, reminder scheduling after reboot, 500 turns, battery/network interruptions, real documents/images, live web/ComfyUI and a real job-search day. Not verified by mocked inference or CI.
- Limits: Android's four-member cap, Mac's eight-member cap, model context limits and single attachment UI remain; Council does not provide genuine vision, unrestricted autonomy, verified semantic claim checking or new multi-device synchronization. No claim that Council outperforms individual engines until a labelled benchmark is run. Existing gateway non-Council history remains scoped and unchanged.

Install only after reviewing build status; keep known-good main until physical release gate. Mac installer verifies source checksums and self-tests before backup/replacement. Android debug APK requires compatible signing identity.
