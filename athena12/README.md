# Athena v12 — tested private release candidate

Standalone: **Athena.v12.py**, produced reproducibly with `python3 athena12/build.py` from the exact committed v11.4 baseline.

## Release gate

- 107 automated tests passed (Python and Node JS checks).
- 30 synthetic keyword retrieval questions: recall@10 100%, near-duplicate rate 0%.
- No Ollama, ComfyUI, AppKit/WKWebView runtime or Apple M5 hardware was available in the test environment. No live answer-quality, rendering, latency or memory claims are made.

## Improvements and scope

1. Regression: existing 93 tests retained, 14 tests added.
2. Interface: original embedded Ouroboros startup and task animation, reduced-motion support, selectable replies, code-block copy and clipboard fallback; verify native WebKit selection on Mac.
3. Responsiveness: auto-selected small local model for simple initial greetings when installed, smaller context/output budget for greetings, throttled streaming DOM updates. No proven speedup on hardware.
4. Media: independent model catalog checks, older loader schema fallback, missing-group diagnostics, opt-in manual model installation and UI chat/render mutual exclusion. Actual image/video renders and full GPU scheduling pending.
5. Knowledge: month-level date precision, possible as-of intervals, explicit authority preference without claiming truth, bounded aliases, scoped local research, requirement candidate mapping. Full entity graph, automatic supersession, layout-aware parser and semantic reranking are not completed.
6. Evidence: bounded reformulation when no result, explicit candidate labels, existing lexical/numeric citation checks; not entailment verification.
7. Model reasoning: honest-grounding prompt and JSON cleanup when valid, live synthetic 7-case model benchmark provided; 300-case benchmark and real-document labels still needed.
8. Council: 2–8 installed local chat models sequentially, compare/synthesis, all successful drafts represented in bounded synthesis, optional selected Knowledge folder excerpts and text attachments. Images and remote models not supported in Council; source IDs and factual entailment not verified in Council. Current model must be installed locally; individual model failures are reported.
9. MCP: scoped read-only search/research and existing local Council. Not an arbitrary MCP-client/tool-execution platform.
10. Schedule: opt-in local index-health brief while Athena is running. No background launchd installation or general proactive task engine.
11. Feedback: local aggregate summary; no automatic ranking tuning.
12. Distribution: standalone compatibility preserved, new logic factored into build modules. Existing macOS wrapper is not rebuilt or directly installed by this release.

External web and remote mirror calls remain disabled. Local models must already be installed; explicitly opening third-party links or updating via GitHub is outside the private inference path. No automatic external model downloads.

## Commands

`python3 Athena.v12.py --self-test`

`python3 Athena.v12.py --evaluate`

`python3 Athena.v12.py --benchmark-model gemma4:e2b` (requires installed local model; no personal history; reports actual pass/fail, not mock.)

`python3 Athena.v12.py --schedule-health-minutes 60` (runs only while the same Athena profile is active; set 0 to disable.)

`python3 Athena.v12.py --scheduled-health`

`python3 Athena.v12.py --feedback-summary` (close Athena first; opens the profile worker.)

In Knowledge mode, enter `/local-research topic one; topic two` or `/requirements Python; Kubernetes` to invoke bounded private evidence searches. Council: use compare/synthesis, expand **More models** for slots 4–8, and enable the selected Knowledge folders checkbox if desired.

No fabricated performance metrics. This is a staged release candidate, not an enterprise-certified release.
