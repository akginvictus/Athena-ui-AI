# Athena v13.2 release candidate

Incremental v13.1 successor; standalone Python desktop and Flutter mobile retain existing individual-model routes. Council uses shared permitted history, personal context and evidence, independent drafts and one bounded synthesis. Eligible local vision models receive actual image bytes; text-only models reject visual requests before transmission. Mobile currently passes one image per Council request; desktop accepts at most four. The extra independent review receives the original packet and complete candidate, checks source IDs and literal quotes plus cited numbers, and retains labelled independent drafts if synthesis or verification fails. This is model-assisted verification, not a proof of semantic entailment. No new cloud route is introduced.

## Gates

- Desktop: `python3 Athena.v13.2.py --self-test`
- Embedded browser: `python3 athena12/test_mac_context.py Athena.v13.2.py`
- Gateway: `python3 athena-mobile/gateway/test_gateway.py -v`
- Retrieval: `python3 athena-mobile/gateway/benchmark.py`
- Weighted benchmark contracts: `python3 athena12/intelligence_benchmark.py --self-test`
- Android: existing Flutter tests and native unit gate before APK packaging in Actions.

The 20 synthetic benchmark fixtures cover all ten requested weighted categories. To compare actual answers on the Mac, run `python3 athena12/intelligence_benchmark.py --models MODEL1 MODEL2` from the repository with two locally installed Ollama models. Scores compare Council synthesis with the independent drafts from the same execution; no extra duplicate model calls. Results are pattern-checked synthetic tasks, not human-rated intelligence or proof of Council superiority. No actual model score or physical-device performance is claimed.

The Mac installer verifies pinned file checksums and runs self-tests before replacing native app resources, backs up the app, preserves user data and restores resources if signing fails. Android APK is debug-signed; do not uninstall the previous app to resolve a signature conflict without backing up data.

Physical Fold7 (Nano availability, real image reasoning, folds, restart, cancellation) and Mac (Ollama inference, UI, native install, existing data) gates remain required before production promotion. Existing stable main is unchanged.
