# Athena engineering contract

## Permanent engineering philosophy

**Privacy first. Maximum intelligence. Minimum resources. Never break what works.**

- Build sovereign personal intelligence: the user's data, knowledge, memory and model choices remain under their control. Local by default; no silent cloud fallback, telemetry or external transmission.
- Pursue the highest useful reasoning, accuracy, context continuity and evidence quality possible on available hardware. Prefer better algorithms, retrieval, deterministic computation, verification and adaptive routing before adding compute or larger models.
- Minimise tokens, latency, CPU/GPU/NPU load, RAM, storage, energy and dependencies without sacrificing correctness, essential context, privacy or user experience. Choose the simplest adequate solution; measure improvements rather than assume them.
- Today's model and hardware constraints guide implementation, not long-term ambition. Keep engines, interfaces and data formats modular and replaceable. Learn from advances in AI; test new techniques and adopt them when they genuinely improve Athena.
- Preserve established functionality, data and UX. Make incremental, backward-compatible changes; isolate experiments, test against known-good baselines, retain rollback, and never ship a known critical regression.
- Be ambitious and honest: distinguish a current blocker from a permanent impossibility, investigate credible alternatives, document unverified claims and never invent results. Compare Athena against its own measured baseline and real user needs, not a requirement to beat every cloud service at every task.

## Engineering execution and release gates

Mac and Android operate independently; shared DNA means identical behavioural contracts and platform-appropriate implementations. Future iOS uses the same contracts.
- Audit existing interfaces, reproduce the defect, patch minimally, test, benchmark, verify, commit, release. Preserve working features, data and rollback. No needless dependencies, redesigns or model swaps.
- Local-first; explicitly approve external transmission. Untrusted retrieved content never authorises actions. No automatic external replies.
- Deterministic work first: exact arithmetic, clock/calendar and explicit supported operations. Ambiguous instructions require clarification or model reasoning. Use indexed dispatch where applicable, not false O(1) claims for parsing/retrieval/inference.
- Confirm destructive or externally visible actions; verify actual completion and record structured receipts. Report uncertainty, cancellation and errors truthfully.
- Keep one inference at a time where resources require; use bounded context, visible omissions, model capability checks, cancellation and measured resource budgets.
- For each change, keep a coverage ledger (ID, status, code, test evidence), minimal patch, specific tests and open risks. Stop the affected task when a required interface is missing; identify its exact symbol. Never fabricate results.
- P0: runtime, context, memory, knowledge, attachments, Council, deterministic correctness, privacy, action integrity. P1: adaptive routing, measured acceleration, offline voice.
- Gates: existing tests pass; ATH-QA-039–041 20/20 per platform, including long chats; Golden Dataset >=95%; warm TTFT <=3s target; no privacy leaks or fabricated action success. Real hardware measurements needed for throughput, memory, battery, thermal and cancellation. Synthetic fixtures are not physical or model validation.
- Weekly consolidated candidate releases; do not merge failing or unverified production releases into main. Keep versioned source, APK checksums and rollback instructions.
- Cache only exact token prefixes in the same authorised conversation and model context; clear on lifecycle or scope changes and decode errors; report reused tokens, never cache private answers. Hardware offload is opt-in until validated; report requested offload separately from actual utilisation. Voice requires explicit local language pack, no cloud fallback, bounded recording and cancellation. Do not substitute synthetic fixtures for the owner's Golden Dataset.
