# Athena 2.0 Next (v10) — development build

This is an original implementation based on the user's Athena v9 application, not a merge or copy of the Onyx, AnythingLLM or RAGFlow repositories. Existing v9 remains untouched. The standalone launcher includes the new modules and regression tests.

## Start (Mac)

```bash
python3 Athena.v10.py --self-test
python3 Athena.v10.py --data-dir ~/Athena2-test
```

Open **Live Knowledge**. Queue a file or directory; select connected collections and use knowledge mode. To use the existing profile, quit older Athena versions and launch without `--data-dir`. v9 data is migrated in place when using the existing profile; prefer the separate profile first. Back up the profile before migrating it.

### Local enhancements (optional)

```bash
ollama pull embeddinggemma
brew install poppler tesseract
python3 -m pip install watchdog
```

For approximate vector search, optionally install `numpy hnswlib` in a compatible Python environment and launch with `ATHENA_HNSW=1`. Its index is an in-memory cache; SQLite remains authoritative and streaming exact similarity is the dependency-free fallback. Optional cross-encoder: install sentence-transformers and set `ATHENA_RERANKER_PATH` to an already downloaded local model directory. Optional model-assisted query planning: set `ATHENA_AGENT_MODEL` to a verified locally installed Ollama model. These optional external packages have not been tested with their real models here. Check their licenses before distributing.

Default file budget is 30 MiB, configurable with `ATHENA_FILE_LIMIT_MB` (maximum 250); Poppler PDF page count via `ATHENA_PDF_PAGES` (300 default, max 3000); OCR budget via `ATHENA_OCR_PAGES`; text/chunk budgets via `ATHENA_TEXT_LIMIT` and `ATHENA_CHUNK_LIMIT`. Large PDFs still have bounded extraction and partial results; not an unlimited streaming parser.

### Finder Services (Mac only)

```bash
python3 Athena.v10.py --data-dir ~/Athena2-test --install-finder-actions
```

Requires Xcode Command Line Tools/Swift. Builds an ad-hoc-signed local helper app. Finder right-click > **Services > Add to Athena Knowledge**, Snapshot or Disconnect. Enable Services in macOS settings if needed. The helper receives selected file paths as separate process arguments and queues them into the selected profile. It does not silently grant itself full-disk access. Start Athena for that profile to process requests; if it is closed, jobs persist. This is a Finder Services integration, not a Finder Sync extension or notarized global Finder badge implementation. The actual macOS compilation/installation must be verified on a Mac.

Alternative commands:

```bash
python3 Athena.v10.py --data-dir ~/Athena2-test --connect-path /absolute/folder /absolute/file.pdf
python3 Athena.v10.py --data-dir ~/Athena2-test --smart-folder ~/Athena-Knowledge
python3 Athena.v10.py --data-dir ~/Athena2-test --snapshot-path /absolute/folder
```

Stop the running UI before `--scan-once` or offline `--knowledge-status`; a process lock prevents concurrent index workers. Snapshot mode explicitly retains separate copies; live mode leaves originals in place. Nested connections share physical indexing; disconnecting or pausing a logical scope does not delete original files. Saved chat answers may retain past content.

### Optional direct remote mirrors

Configure your own rclone remote interactively (Drive, OneDrive/SharePoint, SMB, etc., according to the provider and your permissions), then explicitly queue a dedicated authorised remote folder:

```bash
python3 Athena.v10.py --data-dir ~/Athena2-test --connect-remote company:Knowledge
```

Athena maintains a private local mirror via rclone sync, never writes back to the source, and excludes the mirror on failed sync. It refreshes approximately every ten minutes while running. Remote mirrors store copies. They are **not exposed to team tokens**, because external ACLs are not faithfully mirrored. Live provider integration requires the customer's actual configured credentials. Mounted SMB/NFS and externally synced folders work through normal live folder registration.

### Model gateway

Inside Live Knowledge, expand "Ask with a local model gateway" and enter the installed model ID (Ollama, llama.cpp or vLLM). Connect llama.cpp/vLLM to the applicable loopback port. The separate legacy chat workflow uses Ollama. No cloud model receives private RAG evidence automatically. Citation checks are heuristic (IDs, numbers, lexical support), not proof of factual entailment.

### Team gateway prototype

Local owner CLI creates tokens, explicit collection grants, document-path denials, revokes. The app binds to loopback only. Admin API tokens can manage grants; member tokens cannot. Even admins need a grant to retrieve content. The API does not directly expose remote mirrors.

```bash
python3 Athena.v10.py --data-dir ~/Athena2-test --team-create alice
python3 Athena.v10.py --data-dir ~/Athena2-test --team-grant alice COLLECTION_ID
python3 Athena.v10.py --data-dir ~/Athena2-test --team-deny alice /absolute/private/folder
```

Collection IDs are displayed in Live Knowledge. Request `POST http://127.0.0.1:18743/team/search` with `Authorization: Bearer TOKEN`, JSON `{"query":"warranty"}`. Use the actual launcher port if different. `/team/admin` handles admin-only collection listings, grant, revoke, deny. Tokens are random, hashed at rest; audit entries exclude question text. This is an isolated local policy prototype, NOT production SSO, tenant isolation, inherited source ACL synchronisation, TLS or encrypted-at-rest enterprise security. Do not expose this service directly on a network.

## Build and tests

```bash
python3 athena2/build.py
python3 Athena.v10.py --self-test
python3 athena2/benchmark.py
```

Standalone launcher is generated from v9 baseline and the core/connectors/native/test modules. CI checks the Python suite on macOS and Linux and typechecks the Finder helper on macOS. Tests use synthetic documents and mock local models; benchmark is deliberately small and keyword-only. See test and benchmark results. No real Ollama, model quality, target-device performance, Finder installation, direct cloud credential, or complete legacy v8 regression validation was possible in the Linux workspace.

## Remaining production gates

Full advanced layout models (e.g. locally configured Docling), visual multimodal extraction, robust semantic entailment, full GraphRAG (the current lexical entity links are a lightweight expansion mechanism), enterprise-grade distributed vector service/worker scalability, signed/notarized Finder Sync badges, Windows packaging, native direct OAuth and mirrored source ACLs, SSO/OIDC, production multi-tenancy, encrypted databases/backup/restore, cloud inference policy, full security audit and representative real-corpus/competitor benchmarks. No production or comparative performance claim is made.

References: Apple NSServices information-property-list documentation, llama.cpp HTTP server documentation, rclone sync documentation, hnswlib Python examples, Watchdog. All dependencies used optionally are external user-installed packages; no packages or model weights are bundled.
