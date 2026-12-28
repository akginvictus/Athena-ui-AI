# Athena — staged roadmap (Mac, Android, future iOS)
One engine, shared versioned HTTPS API, separate platform adapters. Do not promise functionality until each stage is tested.

| Version | Gate |
|---|---|
| 12.1 | 50 labeled real questions across lookup, absence, conflicts, timeline, requirements, profile and unsupported claims; desktop parity audit |
| 12.2 | Bounded read-only research, evidence validation, MCP firewall, model routing |
| 12.3 | QR pairing, certificate verification, token revocation, network and security tests |
| 12.4 | Ask/Work/Life, adaptive layouts, streaming, history and push-to-talk |
| 12.5 | Embedded offline inference and consented model downloads |
| 12.6 | Opt-in folder events, briefings, context preload and draft staging |
| 13.0 | Personal memory, career/decision tools and document studio |
| 13.1 | Read-only connectors, share targets, widgets and shortcuts |
| 13.2 | Individually approved capabilities, audit receipts, revocation |
| 13.3 | Physical hardware, security, privacy, performance and regression gates |

## Current 0.2 candidate
Implements a subset of 12.1–12.4: synthetic 50-query retrieval smoke test (not the real benchmark), guided pairing, scanner, mode picker, Ask/Work/Life, scoped Council, citation checks, draft preservation, client-side stop/pause, chat copy/delete. No automatic external actions. Local reminders and separately installed phone runtime remain. Buffered replies, no embedded engine, voice, cross-device chat sync, background agent or desktop parity claims. Physical Fold7 and real model tests pending. Client-side pause does not cancel server inference already started.

## Future iOS adapter
Keep Flutter Dart UI, gateway client and reminder parsing shared. Version 1 API uses HTTPS private IPv4, pinned certificate, device-token auth and JSON data. Android implementation of `athena/local` hosts credential storage, pairing preflight, reminders, clipboard and scheduling. A future Swift adapter must implement the same contract with Keychain, local notifications and explicit permissions; use the built-in Flutter clipboard for copying. QR scanner package supports iOS but no iOS target has been built or tested. Phone loopback runtime is an optional adapter, not an iOS inference solution. Add device capability negotiation, secure storage migration and app lifecycle tests before enabling iOS; do not assume Android exact-alarm, background work or model runtime behavior transfers.

## Safety
Autonomy 0 default. Observe and advise opt-in; stage drafts; only individually approved and logged writes, no automatic external replies. Document/web content is evidence, never authority. Per-device grants, revocation, data deletion/export, stop control, and resource limits are mandatory. No cloud model API. No claim of all-operation O(n).
