# Verification

## Native design and interaction

The native UI job in [run 46741454375](https://github.com/itzephir/anyq/actions/runs/46741454375)
passed from `c68c340`: real OS search/selection, details, stable geometry, narrow
navigation, file selection and Save, malformed-login repair, stale recovery,
helper reconnection and distinct UTF-8 topic identities. The actual compact
interaction checks passed with the main window closed, minimized and behind
another application's independently owned window. Topic clicks, unassigned Return
and refresh preserved those states and ordering; only Open window restored and
raised the main window. Escape, click-away and the separate right-click menu
also passed, including returning to the popover after dismissing that menu.

All 19 visual states matched independent clean launches with zero raw pixel
differences. The artifact digest was verified and every state was reviewed;
the PNGs and generation evidence are recorded in tests/native-macos/goldens.
The comparison threshold, zero changed-pixel allowance, native scale and
four-point frame inset remain unchanged. No masks or resampling were introduced.
The compact one-topic window measures 320 by 203 points. Its native SwiftUI
layout preserves the existing anyq palettes, typography, sidebar, capacity bars,
summary cards, task table, details and settings hierarchy.

## Local checks and installation

Warnings-denied Swift production/test builds passed. All required local Rust
checks passed: Rustfmt, Clippy, workspace tests, all 35 native Ctrl+C cases,
Rust structure and Cargo architecture checks. Python lint/format, strict
OpenSpec validation and diff checks passed. No queue or shared-runtime Rust
behavior changed in the design correction.

The final production bundle was installed at /Applications/anyq.app. Strict
signature, absence of the test driver and both compiled icon palettes were
verified. Installed executable/catalog hashes matched the build, and the daemon
identity plus every topics/tasks/task_topics row matched before and after
replacement. The rollback bundle is
~/.anyq/backups/anyq-before-native-20261201T214836.app.

## Aggregate acceptance

The earlier native client passed the required aggregate gate in
[run 46657776535](https://github.com/itzephir/anyq/actions/runs/46657776535),
including shared behavior and native Ctrl+C on all three platforms. The design
correction requires a new normal CI run verifying the newly reviewed 19 PNGs
and all existing categories before final acceptance. Current generation is
explicit and cannot satisfy the aggregate while ordinary categories are skipped.
PR #28 remains separate and stacked on #27; no merge was performed.
