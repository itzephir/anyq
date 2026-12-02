# Admission performance

Run the standalone SQLite/interactor benchmark with:

```bash
cargo bench --locked -p anyq-queue-sqlite --bench admission
```

Each sample performs an unchanged capacity update through the real interactor and
SQLite transaction. An isolated fixture is seeded before timing, one pass warms
the connection, and the reported value is the median of five further passes.
Shared queues have two topics held by one running task; stopped queues have the
same two topics and stopped queued tasks; independent queues have one occupied
topic per queued task. No sample admits tasks, so event serialization and changed
task writes are outside this comparison. Normal WAL and synchronous settings are
retained. Timing is diagnostic evidence, not a CI pass/fail threshold.

The original implementation at base `43b233d` and the snapshot implementation,
measured locally on the same macOS ARM64 host with the optimized Cargo bench
profile:

| Scenario | Queued tasks | Original median (ms) | Snapshot median (ms) |
| --- | ---: | ---: | ---: |
| Shared | 100 | 5.938 | 0.222 |
| Shared | 500 | 59.308 | 0.815 |
| Shared | 1000 | 215.643 | 1.210 |
| Stopped | 100 | 4.009 | 0.146 |
| Stopped | 500 | 59.200 | 0.483 |
| Stopped | 1000 | 215.833 | 0.902 |
| Independent | 100 | 3.741 | 0.222 |
| Independent | 500 | 67.728 | 0.965 |
| Independent | 1000 | 267.812 | 1.858 |

The benchmark fixture uses the same source and data for both implementations.
Real SQLite tracing tests separately enforce a bounded SELECT count so performance
regressions are detected without relying on host speed.

An unchanged capacity update with a nonempty blocked queue uses six SELECTs:
two for capacity validation and four for admission (task rows, memberships,
running membership counts and topics). This is independent of queued task count.
Successful admissions additionally write task state and event snapshots; their
cost remains proportional to the admitted work. The snapshot uses ordered maps,
so processing also includes map lookup and task sorting costs.
