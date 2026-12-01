# Verification

## Local checks

The complete required Rust checks passed, including warnings-denied Clippy,
workspace tests, the 35 native Ctrl+C cases, Rust structure and Cargo graph
checks. Python lint/format, strict OpenSpec validation and diff checks passed.
Logs: /tmp/anyq-native-final-rust-checks.log and /tmp/anyq-native-inset-spec.log.

Real-process helper acceptance covers accepted snapshots, external CLI changes,
source invalidation, persisted preferences, malformed/oversized framing and owner
survival. A native macOS 27 smoke run verified a real daemon, narrow layout,
details, settings and Russian/dark preferences. Installed bundle signature,
compiled adaptive palettes and all queue rows/owner identity were checked around
local replacement. The compact one-topic window reports 320 by 172 points.

## Native UI and reviewed images

The SwiftUI job in [run 46645900540](https://github.com/itzephir/anyq/actions/runs/46645900540)
passed real OS-input and file-picker acceptance plus 14 deterministic native
visual states from 54cbd73. The explicit generation artifacts were hash-verified,
visually reviewed and committed; source, comparison and digest are recorded with
the PNGs. The ARM64 production package passed two install/remove/reinstall cycles
with a retained owner and unchanged queue data.

The Intel host exposed a stale menu-bar accessibility frame: it reported x=1889
while the displayed icon was near x=1676. The native input adapter now validates
coordinates through a global native accessibility hit test, preserving real
first-click acceptance instead of clicking a stale position. The three native jobs in [run 46653242087](https://github.com/itzephir/anyq/actions/runs/46653242087)
passed from 76a9624: reviewed screenshot verification and production ARM64/Intel
install/remove/reinstall, including actual popup placement. No exception or
skipped platform is accepted. Final aggregate checks after the startup/login
repair additions remain pending.

Additional native cases verify distinct UTF-8 topic identities and helper
failure/reconnection without releasing ownership. Final current-head results
must be recorded before marking the remaining tasks complete.

The three native jobs in [run 46656291340](https://github.com/itzephir/anyq/actions/runs/46656291340)
passed from e53bc89, including both production architectures, default-owner
startup with a panel override, malformed-login repair, helper reconnection and
exact UTF-8 topic identities. All 15 visual states matched two clean launches;
the new settings-error PNG was reviewed and the original 14 still matched.
The final normal CI run must verify the newly committed PNG and aggregate gate.

## Final acceptance

[Run 46657776535](https://github.com/itzephir/anyq/actions/runs/46657776535)
passed the required **CI passed** gate on `bbdacb3`. Every required category
succeeded: Rust build/integration and native Ctrl+C on Linux/macOS/Windows,
architecture/lint, all desktop UI/shell/package profiles, CLI distributions,
website/browser verification, and the SwiftUI native category. All 15 native
PNGs passed verify mode without rewriting the baseline. Both production macOS
architectures passed popup placement and two install/remove/reinstall cycles.

The final production bundle was built and installed locally from the same
functional source. Its strict signature, absence of the test driver and both
compiled icon palettes were verified. Installed executable/catalog hashes
matched the build; the daemon identity and every topics/tasks/task_topics row
matched before and after replacement. A rollback bundle remains under
~/.anyq/backups/anyq-before-native-20261201T143426.app.

PR #28 remains separate and stacked on #27. No merge was performed. The final
tracking/evidence update changes documentation only; its automatic CI rerun
must complete before a later merge under the repository's protection rules.
