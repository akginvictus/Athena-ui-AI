# Changelog

Changes below refer to development candidates; a production release is not implied. Exact tested commits and GitHub Actions results are linked from [release instructions](docs/RELEASES.md).

## v13.4 — active candidate (2 January 2027)

- Embedded native CPU llama.cpp route on Android, optional external runtimes, interchangeable local providers, and inference timing/diagnostics.
- Whole accepted gateway turns preserved; explicit partial/omitted output labels; improved Talk controls and offline UK voice selection/playback failure handling.
- Current-version retrieval benchmark: 53/53 synthetic checks, including scope isolation and deletion. Private Golden Dataset semantic evaluation is pending.
- Interrupted mobile requests saved before inference; actual partial text checkpointed on backgrounding, failed/cancelled turns kept separately from inference and recall. No automatic replay.
- Restore compatibility for current numeric inference metadata; unknown fields fail validation.
- Latest Android APK compilation and context regression completed successfully at [`b911b6a21997`](https://github.com/akginvictus/Athena-ui-AI/commit/b911b6a21997058c2dd1885c8ea98159a6dbe826). Actual hardware latency, voice identity, semantic accuracy and real-day workflows require owner acceptance.

## Historical

- [v13.4 runtime foundation](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.4-runtime.md)
- [v13.3 production foundation](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.3-foundation.md)
- [v13.2 Council](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.2-council.md)
- [v13.1 Council](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.1-council.md)
- [v12.4 and older](README.legacy.md)
