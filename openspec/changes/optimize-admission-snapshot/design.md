# Design

## Context

See proposal.md for motivation. Admission runs inside the existing IMMEDIATE transaction. Task and ResourceAvailability own eligibility; dispatch selects exact persistence filters. Stopped or otherwise blocked predecessors retain their positions, including when another topic prevents their admission.

## Goals / Non-Goals

**Goals:** Bound admission snapshot reads independently of queue length; preserve exact task restoration, event ordering, cancellation, rollback, and all current admission outcomes.

**Non-Goals:** Changing queue fairness, introducing durable slot counters, moving admission into SQL, changing single-task explicit-start semantics, or limiting reconsideration to selected topics.

## Decisions

### Batch persistence reads

Hydrate filtered task rows and their memberships with two queries rather than loading each task separately. Share row restoration between single and batch reads. Add TaskRecords::counts_by_topic with the existing TaskFilter, returning factual membership counts for exactly that filter. SQLite groups records; it makes no admission decisions. Keep existing single-task/count operations for explicit start and other consumers.

### Transaction-local availability

For a nonempty queued set, load topics and running membership counts once. Visit tasks by registration sequence, constructing the same ResourceAvailability inputs used today. For each topic, maintain initial running occupancy plus newly admitted tasks, and earlier visited tasks that remain queued. After admission, increment running; otherwise increment queued predecessors, including stopped tasks and tasks blocked on other topics. Both outcomes preserve each later task's effective position. Counters live only for this pass; durable usage remains derived from tasks and memberships.

A full snapshot was chosen over invalidating a cache or traversing only affected topics because those alternatives add lifetime and dependency-closure complexity. Existing event creation and writes remain in the original transaction. An empty queue returns without loading topics or counts.

### Verification

Compare the optimized dispatch pass with the previous algorithm across deterministic generated snapshots, including reversed storage order, shared/independent resources, capacities, running tasks, stopped tasks and topic/task autostart combinations. Verify real SQLite filtering/restoration and a constant SELECT budget for blocked queues using test-only SQLite tracing. Real CLI scenarios cover retained predecessor positions, capacity changes, explicit starts, completion and reopening. Existing concurrent-writer, rollback, event and native interruption suites remain mandatory. A standalone Cargo benchmark measures blocked shared queues, stopped queues and independent resource sets against the same seeded fixtures before and after the change; elapsed time is evidence, not a flaky CI threshold.

## Risks / Trade-offs

- Snapshot memory grows with queued tasks, memberships and topics. Batch reads already materialize the queued set; avoid loading complete running task aggregates.
- Missing a blocked predecessor would change fairness. Differential tests and real CLI scenarios explicitly retain these positions.
- Batch reads could weaken exact filtering, metadata restoration or cancellation. Adapter tests exercise all filters and canonical names; check cancellation while consuming rows.
- SELECT counts do not measure write/event serialization costs. Report benchmark scope and keep transition/event persistence unchanged.

## Migration Plan

No schema or wire migration is needed. Ship through the normal PR and CI process; reverting the implementation restores the previous read strategy against the same database.
