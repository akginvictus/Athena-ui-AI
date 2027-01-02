# Architecture and trust boundaries

Athena is a local-first personal intelligence system. Desktop and Android operate separately; private pairing is optional. This describes the v13.4 candidate, not identical capability support across all engines.

```mermaid
flowchart TD
    U[User input] --> C[Context and authorised evidence]
    M[Local memory and knowledge] --> C
    A[Attachments and source provenance] --> C
    C --> R{Task and model routing}
    R --> D[Deterministic utilities]
    R --> N[Local model adapter]
    R --> K[Council orchestration]
    K --> N
    D --> V[Output / evidence checks]
    N --> V
    V --> O[Answer or verified artifact]
    R -. authorised pairing .-> G[Mac gateway]
    R -. approved public query .-> W[Web search]
```

| Layer | macOS candidate | Android candidate |
| --- | --- | --- |
| UI / application | Python local server, embedded browser UI, legacy desktop launcher | Flutter + Kotlin native bridge |
| Inference | Local Ollama, model-specific capabilities | Embedded llama.cpp CPU; compatible Gemini Nano; optional trusted loopback Ollama / llama.cpp |
| Context | Conversation history, memory and scoped SQLite/FTS knowledge | Local context compiler, local chat/memory/document extracts |
| Connectivity | Optional authenticated private TLS gateway | Pinned private pairing, independently available local routes |
| Voice | Local voice and optional transcription engine | Device offline speech/voice packs, optional TinyASR |
| Testing | Python and browser context regression | Flutter, native/bridge and gateway regressions; physical tests pending |

## Source map

- [Mac engine and UI](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/Athena.v13.4.py)
- [Android Flutter app](https://github.com/akginvictus/Athena-ui-AI/tree/b911b6a21997058c2dd1885c8ea98159a6dbe826/athena-mobile/lib)
- [Android native bridge and runtime](https://github.com/akginvictus/Athena-ui-AI/tree/b911b6a21997058c2dd1885c8ea98159a6dbe826/athena-mobile/native)
- [Private mobile gateway](https://github.com/akginvictus/Athena-ui-AI/tree/b911b6a21997058c2dd1885c8ea98159a6dbe826/athena-mobile/gateway)
- [CI workflows](https://github.com/akginvictus/Athena-ui-AI/tree/b911b6a21997058c2dd1885c8ea98159a6dbe826/.github/workflows)
- [Current acceptance ledger](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.4-release-gates.md)

## Boundaries and limitations

Local models and model providers are distinct from the application. External public search, downloaded models, optional private relay or integrations have their own network and licensing boundaries. Explicit permission is required for data leaving the device. Retrieved content is evidence, not authority to execute actions. Model agreement is not truth; source and artifact verification are separate from synthesis. GPU/NPU performance and hardware availability must be measured, not inferred from a compile. No silent remote fallback or mandatory Mac dependency for supported native phone text inference.

See [SECURITY.md](../SECURITY.md) for responsible disclosure. Future architecture remains guided by [AGENTS.md](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/AGENTS.md).
