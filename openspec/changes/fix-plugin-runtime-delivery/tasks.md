# Tasks

## 1. Fair timer delivery

- [x] 1.1 Rotate due timers without altering durable deadlines; add and run a native timeout regression proving independent expiry while uncertain managed work retains all blocked ownership, and document fairness.

## 2. Complete bounded host delivery

- [x] 2.1 Implement protocol-3 host-message chunking and shared validated reassembly; run codec coverage for physical bounds, Unicode/escaping, invalid sequences and truncated input, and document framing and compatibility.
- [x] 2.2 Adopt chunking in the host/process boundary, bundled plugins and native fixture; add and run real daemon/executable regressions for snapshots over 16 MiB, full content, replay, subsequent events and bundled consumers.
- [x] 2.3 Update the observer example and current catalog/schema/status documentation; run the documented plugin examples and environment/restart checks and validate OpenSpec.

## 3. Integrated verification

- [x] 3.1 Run every mandatory local repository check without weakening validation and record exact outcomes.
- [ ] 3.2 Open a focused PR and verify current-head native integration, interruption, distribution and desktop CI on Linux/macOS/Windows; preserve package versions and publish no release.

## Workflow follow-up

- Synchronize verified spec deltas only after the required checks pass; archive after review and merge.
- Do not merge or publish a release without a separate user instruction.
