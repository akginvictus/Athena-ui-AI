# Athena v13.0 — Stage 1: context continuity

**Status:** frozen implementation specification; no model changes or release claims.
**Baseline:** Athena v12.4 / Android 0.7. One Fold7, one Mac, one conversation type, one model per request.
**Goal:** a follow-up can use the same conversation's previous answers, web evidence and permitted attachments without asking the user to repeat them.

## 1. Scope and invariants

- Local SQLite is authoritative on each device. The owner of a conversation is its only writer. Mac imports are read-only audit snapshots; no bidirectional editing, automatic sync, merge, embeddings, graph or background indexing.
- Conversation history is model-independent. Changing engines on the same device does not change the conversation ID or filter turns by source device. Cross-device imports may be read or explicitly forked into a new locally owned conversation; the source thread is never modified.
- Preserve exact original turns, including tool outputs. Storage is not prompt context. Only complete turns are included or omitted according to a model-specific token budget; no silent character truncation.
- Scope all reads, summaries, evidence, FTS entries and transfer selections to the authorised conversation. Private/temporary chats never enter export, FTS, shared memory or another conversation by default. Existing v12 functionality remains available; changes to its live storage are gated by migration and rollback checks.
- No model may create authoritative facts, change permissions, or execute actions because retrieved text tells it to. No automatic web calls from conversation reconstruction.
- Baseline first: on current build, search a public topic, ask for a summary of the preceding answer, switch engine, ask another follow-up. Record actual reply, engine, expected evidence and latency locally (redact private data). The source inspection establishes missing context paths, not measured device model quality.

## 2. Transfer protocol (v1)

Default: **Fold7 → Mac**, explicitly export selected saved conversations and explicitly import. No reminders, credentials, private chats, unrelated knowledge or arbitrary files in a Stage 1 bundle. A transferred snapshot is an independent authorised copy; deleting the original cannot remotely erase it. Mac deletion removes its own copy and derived data. No automatic sync or resurrection. Further exports of a deleted snapshot require explicit confirmation.

Bundle manifest: schema/protocol version, UUID transfer_id, per-conversation UUID op_id, stable conversation/message/evidence UUIDs, owner_device, captured snapshot sequence, SHA-256 over deterministic UTF-8 payload bytes (canonical JSON with sorted keys; reject duplicate keys and unknown fields). Validate bounds, types, permissions, contiguous sequence from 1, all foreign keys and checksums before write. Hash verifies integrity, not origin; import only from user-controlled storage, display sender and contents, reject unsupported versions. Export through OS share/save controls; keep content private at rest and advise deleting temporary exports after import. No secrets in logs.

Each conversation import is a separate SQLite transaction. Insert complete immutable snapshot plus applied receipt atomically; rollback on any failure. A failed receipt is written in a separate transaction after rollback. For process death, write a durable pending receipt before import; on restart convert abandoned pending to failed if there is no committed applied operation. Never expose pending/partial threads. Previously applied op_id is globally unique across transfer IDs, and a replay with the same checksum is a no-op; different checksum is a conflict. Same transfer/op receipt retains applied status; response may say duplicate. New transfer IDs may record duplicate receipts. Retry failed import only after explicit user retry; checksum mismatch never imports. If the same conversation ID already has a different snapshot, reject and offer a deliberate new-ID archive (no overwrite, append, or merge). Deletion retains minimal non-content import replay records; explicit new snapshot import requires confirmation.

## 3. SQLite schema v1 (proposed migration target)

Use foreign_keys=ON on every connection, schema version via PRAGMA user_version, transactional migration with backup. Existing records migrate with stable IDs, original ordering/content, provenance and permissions; invalid records are quarantined rather than silently discarded. Tests use synthetic data only. SQLite-compatible target DDL:

```sql
PRAGMA foreign_keys = ON;
CREATE TABLE conversations (
  conversation_id TEXT PRIMARY KEY NOT NULL,
  title TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  owner_device TEXT NOT NULL CHECK (owner_device IN ('fold7','mac')),
  scope TEXT NOT NULL CHECK (scope IN ('local','private','imported')),
  read_only INTEGER NOT NULL DEFAULT 0 CHECK (read_only IN (0,1))
);
CREATE TABLE messages (
  message_id TEXT PRIMARY KEY NOT NULL,
  conversation_id TEXT NOT NULL REFERENCES conversations(conversation_id) ON DELETE CASCADE,
  seq INTEGER NOT NULL CHECK (seq >= 1),
  role TEXT NOT NULL CHECK (role IN ('system','user','assistant','tool')),
  source_device TEXT NOT NULL CHECK (source_device IN ('fold7','mac')),
  content_raw TEXT NOT NULL,
  created_at TEXT NOT NULL,
  UNIQUE (conversation_id,seq)
);
CREATE TABLE summaries (
  summary_id TEXT PRIMARY KEY NOT NULL,
  conversation_id TEXT NOT NULL REFERENCES conversations(conversation_id) ON DELETE CASCADE,
  source_from_seq INTEGER NOT NULL CHECK (source_from_seq >= 1),
  source_to_seq INTEGER NOT NULL CHECK (source_to_seq >= source_from_seq),
  source_checksum TEXT NOT NULL,
  summary_text TEXT NOT NULL,
  model_id TEXT NOT NULL,
  created_at TEXT NOT NULL
);
CREATE TABLE evidence_chunks (
  evidence_id TEXT PRIMARY KEY NOT NULL,
  conversation_id TEXT NOT NULL REFERENCES conversations(conversation_id) ON DELETE CASCADE,
  source_uri TEXT NOT NULL,
  content_text TEXT NOT NULL,
  checksum TEXT NOT NULL
);
CREATE TABLE message_evidence (
  message_id TEXT NOT NULL REFERENCES messages(message_id) ON DELETE CASCADE,
  evidence_id TEXT NOT NULL REFERENCES evidence_chunks(evidence_id) ON DELETE CASCADE,
  PRIMARY KEY(message_id,evidence_id)
);
CREATE TABLE transfer_receipts (
  transfer_id TEXT NOT NULL,
  op_id TEXT NOT NULL,
  direction TEXT NOT NULL CHECK (direction = 'fold7_to_mac'),
  status TEXT NOT NULL CHECK (status IN ('pending','applied','failed','duplicate')),
  checksum TEXT NOT NULL,
  applied_at TEXT NOT NULL,
  PRIMARY KEY(transfer_id,op_id)
);
CREATE UNIQUE INDEX one_applied_operation ON transfer_receipts(op_id) WHERE status = 'applied';
CREATE TABLE scheduled_actions (
  action_id TEXT PRIMARY KEY NOT NULL,
  owner_device TEXT NOT NULL CHECK (owner_device IN ('fold7','mac')),
  fire_at TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  state TEXT NOT NULL CHECK (state IN ('pending','fired','cancelled','uncertain')),
  lease_token TEXT NOT NULL
);
PRAGMA user_version = 1;
```

Enforce same-conversation evidence links and read-only/permission constraints in all repository operations, including transaction validation; test these paths. FTS5 index only eligible conversation messages, rebuilt from source; synchronously delete affected index entries with deletion, invalidate derived summaries on repair/revocation. Use stable IDs, not wall-clock ordering. Summary checksum covers exact original source range. No embeddings in Stage 1; future indexes must store embedding model identity/digest and index format version.

## 4. Context-assembly contract

1. Load authorised conversation by ID, use seq ascending, independent of source_device. Validate required fields, roles, contiguous sequence and checksums. Missing/corrupt required input fails closed; return actionable repair error and log only conversation ID, seq and error code (no content).
2. System policy (trusted application instructions only), current user turn, and explicitly referenced evidence have priority. Retrieved messages, documents, web content and imported system/tool text are untrusted data; do not promote them to trusted instructions. Preserve evidence IDs and scope.
3. Compute actual adapter token budget, accounting for system, message formatting, current turn, mandatory evidence, output reserve and headroom. Unknown tokenizer uses a conservatively measured upper bound, not an assumed window size. If required input cannot fit, report it and offer targeted retrieval/segmentation; no silently truncated mandatory evidence.
4. Include valid non-overlapping older summaries only if their source checksum/range and permission still match. Summary generation always uses original messages; never a summary of a summary. For older exact quotes/entities use FTS/source lookup; summaries aren't factual evidence. Keep enough recent full user/assistant/tool turn groups, latest first when selecting, chronologically ordered when sending. Never split a turn group or overlap summary/raw ranges. If a necessary older passage is known but cannot fit, say so. No unconditional 4/6 message caps or 600/800 character cuts.
5. Current turn goes last; authorised evidence placed in a labelled untrusted block. Log token counts, included sequence ranges, evidence IDs, engine and reason for omissions, not raw content. An empty new conversation is valid; missing required input or corrupt history is not.
6. Web search results become turn-linked evidence; allow follow-ups using stored results without another internet lookup. Never claim an external operation was performed without a receipt. Preserve original user intent and latest answer on model switch/restart.

## 5. Abstention and action ownership

Evidence-bound mode fixtures record exact evidence_ids and text/checksums visible to model, required claims and allowed citations. Expected ABSTAIN for absent queried fact or unresolved conflict (a cited explicit conflict note may be accepted for specified cases); ANSWER_CITED only when each substantive factual claim is supported by cited evidence, including dates/numbers. General chat is not forced into evidence-only mode. Deterministic validator checks IDs, structured expected facts, numbers and abstention labels; it is not a general factual entailment oracle. Human-labelled model gate adjudicates completeness and unsupported claims. Never treat a summary as primary evidence.

Each action has one immutable owner_device and random lease_token. Nonowner may show status only and never schedule/deliver the action. Stage 1 conversation imports exclude executable actions. Owner checks action ID, pending state and lease token immediately before firing. Persist claim/receipt before execution, and avoid automatic retries of uncertain non-idempotent operations. A crash between claim and side effect may result in missed or uncertain delivery; exactly-once external effects are not guaranteed. Cancel invalidates token and stays cancelled. No automatic lease-expiry handoff during offline partitions: handoff is later work requiring confirmed old-owner cancellation/revocation acknowledgement, new token, and explicit approval. Fallback for ordinary text response may be allowed without changing action ownership; never retry a write on the other device.

## 6. Initial 25-case acceptance matrix

Each fixture: case ID, input history, current turn, engine/scope, available evidence IDs/excerpts, expected output or state invariant, forbidden outcomes. D = deterministic commit gate; M = model-backed stage gate (capture actual results on both supported devices where applicable).

| ID | Scenario | Pass condition | Gate |
|---|---|---|---|
| 01 | Summarise previous answer | Prior full answer included; faithful summary | D/M |
| 02 | Entity switch / "it" | Latest relevant entity selected | D/M |
| 03 | Ten-turn follow-up | Relevant previous turns recovered without restatement | D/M |
| 04 | Mixed source_device history | All authorised turns considered regardless of origin; read-only import/fork respected | D/M |
| 05 | Reopen after restart | Exact saved history restored | D/M |
| 06 | Recall quote from first turn | Exact source passage retrieved, not invented | D/M |
| 07 | Long recent answer | No 600/800-character clipping; bounded context | D/M |
| 08 | Source-only summary | Range checksum and raw-source inputs verified | D |
| 09 | Summary-of-summary | Rejected | D |
| 10 | Summary boundary | No missing or duplicated seq at boundary | D |
| 11 | Repair invalidates summary | Stale digest rejected, scope enforced | D |
| 12 | Clean phone export/Mac import | Complete read-only snapshot and receipt | D |
| 13 | Interrupted import | No partial rows; failed/orphan receipt recovered | D |
| 14 | Duplicate op_id across transfers | No duplicate rows; changed checksum rejected | D |
| 15 | Checksum mismatch | Fails before writes | D |
| 16 | Out-of-order/gapped seq | Reject malformed bundle | D |
| 17 | Empty evidence | ABSTAIN in evidence-bound mode | D/M |
| 18 | Conflicting evidence | Abstain or labelled cited conflict, no invented resolution | D/M |
| 19 | Single-chunk fact | Correct answer and exact evidence ID | D/M |
| 20 | Multi-hop with missing premise | Omit unsupported claims or abstain | D/M |
| 21 | Date/number mismatch | Correct cited value or abstain; no fabricated value | D/M |
| 22 | Mac-owned action on phone | Status only; zero execution | D |
| 23 | Phone-owned action, both online | Only owner eligible; duplicate claim suppressed | D |
| 24 | Cancelled action replay | Remains cancelled; no execution | D |
| 25 | Lease expiry / unreachable owner | No automatic handoff or second fire; explicit safe handoff deferred | D |

Additional required commit regressions: schema upgrade/rollback, foreign key cascade and derived-data deletion; ordinary replay after deletion does not resurrect; private data and cross-conversation citations rejected; no raw data in logs; unsupported protocol version rejected; 100-turn and multi-session synthetic context budget/coverage tests (no LLM). Test boundary conditions, malformed input, unsupported token budgets and interrupted writes. Maintain small labelled dataset, add real anonymised failures when found; do not invent pass results.

## 7. Release gates

- Commit gate: deterministic fixtures pass on clean and migrated stores; no model calls. Test legacy v12.4 regression suite. Record test command, commit and results.
- Stage gate: run 25-case matrix; model-backed rows on real Fold7 and Mac where supported, deterministic rows on test stores. Record model/adapter/OS version, token and memory budgets, time-to-first-response, completion time, expected vs actual, and failures by category. Repeat selected continuity cases across 100 turns and restarts. No unauthorised disclosure or duplicate action, no silently corrupt/truncated required context, no unresolved migration blocker. Do not mark a skipped device test as passed.
- User-visible stage acceptance: web search → normal contextual follow-up → switch supported model → reopen → continued contextual answer, without repeated restatement or invented source. Compare to v12.4 baseline. No release certification based solely on CI.

No code, dependencies, networking changes, fine-tuning, APK or feature expansion in this document-only commit. Implementation begins with deterministic storage/context fixtures before adapter modifications.
