# Design

## Context

The host permits one unacknowledged delivery per consumer. Timer acknowledgements can remove and replace the same overdue timer when managed completion is still blocked. Queue snapshots contain separate metadata for an unbounded number of topics, so valid messages can exceed the 16 MiB physical line limit.

## Goals / Non-Goals

Preserve full immutable snapshots, acknowledgement identity, event ordering and completion barriers. Keep plugin output, diagnostics and physical host lines bounded. This change does not impose a new queue metadata limit or change persisted deadlines, storage schemas, package versions or release state.

## Decisions

### Rotate due timers within each live session

Remember the last delivered `(deadline, id)` and select the next due timer in the existing domain ordering, wrapping when necessary. Updating a timer with the same deadline cannot monopolize a live session. Recovery starts a new traversal without rewriting any persisted deadline. Moving deadlines into the future would change policy and incorrectly extend expiry.

### Chunk complete host messages in protocol 3

Small messages retain their existing JSON representation. Larger serialized host messages become consecutive `chunk` lines with byte offset, total logical byte length and a UTF-8 JSON text segment. Each line stays below 16 MiB; segments end on UTF-8 boundaries. A shared wire reader validates contiguous offsets and a stable total, rejects interruption, truncation and nested chunks, then decodes exactly one logical host frame. Acknowledgement remains attached to the complete logical delivery. Reconnection retransmits from the first chunk with the original delivery ID.

The process adapter writes each queued logical message's physical lines in order on its existing asynchronous writer. Chunk sequences cannot interleave with cancellation/results. Incoming plugin frames retain the existing limit. The host loads only the next event snapshot rather than a batch of 32, limiting outstanding large snapshots per consumer. Memory for a logical snapshot scales with its actual size, as queue query responses already do; no total-length preallocation is performed from an announced chunk length.

Use protocol 3 because a version-2 consumer cannot safely acknowledge an unknown chunk sequence. Bundled shell/timeout consumers, the native test fixture and Python observer adopt the shared reassembly contract. Increasing a fixed frame limit cannot handle arbitrary valid topic counts; omitting metadata would change timeout/shell snapshot semantics.

Native queue fixtures install the exact Cargo-built shell/timeout binaries into
their isolated homes before starting an owner. Packaged payloads left in a build
directory must not replace the selected test profile or its integration hooks.
Distribution/install tests retain their separate real installer boundaries.

## Risks / Trade-offs

- External plugin compatibility changes → reject old handshakes visibly and document the exact chunk format and upgrade path.
- Partial delivery after a crash → persist no cursor advance until the complete event is acknowledged; test replay and subsequent delivery through a real executable.
- Large snapshots take longer to serialize and transfer → retain asynchronous bounded channels, one pending delivery and existing response deadlines; keep physical limits and test Unicode/escaping and malformed chunks.
- Fair scheduling must retain managed barriers → exercise a permanently uncertain worker alongside independent expired tasks and verify ownership remains held only for blocked work.

## Migration Plan

Update plugin consumers together with the host. Protocol mismatch is explicit; database state, timers and pending events remain compatible. No release or version bump is part of this change.
