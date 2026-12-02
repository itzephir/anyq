# Tasks

## 1. Batched persistence

- [x] 1.1 Add a reproducible Cargo admission benchmark and record the original implementation's results on shared, stopped and independent queues.
- [x] 1.2 Batch task hydration and exact filtered per-topic counts; verify real SQLite filters, canonical names, metadata and cancellation with adapter tests.

## 2. Admission snapshot

- [x] 2.1 Use transaction-local availability in the admission pass; verify equivalence with the previous algorithm across generated snapshots and document the architecture and benchmark results.
- [x] 2.2 Add constant SELECT-budget regression checks and real CLI coverage for blocked/stopped predecessors, capacities, explicit start, completion and restart; verify focused suites.

## 3. Integration verification

- [x] 3.1 Pass all required local formatting, lint, workspace, architecture, OpenSpec and native interruption checks, and review the final diff.
- [ ] 3.2 Open the PR and verify the applicable Linux, macOS and Windows integration checks against its current head.
