# Athena v13.0 candidate — December 30, 2026

Extends the v12.9 foundation rather than replacing working engines, memory, or data.
The production handoff PF-01–19 remains the acceptance authority.

- Ask, Talk, Hub, Settings: Android adaptive rail/bar; Hub combines reminders, memory, knowledge, research, Council and saved conversations. Desktop adds Talk and Hub shortcuts while retaining legacy actions, and the voice dialog uses a dark Ouroboros theme.
- Android Talk is explicit half-duplex: offline recognition, current conversation/model, offline UK voice output, mute, pause/cancel and end. Native callbacks are scoped to recognition sessions; background stops capture/playback. No continuous microphone or cloud voice. Installed voice availability varies. Actual waveform amplitude is not measured.
- Both platforms use a narrow exact integer arithmetic/comparison grammar, with no arbitrary expression evaluation or model call for matching local requests. No evidence or Council bypass.
- Existing memory/backup/source ingestion and pairing retained unchanged. No storage migration.

Local checks: 109 desktop self-tests, 7 browser context/numeric tests, 19 gateway tests passed. CI must verify Android widget, native and build gates, including the new mocked voice test. Actual Mac microphone and physical Fold7 gates are unrun. Do not equate mocked voice with physical-device verification.

Not completed: production P0 release gate (500 turns, 50 pages, 10 documents/images, genuine multimodal quality, clean-install recovery, entire real working day); unlimited input and durable task recovery; fully integrated runtime; persistent sync; advanced autonomy and career workspace. Existing storage and per-model constraints remain. This is a candidate, not production sign-off. Do not replace known-good main until gates pass. Roll back using existing app backup; Android upgrade signing compatibility must be confirmed.
