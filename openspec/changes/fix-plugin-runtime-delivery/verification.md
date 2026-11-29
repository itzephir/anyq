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
- Large-snapshot fixtures link an explicitly stopped task before populating topic
  metadata, then observe its real explicit admission. This preserves the complete
  over-16-MiB running snapshot without writing a growing metadata snapshot for
  each setup link or extending process deadlines.

## Remote verification

Implementation commit `046cb84e7769fe2e1f58d06598d300251c9d894d` passed the required
`CI passed` gate in [CI run 46317224410](https://github.com/itzephir/anyq/actions/runs/46317224410).
The run verified Linux/macOS/Windows integration and native Ctrl+C, all five CLI
distribution targets, desktop packages on Linux/macOS ARM64/macOS Intel/Windows,
native shell hosts including X11/Wayland, native screenshot comparisons on all
three operating systems, and cross-target/universal plugin handshakes. Existing
PNG goldens passed without changes. Baseline specifications were synchronized
only after these checks passed.

The follow-up spec synchronization changes documentation only. Current checks
for subsequent commits are linked from [PR #25](https://github.com/itzephir/anyq/pull/25).
Package versions are unchanged; no release is part of this change.
