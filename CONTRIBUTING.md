# Contributing to Athena

Athena is a personal, noncommercial, local-first intelligence project. Feedback, reproducible bug reports, documentation suggestions and architecture discussion are welcome. Contributions to Athena's original code are licensed under [Apache-2.0](LICENSE). Submit only material you are authorised to contribute under those terms; preserve third-party notices and disclose new dependencies or assets.

## Reporting issues

Use the GitHub issue templates. Provide exact version/commit, Android or macOS version, model/runtime and quantization (if applicable), reproduction steps, expected and actual output, and a **synthetic** input. For latency distinguish cold load, prefill, first visible token, generation and total duration. No personal conversations, files, tokens, pairing QR codes or private datasets in public reports. Report security issues as described in [SECURITY.md](SECURITY.md).

## Development

- The default branch preserves the established release; [athena-v13-foundation](https://github.com/akginvictus/Athena-ui-AI/tree/athena-v13-foundation) holds the current candidate.
- Read [AGENTS.md](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/AGENTS.md). Keep changes incremental, modular and backward-compatible. Do not add a dependency, provider or architecture unless justified by measurable value.
- Reproduce failures using synthetic fixtures, then add a small targeted patch and regression test. Preserve the existing known-good behavior and data. Avoid private test data and real credentials.
- Before a proposed contribution, run the relevant checks in the candidate checkout:

```bash
python3 Athena.v13.4.py --self-test
ATHENA_TEST_FILE=Athena.v13.4.py python3 athena12/test_document_execution.py
python3 athena12/test_mac_context.py Athena.v13.4.py
python3 athena12/intelligence_benchmark.py --self-test
python3 athena12/device_latency_gate.py --self-test
python3 athena12/test_runtime_foundation.py
python3 athena-mobile/gateway/test_gateway.py -v
python3 athena-mobile/gateway/benchmark.py
(cd athena-mobile && flutter pub get && flutter test --concurrency=1)
```

For document tests use the pinned document requirements in an isolated virtual environment. Flutter 3.32.8 is the CI baseline; the Android build uses the repository build script and pinned native runtime dependencies. See the [CI workflows](https://github.com/akginvictus/Athena-ui-AI/tree/b911b6a21997058c2dd1885c8ea98159a6dbe826/.github/workflows).

## Acceptance

Include requirement IDs, test results, assumptions and rollback risks. Separate automated regression tests, synthetic retrieval fixtures, model-backed tests and actual hardware validation. No P0 release gate may be declared complete without corresponding evidence. Never publish private data in CI logs, screenshots or attachments.
