# Native macOS client

The macOS application uses SwiftUI views hosted in AppKit windows and an
NSPopover anchored to NSStatusItem. Left-click toggles the summary; a native
double click opens the main window directly on the second press without a
gesture-delay timer. The button and automatic popover close delegate share
mouse-down handling, using the shorter of 200 milliseconds and the system
double-click interval, with a four-point movement tolerance. This survives activation resetting the
native click count and the transient popover consuming the second press.
Right-click
or Control-click presents a native context menu. The menu is presented explicitly
and is never assigned permanently to the status item, including on macOS 27.
Escape and clicking outside dismiss the transient popover. Closing the main
window leaves the menu-bar icon available; Dock activation restores the window.
Command-Q closes the interface windows and removes the application from the Dock,
keeping its menu-bar popover, observation helper and daemon running. Explicit
main-window opening restores Dock presence. The compact footer's
power button offers explicit localized Quit. Explicit Quit in the compact panel,
application menu or context menu terminates the graphical client and its
observation helper, preserving the daemon and task ownership.

The interface preserves the existing anyq panel design and approved personal
product foundation: IBM Plex Sans and Mono, exact semantic colors in both themes,
the recessed branded topic sidebar with usage bars, bordered summary cards,
task table, separate details card, restrained selection and EN/RU.
It adapts navigation to narrow windows and uses system controls, menus, focus,
file selection and text selection. It offers the same observation-only controls
as the other desktop clients. The canonical SVG and adaptive application icon
come from branding/; fonts and their licenses remain in apps/desktop/ui/assets.

The main window draws its opaque panel backgrounds under the transparent
AppKit title bar. The sidebar divider reaches the top in the wide layout.
In narrow windows the navigation background spans the full width. The window
keeps its name for system menus while hiding the centered title and separator.
SwiftUI keeps interactive content below the standard window buttons.

`PanelStyle` owns the native equivalents of the tokens in
`apps/desktop/ui/panel.css`. Shared button, field, row and status styles avoid
default blue List selections or grouped Form chrome replacing the product design.
Native scrollers reserve a fixed ten-point gutter with or without overflow;
AppKit cannot change document width when its preferred scroller style changes.
Compact topic rows are informational. The explicit Open window button or a
status-item double click opens the main window; compact activation, row clicks,
refresh and unassigned Return
leave closed, minimized or background main windows in place. Native acceptance
checks window ordering against another independently owned application window.
Closing the compact panel through its status item or Escape returns focus to the
previous application. The close delegate handles mouse-down directly because
AppKit may consume that click without sending a button action. A context menu
keeps the compact panel as its key parent until tracking ends, then closes it
and returns focus unless an explicit window action was chosen.

## Boundaries

`features/desktop/impl/runtime` owns the existing framework-independent polling,
source generations, accepted snapshots, deadlines and preference persistence
orchestration. Both desktop composition roots inject the same typed contracts.
The Swift client never opens SQLite, parses CLI output or implements admission.

The bundled `anyq-panel-service` is an explicit composition root. It connects to
the existing daemon and projects the accepted runtime state over private stdio.
It also supports the existing hidden daemon start/run modes so its retained,
hash-verified owner copy survives application replacement. It provisions missing
bundled shell/timeout plugins without enabling them. Preferences continue to live
in ~/.anyq/panel.toml. Launch-at-login controls the default Rust daemon through
the existing native registration contracts, independently of Save/Cancel.

The helper input is UTF-8 JSONL, limited to 65,536 bytes including newline. The
outer request has numeric `id` and a `request` object with an `action` tag:
`get_state`, `refresh`, `set_visible` (visible), `save_preferences` (preferences),
`get_autolaunch`, or `set_autolaunch` (enabled). Replies carry the matching id
and either value or error. Accepted snapshots are published as
`{"event":"state","value":...}`. Invalid JSON produces protocol_error; oversized
or unterminated input terminates the helper. This transport router is an outer
adapter; all business operations retain separate typed Rust contracts.
Swift bounds incoming frames to 128 MiB, serializes outgoing writes and updates
UI state on the main actor. Helper failure marks retained state stale and offers
reconnection; new helper sessions reset local generation tracking. EOF stops the
helper's own observation worker without stopping an owner.

## Build

Requires macOS 14 or later at runtime, Rust from the workspace lockfile and an
Xcode 26+ build host for the adaptive Icon Composer catalog. There are no
third-party Swift package dependencies or webview dependencies.

```sh
python3 tooling/build_macos.py
open target/native-macos/anyq.app
```

The script builds Swift and the Rust helper/plugins, assembles the app, compiles
the canonical adaptive icon, signs every executable and the bundle with an
ad-hoc identity, verifies the seal and validates both native icon palettes.
Review bundles have no publisher signature or notarization. Linux and Windows
continue to use the Tauri application. Its macOS harness remains an additional
shared-runtime regression target during migration.

## Acceptance

The required native-macos CI category verifies real SwiftUI controls and OS
input, source selection with NSOpenPanel, preferences, stale recovery, popup
left/right clicks, Escape, click-away, Command-Q window dismissal, explicit compact
Quit and stable layout. Native process inspection verifies that accessory
activation policy follows Command-Q, the popover can still open
afterward, and explicit main opening restores regular Dock activation policy.
Status-item double-click fixtures post two timed physical press/release pairs
with each native click count set to one, covering an initially open and closed
popover in all four main-window states. The app must recognize the gesture
instead of relying on preclassified double-click metadata.
Production ARM64/Intel
packages are installed/removed/reinstalled twice while their retained owner and
all task/topic rows survive. The shared helper also runs real-process boundary
integration on Linux, macOS and Windows.

```sh
python3 tooling/build_macos.py --test-hooks
python3 tooling/test_macos_bridge.py --cli target/release/anyq --helper target/release/anyq-panel-service
python3 tooling/test_native_macos.py --cli target/release/anyq --app target/native-macos/anyq.app --mode verify
```

The test driver is compiled only with INTEGRATION_TEST_HOOKS; production package
acceptance rejects its environment-control string. Native input/capture requires
a disposable graphical CI session with the existing Accessibility/Screen Capture
permissions. The test config fixes fixtures, clock, timezone, theme, language,
viewport, topic/task selection, empty search, initial scroll and cleared focus.
The compact panel uses its intrinsic content height at a 320-point width, including
one-topic, empty and error-state coverage. Every screenshot uses displayed
WindowServer pixels at native scale. Main window captures include the integrated
title bar and standard window buttons in the configured viewport. Native input
clicks the actual close and minimize buttons before reopening from the popover.
The configured four-point inset excludes the
WindowServer's dithered border and rounded frame. All application controls remain
inside this region; native accessibility bounds are asserted before capture.
Analysis of two clean runs found differences only within that native frame;
all configured application states pass the documented comparison between independent launches. A test-owned opaque background window fixes
the pixels behind translucent native chrome without changing system settings or
masking any captured application pixels. Interaction runs separately from visual
fixtures; either suite failing still fails the required category. Two
independent clean launches must match before verify or generate succeeds.
Comparison uses the existing pixelmatch threshold 0.01 with antialiasing excluded,
zero changed pixels and no masks. Actual/repeat/difference PNGs are retained.

Explicit `--mode generate` creates review candidates; verification never changes
goldens and fails for missing files or differences. Reviewed goldens belong in
`tests/native-macos/goldens/macos`. CI generation can be dispatched through
`ci.yml` with native_macos_goldens=true; its skipped ordinary categories cannot
pass the required aggregate. A normal PR run must verify the committed PNGs.
