# Athena 2027 foundation candidate (Mac 12.6 / Android 0.9)

Protected baseline: `8b9b5d0512865ce8dfd51cd5bf2327edeb1c96b8`. No mandatory network, paired Mac, model, or new server. No database migration or changes to stable Nano text inference.

| Issue | Root cause / candidate change | Verification boundary |
|---|---|---|
| ATH-001 | Both packers rejected an oversized newest reply. Bounded extractive recovery, raw history preserved; phone retrieves older matching excerpts when room remains. | 500-turn deterministic packer and 50 oversized cases, not 500 actual model generations. Semantic recall, live 50-question tests and token calibration pending. |
| ATH-002 | Android sent PDF/Office to Mac and clipped text at 3K chars. Native local text, PDF and Office ingestion and source-ranked passages; retained in encrypted conversation storage. | Parsing requires actual Android tests. 64 MiB input, text 2 MiB, 250K extracted chars, 1,000 PDF pages, 100 OCR pages; Latin OCR. XLSX cached values, DOCX paragraphs, not full layout/semantic tables; selected passages, not exhaustive QA. |
| ATH-003 | Image always needed a Mac. Nano multimodal request; Ollama verifies vision capability before sending image. Text-only phone runtime uses labelled OCR. | Real Nano image capability depends on AICore/device; one active image in session; multi-image, cross-restart image replay, and visual benchmark pending. |
| ATH-005/006/022 | Timer on chat/search, stop speech, partial text on streamed stop, model/location display. | Physical interruption latency and TTS timing pending. No claims of actual remote cancellation. |
| ATH-009/010/016/024 | Local Council previously excluded Nano. Discover available Nano and loopback models, configurable local membership and synthesis, sequential calls, partial-failure and single-member fallback. | No claim about the second model's actual identity or runtime availability; mixed Mac/phone Council and 100-question comparison pending. |

| ATH-021 | Password-encrypted Android workspace export and restore (AES-GCM, PBKDF2, versioned header, integrity checks, explicit replacement; no credentials or alarms). | Native cryptography regression and Dart schema gate; physical clean-install recovery, Mac backup, original media attachments and cross-platform transfer still pending. |

Mac already supports local text parsing, selected PDF/DOCX/XLSX evidence and vision models. Existing settings panels and Work/Life stay unchanged. Preserve known-good rollback via previous signed app backup and previous APK (debug signing may prevent in-place downgrade; never uninstall without backup).

Outstanding acceptance gates: physical offline Mac and Fold7, 100-document/vision ground truth tests, multi-image, model quality/latency/thermal measurements, complete modular navigation/settings, Mac backup/restore, physical Android restore and optional sync and privacy audit. Do not merge until applicable device gates pass. Automation/enterprise/other platforms remain future stages of master specification.
