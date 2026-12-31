# Athena v13.3 foundation slice (31 December 2026)

Parent: 42836ed2be9da46f3bf3905afd18c434ecbf8100, previously successful Android build. The complete AF-01–57 report is the acceptance authority; this increment is deliberately not a production release.

| AF | Change | Evidence/status |
|---|---|---|
| 11, 13, 14 | Phone profile editor no 1,500-character ceiling; preserve original profile and select bounded excerpts per model. Explicit personal snapshot identity queries and recall budget repaired. | Android tests added; device not validated. Overall encrypted-workspace size and folder snapshot limits remain. |
| 06, 26 | General unsaved phone chat with previously enabled local fallback can process a supported attachment when Mac unavailable; no silent cloud path. | Needs physical test; explicit phone modes unchanged. |
| 21, 23 | Mac explicitly registered memory sources get an identity/career-specific query rather than empty lexical terms. | Synthetic scoped identity test. Full chronological dossier remains open. |
| 32–36 | Mac local visual PDF stamp with explicit page/rectangle, two input attachments and saved command; transactional immutable output receipt, verified byte hash and scoped download/reopen; no generative claim. Phone gives explicit unsupported guidance. | Synthetic valid PDF + image, form values and other page verified; raster diff when Poppler installed; invalid coordinates, corrupt files, wrong chat, retry, deletion tests. Only visual stamping of unrotated/uncropped PDFs without digital signature fields; not cryptographic signing. Owner visual review required. |
| Other AF | Preserve v13.2 rather than promise untested changes. | Open: native Android inference/Termux latency, long input and batch staging, 500 turns, larger encrypted storage, Council real-model quality, synchronisation, UI, physical acceptance, owner Golden Dataset. |

## Usage

Mac: optional PDF tools are installed by the owner into a private directory (no chat downloads them):
```bash
cd "$HOME/Documents/Athena Local AI"
python3 -m pip install --target "$PWD/document-deps" -r document-requirements.txt
```
Original file and JPG/PNG signature must be attached to **the same saved chat turn**. Use `/sign PAGE X Y WIDTH HEIGHT`, PDF points from top-left (72 pt/in), e.g. `/sign 2 120 600 140 45`. Choose actual coordinates by inspecting the original, not by using the example blindly. Output is a separate verified downloadable copy. No external filing or transmission. Reopening the chat restores the receipt. Aborting the HTTP request cannot guarantee cancellation of already committed local output; reopen the chat to confirm state. Source documents and output remain in existing local history storage; at-rest encryption for Mac history remains an open gate.

## Current tests (local sandbox)
115 desktop, 7 browser, 19 gateway, 2 weighted benchmark contract, 4 actual document-output tests. 50/50 synthetic keyword retrieval; not the owner's Golden Dataset, which was not present in the workspace. No user signature or CV used. Flutter tests/build run in CI, physical devices unavailable. Stable main not promoted. Existing app installer verifies core and gateway hashes, runs built-in self-tests, backs up app and rolls back app resources on signing failure; real installation still requires target hardware.
