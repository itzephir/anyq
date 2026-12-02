# Verification

## Physical status-item presses across popover activation

The previous input fixture explicitly labeled the second press as click count
two. That missed activation resetting AppKit's count and the transient popover
consuming the next mouse-down. Native input now posts two timed press/release
pairs with both counts set to one. Acceptance requires a synchronous main-window
request with raw count one, with the compact panel initially open and closed in
all four main-window states. Production packages exercise the same input without
test hooks and with normal popover animation.

Both native delivery paths now share timestamp/position recognition on mouse-down;
explicit popover closing bypasses automatic-close delegation. Separate presses,
Escape, right-menu tracking and background ordering retain negative coverage.
Recognition is capped at 200 ms, respecting a shorter system preference. Native
negative coverage posts a 260 ms open/close pair and rejects main-window or Dock
restoration; production packages cover it without test hooks or disabled animation.

All three native jobs passed in
[run 46845101453](https://github.com/itzephir/anyq/actions/runs/46845101453)
on `f0a5826`. Eight combinations of main-window state and initial compact
visibility passed the raw-count-one fast pair, deliberate 260 ms open/close pair,
subsequent single click, Escape and right-menu assertions. All 23 tracked PNGs
passed independent clean renders under the unchanged comparison; no golden files
were replaced. Both production architectures passed normal-animation lifecycle,
background ordering and owner/queue preservation through two installation cycles.

The signed production bundle from `978d003` is installed at /Applications/anyq.app;
`f0a5826` only strengthens production fixture timing. Signature, both icon palettes,
installed hashes, daemon identity and every task/topic row were verified around
replacement. The rollback copy is
~/.anyq/backups/anyq-before-native-20261202T094916.app.

Required local Rust, interruption, architecture, Python, OpenSpec and Swift checks
passed. The same ordinary CI run passed the required **CI passed** gate on
`f0a5826` without retries, covering every required cross-platform category.
This final task/evidence edit changes documentation only; branch protection still
requires its automatic CI rerun before a later merge.

## Immediate status gestures and menu-bar-only dismissal

All three native jobs passed in
[run 46777689349](https://github.com/itzephir/anyq/actions/runs/46777689349)
from `0deba70`. Real status-item double clicks requested the main window directly
inside the second-click handler. Separate single clicks, Escape and right-menu
interaction preserved main-window visibility, minimization and native ordering
with the main closed, menu-bar-only, minimized and behind another owned app.
Negative assertions span two system double-click intervals and inspect the
WindowServer order, not only the main-window presentation counter.

Command-Q switched to accessory activation policy while the client, helper,
menu-bar icon, daemon and task ownership survived. Explicit main opening restored
regular Dock policy. Both production architectures passed this lifecycle and
background compact dismissal through real status clicks and Escape during two
installation cycles. AppKit's consumed mouse-down is handled by the close
delegate; context-menu focus transfers happen after native menu tracking ends.

All 23 visual states passed two independent native captures under the unchanged
comparison. Four new reviewed PNGs cover double-click opening and native context
menus; the original 19 files match without replacement. Generation and artifact
integrity evidence are recorded in tests/native-macos/goldens/README.md.
The signed bundle is installed at /Applications/anyq.app. Both icon palettes,
installed hashes, daemon identity and every task/topic row were preserved;
the rollback copy is ~/.anyq/backups/anyq-before-native-20261202T012202.app.

Required local Rust, interruption, architecture, Python, OpenSpec and Swift
production/test checks passed. Ordinary
[CI run 46778673979](https://github.com/itzephir/anyq/actions/runs/46778673979)
passed the required **CI passed** gate on `c8e1f16`, verifying all 23 tracked PNGs,
both production architectures and every required cross-platform category without
retries. This final task/evidence edit changes documentation only; branch
protection still requires its automatic CI rerun before a later merge.

## Command-Q and explicit compact Quit

[Run 46761162038](https://github.com/itzephir/anyq/actions/runs/46761162038)
passed all three native jobs from `c742f05`. Real OS Command-Q closed the main
window while native process inspection still reported a regular Dock application;
its observation helper, daemon identity and queue remained unchanged. A subsequent
left click opened the compact panel. Its new localized power button exited the
graphical process with status zero while the same daemon and task rows survived.
ARM64 and Intel production packages passed the same dismissal and explicit-exit
paths through two installation cycles. The file-picker harness now observes
focused native text input and the complete pasted path before pressing Return.

All 19 states passed two independent native captures under the existing visual
comparison. Six reviewed compact PNGs replace their previous footer, with no
changes to the other baseline states or comparison settings. Generation evidence
and artifact digest are recorded in tests/native-macos/goldens/README.md.
The signed production app is installed at /Applications/anyq.app; executable and
catalog hashes match the build, both native icon palettes pass, and the original
daemon identity and every task/topic row were preserved. The rollback copy is
~/.anyq/backups/anyq-before-native-20261201T233121.app.

All required local checks passed, including warnings-denied Swift production/test
builds, workspace Clippy/tests, all 35 Ctrl+C cases, architecture, Python lint,
strict OpenSpec and diff checks. Ordinary [CI run 46762496526](https://github.com/itzephir/anyq/actions/runs/46762496526)
passed the required **CI passed** gate on `7d90cbd`, verifying the tracked PNGs and
every required cross-platform category. The unchanged GNOME fixture passed on
one focused retry after its second initial window resize lagged behind the
requested viewport; no code or comparison settings were changed for that retry.
This final task/evidence edit changes documentation only; branch protection still
requires its automatic CI rerun before a later merge.

## Native design and interaction

The native UI job in [run 46755055370](https://github.com/itzephir/anyq/actions/runs/46755055370)
passed verify mode from `36961b5`: real OS search/selection, details, stable geometry, narrow
navigation, file selection and Save, malformed-login repair, stale recovery,
helper reconnection and distinct UTF-8 topic identities. The actual compact
interaction checks passed with the main window closed, minimized and behind
another application's independently owned window. Topic clicks, unassigned Return
and refresh preserved those states and ordering; only Open window restored and
raised the main window. Escape, click-away and the separate right-click menu
also passed, including returning to the popover after dismissing that menu.
The click-away target is another owned application window, and the runner waits
for completed focus transitions. File selection confirms the ready native button
through Accessibility plus a real hit test, rather than relying on a second
Return during the Go To sheet transition.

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

## Final acceptance

[Run 46755055370](https://github.com/itzephir/anyq/actions/runs/46755055370)
passed the required **CI passed** gate on `36961b5`. Every required category
succeeded: Rust build/integration and all 35 native Ctrl+C cases on
Linux/macOS/Windows, architecture/lint, all desktop UI/shell/package profiles,
CLI distributions, website/browser verification, and the native SwiftUI category.
All 19 committed native PNGs passed independent verify without modifying goldens.
Both native production architectures passed popup placement and two
install/remove/reinstall cycles with the same retained owner and queue rows.

Slow EC2 regional Ubuntu downloads delayed the earlier Linux prerequisites.
The shared CI preparation now uses Ubuntu's primary HTTPS archive for those
sources, preserving suites, signing and dependency sets. The real Linux package,
GNOME Wayland and screenshot scenarios passed with this preparation. No test,
comparison threshold, platform or required category was disabled.

PR #28 remains separate and stacked on #27. No merge or release was performed.
The final tracking/proposal/design update changes documentation only; its
normal automatic CI rerun must satisfy branch protection before a later merge.
