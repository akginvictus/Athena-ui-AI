# Athena engineering contract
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
