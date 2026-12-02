# Proposal

## Why

Every admission pass reloads individual queued tasks and repeatedly counts running tasks and queued predecessors for each membership while holding the write transaction. Large or blocked queues therefore delay unrelated writers even when the pass admits no tasks.

## What Changes

- Batch-hydrate tasks and memberships for exact persistence filters.
- Obtain running membership counts in one grouped read and maintain transaction-local availability while visiting queued tasks in registration order.
- Preserve domain-owned admission, stopped predecessors, autostart precedence, atomic transitions, event snapshots, cancellation, and rollback.
- Add differential domain-policy coverage, SQLite query-count regression checks, real CLI scenarios, and a reproducible admission benchmark.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. This is a behavior-preserving persistence and admission optimization; `skip_specs: true` leaves baseline requirements unchanged.

## Impact

Queue dispatch persistence ports, the SQLite adapter, architecture documentation, and queue tests/benchmark tooling. No database migration, public protocol change, runtime dependency, or graphical-interface change is required.
