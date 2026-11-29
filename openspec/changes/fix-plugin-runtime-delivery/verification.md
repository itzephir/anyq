# Verification

## Local macOS checks

| Check | Result |
| --- | --- |
| `cargo fmt --all --check` | Passed |
| `cargo clippy --workspace --all-targets --all-features --locked -- -D warnings` | Passed |
| `cargo test --workspace --locked` | 257 passed |
| `cargo test --locked -p anyq --test workflow --features integration-test-hooks` | 121 passed |
| `cargo test --locked -p anyq --test interruptions --features integration-test-hooks` | 35 passed |
| `cargo run --locked -p anyq-architecture-lint` | Passed |
| `python tooling/check_architecture.py` | Passed, including negative fixtures |
| `python -m ruff check .` | Passed |
| `python -m ruff format --check .` | Passed |
| `npm run spec:check` | 24 specs/changes passed |
| `git diff --check` | Passed |
| `python -m unittest discover -s tooling -p observer_protocol_test.py` | 2 passed, including native large delivery and restart |
| `python tooling/test_plugin_environment.py --cli target/debug/anyq` | 2 native environment/restart scenarios passed |
| `python examples/plugins.py`, `python examples/timeout.py`, `python examples/shell.py` | Passed |

Python checks used Python 3.12 with the pinned development dependencies in an
isolated environment. Native process/IPC checks ran outside the filesystem sandbox.
The updated desktop packaging handshake also passed against both native plugin
executables; full cross-target/universal packaging remains part of CI.

## Regression evidence

- Before the scheduling fix, `blocked_earliest_timer_does_not_starve_independent_overdue_tasks`
  failed while waiting for the independent task to complete. The fixed test also
  verifies that uncertain managed work retains its original deadline and every slot.
- A real executable receives and replays a snapshot containing 18 topic metadata
  objects larger than 16 MiB in total. Both deliveries have identical full content
  and identity despite a later topic edit; a subsequent event is acknowledged.
- Bundled shell and timeout process a snapshot of the same size through real
  managed execution, stopped-work confirmation and timeout completion.
- Wire tests cover UTF-8 boundaries, escaped JSON, physical line limits,
  inconsistent/overlapping chunks, overruns, interruption, truncation and nesting.
- Plugin test homes contain the exact Cargo-built first-party executables, so
  old packaged resources cannot replace the selected protocol or test-hook profile.

## Remote verification

Current-head Linux/macOS/Windows CI, distribution, desktop packaging and native
screenshot verification are pending. Baseline spec synchronization waits for these
checks. Package versions are unchanged; no release is part of this change.
