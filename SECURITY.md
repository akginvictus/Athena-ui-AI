# Security policy

Athena handles personal knowledge. Local-first processing, explicit permission, revocable authenticated device access and no silent cloud fallback are design goals. Neither automated tests nor this policy constitute an independent security audit.

## Supported versions

The current development candidate is v13.4 on `athena-v13-foundation`. Historical releases remain accessible but are not actively maintained. No production security certification or guaranteed response SLA is claimed.

## Report privately

Do not publish exploitable vulnerabilities, secrets, private data, model prompts with personal content, pairing codes, or credentials in a public GitHub issue. If private vulnerability reporting is enabled, use the repository Security tab's private reporting flow. Otherwise obtain a private contact channel from the maintainer before sharing details. For public coordination, disclose only that a security concern exists, without reproduction or sensitive material.

Provide the affected commit, platform, threat scenario and minimal synthetic reproduction. Redact secrets, hostnames, paths and personal data. Do not test against devices or data without authorization.

## Operational precautions

Use trusted model weights and dependency sources; check published checksums. Treat localhost third-party runtimes as separate trust boundaries. Public web search sends an explicitly approved query externally. Optional remote connectivity requires authorized pairing and private network access. Don't expose the gateway to the public Internet. Back up before upgrades and test restoration locally. Voice packs and device services must be checked on the actual device.

See [architecture](docs/ARCHITECTURE.md) and the [candidate release gates](https://github.com/akginvictus/Athena-ui-AI/blob/b911b6a21997058c2dd1885c8ea98159a6dbe826/docs/athena-v13.4-release-gates.md) for known boundaries and pending verification.
