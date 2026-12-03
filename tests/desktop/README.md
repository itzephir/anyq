# Native desktop integration and screenshot tests

Every UI behavior change requires real native integration and screenshot checks
on Linux, macOS and Windows. The required CI matrix is in
`.github/workflows/desktop.yml`, included in the stable `CI passed` gate.

Every native UI, shell, screenshot and installed-package integration step uses
the shared retry runner: three total attempts at most, immediate success stops
execution, interruption is not retried, and persistent failures fail CI. Linux
retries restart the complete graphical/D-Bus/compositor session. Both independent
GNOME sessions must pass within one attempt. Failed evidence is retained in
`*-results-attempt-N` sibling directories and uploaded with the successful output;
no retry changes goldens, comparison thresholds or fixture requirements.

Viewport setup prepares the window without changing an already valid size, then
waits for native geometry changes and two fresh rendered viewport measurements
before applying any decoration correction. Wayland CSD/shadows can make native
rectangles larger than the viewport; their dimensions are not an equality target.
A bounded deadline fails if exact dimensions cannot be obtained. Desktop and native shell
scenarios include a real deferred-resize regression: a private file gate holds
the native resize until four completed observations still show the old viewport.
The driver must keep waiting without issuing overlapping corrections, then reach
the exact target and restore the original fixture dimensions. The resulting
`resize-gated.json` is retained per platform; the gate/transport are absent from
shipping builds. Existing native PNG verification runs on all three platforms.

`tooling/test_desktop_package.py` installs the actual production app bundle,
NSIS installer or Debian package, launches the installed executable, quits the
client, removes the package and repeats installation/removal. It checks a real
visible native window, the same live daemon, unchanged queue ownership and
byte-identical preferences/shared configuration. Windows/Linux installation
requires a disposable GitHub Actions machine; macOS uses an isolated per-user
Applications directory. Shipping packages do not contain the UI test transport.
macOS and Windows inspect the owner's actual executable path and verify its
content-addressed retained build outside the installation. Owner identity is
checked independently after client quit and package removal, with observed
status included in failures. A real task-list request must still succeed with
the package absent before the next installation cycle.
The package fixture owns a three-stage queue in `config.json`. In each cycle,
real native focus/click and Select All/Copy commands read the installed WebView's
document through the OS clipboard. Required topic/task names, states and slot
usage must appear before and after a configured CLI task creation; the second
cycle must show the previous update before accepting the next one. Blank,
stale or wrong-slot documents fail even when the daemon and native frame are
alive. Clipboard use is restricted to disposable CI sessions. Queue fingerprints
are compared after each authorized CLI update and after removal; the GUI itself
must not mutate the queue. Native logs and package JSON retain the copied states.

`tooling/test_desktop_shell.py` uses `native.json` to configure real desktop-host
and display scenarios. Operating-system helpers inspect native windows and
post real input independently of the private application driver. Native shell
state is read without evaluating a hidden webview. Platform helpers are test
tools only and are never included in app packages. macOS display setup uses
the private CoreGraphics interfaces also exercised by
[Chromium's display tests](https://chromium.googlesource.com/chromium/src/+/HEAD/ui/display/mac/test/virtual_display_util_mac.mm);
the production app uses public AppKit screen APIs. Native input and capture
permissions are environmental requirements, and a denied operation fails the
scenario rather than simulating a click or accepting incomplete evidence.

Windows display CI installs only the checksum-pinned driver-only archive from
[Virtual Display Driver 25.7.23](https://github.com/VirtualDrivers/Virtual-Display-Driver/releases/tag/25.7.23)
on its disposable runner, verifies the signed catalog, and registers the UMDF
device through native SetupAPI. It never disables driver-signature enforcement
or enables test signing. Display setup logs and signer/digest information are
retained. Per-display DPI is configured through native DisplayConfig packets,
following the interfaces exercised by [SetDPI](https://github.com/imniko/SetDPI).
No driver, native input helper or test transport is shipped with the panel.

The Linux profiles use two real Xorg dummy outputs with the Xfce StatusNotifier
host, a no-host X11 session, and a nested GNOME Wayland compositor with two
virtual outputs and the packaged AppIndicator extension. The Wayland profile
uses compositor monitor-move shortcuts and toggles the extension to test host
loss without destroying the compositor connection. It calls the running shell's
[extension interface](https://github.com/GNOME/gnome-shell/blob/46.0/js/ui/shellDBus.js)
directly and waits for the reported active/inactive state, avoiding a settings-only
fallback in the extension command-line tool. Absolute window placement is
not assumed on Wayland. Each move waits for the specific destination monitor
and its scale, rather than accepting an intermediate monitor change.
The Wayland profile observes the mapped main surface's actual output-enter/leave
protocol events and logical output positions from `WAYLAND_DEBUG=client`, alongside
the window's resulting DPI. It requires exactly the destination output, so a
surface straddling both outputs cannot pass. Native keyboard movement places
the window inside the destination output after the scale transition. Destroyed
and recreated surfaces are tracked across close/reopen; reused object IDs cannot
select the old hidden surface. GTK's monitor-at-window result is retained only
as diagnostics because an overlapping surface can belong to multiple outputs.
The observer follows the upstream [Wayland surface/output protocol](https://wayland.freedesktop.org/docs/html/apa.html#protocol-spec-wl_surface).
Monitor mode/scale controls follow
[Mutter's dummy-output implementation](https://github.com/GNOME/mutter/blob/gnome-46/src/backends/meta-monitor-manager-dummy.c).
Native menu input waits for an actual visible menu and its dismissal after selection.
On Windows, a missed menu-opening click reacquires the current visible notification
button within the existing deadline. This handles Explorer overflow-popup movement
or dismissal during activation after host restart; only an actual popup owned by
the panel process permits item selection.
Windows reads the real
Win32 popup handle, item labels and screen rectangles, following
[pywinauto's popup adapter](https://github.com/pywinauto/pywinauto/blob/master/pywinauto/controls/win32_controls.py).
GNOME reads native AT-SPI menu item bounds. Windows and GNOME use real pointer input;
macOS and Xfce use Home/End and Enter after observing the native popup.
X11 checks the visible popup's actual window type and application/host PID;
detached GTK menus need not appear in the AT-SPI application tree.
Xfce uses the primary button; GNOME uses its
AppIndicator extension's secondary-button context menu. Notification-icon lookup excludes ordinary application/taskbar buttons
and restricts Windows accessibility searches to actual shell windows.

The disposable Windows host-loss fixture keeps Explorer absent until the panel
observes host loss and exits through its ordinary window. It stops automatically
restarted Explorer instances during that boundary, then restores the shell in
cleanup. The assertion never depends on sampling a brief restart gap.

Windows fixture teardown waits for its own WebView2 processes to exit before
removing profile files. Test transport retries transient Windows sharing denials
within the existing response deadline; it never replays a request or accepts
an incomplete response. Linux D-Bus activation receives the private display,
configuration and Xauthority settings before starting desktop services.
AT-SPI queries read the real accessibility D-Bus service directly with bounded
calls, scoped to the application and status-host processes. They avoid
libatspi's process-wide property cache and read descendant label text when a
native menu container has no own name. The fixture explicitly enables the accessibility
bridge in the panel as well as its host. Windows enumerates visible Explorer
windows, including the separate overflow popup, before querying their
accessibility trees. A hung Linux query records its Python stack before the
native-operation deadline.
Windows checks the native window at the button's screen position before
returning its bounds, so a hidden overflow panel cannot supply stale coordinates.
The read adapter follows the upstream
[Accessible](https://github.com/GNOME/at-spi2-core/blob/AT_SPI2_CORE_2_52_0/xml/Accessible.xml),
[Component](https://github.com/GNOME/at-spi2-core/blob/AT_SPI2_CORE_2_52_0/xml/Component.xml)
and [Text](https://github.com/GNOME/at-spi2-core/blob/AT_SPI2_CORE_2_52_0/xml/Text.xml)
protocols. It never invokes accessibility actions: pointer/keyboard events still
travel through the real desktop input system.
Popup scenarios move the actual system tray between primary displays in the
disposable macOS/Windows session, then require an icon on the selected output
and open it through native input. They restore the original primary output
before independent file-picker/lifecycle cases. They check both 1x/2x on macOS and 100%/150%
on Windows, including the popup's actual DPI, 380×355 logical client size (clamped on
small work areas), scaled eight-unit margins and centered/clamped icon anchoring.
Windows placement measures invisible frame insets from client/outer sizes,
independently of changing global screen origins, and reapplies anchoring after
showing a previously hidden popup. Document copying retries selection after a renderer update
clears it, waits for actual clipboard contents and clears the fixture clipboard
after reading. The geometry oracle allows at most two native coordinate units of rounding;
a popup merely somewhere inside the work area is insufficient. Contract tests
reject 1×1, misplaced, wrong-DPI, blank-document and stale-document regressions.
These checks supplement the existing tracked PNG verification; visual fixtures
that explicitly resize a webview cannot prove native tray placement.

The macOS file-picker scenario observes actual WindowServer window identifiers
for the Open panel and its Go to Folder sheet. It waits for the sheet to close,
then confirms the selected file through native input until that specific Open
panel closes. This handles asynchronous file selection without relying on
window counts or assuming the Open button is immediately ready. The resulting
database path must still identify the configured alternate file.

Host-loss scenarios close the restored last window while the host is still
absent, verify client exit with unchanged owner/slots, then reconnect through
a restarted client and host. Keyboard closure waits for the restored window to
be both visible and focused; mapping alone does not establish a keyboard target
on Wayland.

The NSIS fixture passes its final `/D=` argument without quotes, including for
the configured installation path with spaces, as required by the
[NSIS command-line contract](https://nsis.sourceforge.io/Docs/Chapter3.html#installerusage).
This is a direct CreateProcess call with an explicit executable, without a shell.
macOS review bundles are ad-hoc sealed as complete bundles and checked again
after installation; Developer ID signing/notarization remains release work.

The modes are explicit: `verify` compares with committed goldens and fails on a
regression; `generate` writes new goldens for review. Both modes launch every
visual case twice from independent clean processes and databases, and reject
any visual instability under the configured comparison before accepting candidates.

`config.json` owns each state's CLI seed commands, expected complete snapshot,
fixed clock/timezone, source, preferences, viewport/decorations, selected topic/task,
scroll, focus, cursor, renderer arguments, masks and comparison thresholds. Cases
do not inherit earlier scenarios. They may set `scroll.body` to `"end"` to expose controls below the fold at the same
native viewport, without creating an off-screen window. Autolaunch captures use
this explicit state on all three platforms.
The configured capture deadline waits for three consecutive visually stable
native frames after fonts/layout are ready. It rejects an unsettled renderer;
it does not replace the separate repeatability check across clean processes.
Only machine-specific source-path text is masked and its actual identity is
asserted separately. The display clock and timezone are injected only into the
feature-gated test build. Timers still use real bounded deadlines; tests wait for
observable states rather than asserting arbitrary elapsed delays.

`tooling/test_desktop.py` launches the real CLI, owner and Tauri webviews using an
isolated home/database. `integration-test-hooks` adds a private file transport
for driving the actual renderer. macOS/Windows use incognito stores; Linux uses
an independent XDG data/cache/config directory for each fixture, preserving GTK's
shared URI-scheme registration for both windows. These exclude previous renderer
sessions. Inherited WebView2 settings are removed before applying configured
renderer arguments. These hooks are absent from shipping packages and do not
replace the daemon or its queue. Screenshots capture native window pixels,
not a browser preview or a DOM re-render. Queue fingerprints prove that viewing,
searching, refresh, settings and client exit do not change business state.

Linux system-control regressions also launch the native application with an empty
XDG_CONFIG_HOME and toggle real registration in ~/.config before restarting with
the fixture's explicit XDG directory. The CLI suite executes the recorded login
command with the same empty-variable environment. These startup cases preserve
the existing visual states and read-only screenshot baselines.

Scenarios cover current/empty queues, full membership, text escaping, search,
shared window/compact state, en/ru, both themes, narrow layout, missing/incompatible
sources, stale recovery, owner restart, concurrent CLI completion, oversized
results, source generations, preference restart/reset and close/reopen/quit.
Regressions also cover unchanged zero-byte files, vertical/horizontal topic-list
scroll positions across real CLI updates, and compact-topic navigation out of
settings without saving the abandoned draft. The `main-dark-en` screenshot is
reached through that settings-to-compact navigation before comparing its existing
reviewed PNG, rather than selecting the topic directly.
The stale fixture temporarily renames the isolated queue's topics table and
restores it after the real owner reports a read failure. It preserves task data
and source identity, works with Windows SQLite sharing, and retains the existing
reviewed stale-state PNG. It does not replace the owner or its observation adapter.

The canonical-alias scenario retargets a Unix directory symlink or Windows
junction between two configured databases with the same task sequence, checking
generation changes, cleared details, shared surfaces, and the old owner's lifetime.
A separate configured plugin scenario seeds a fixed daemon clock and persisted
timeout, then starts the owner through the actual panel before any queue RPC.
Expiry admits the successor exactly once over two panel-first starts, preserves
40 large metadata records, and creates no historical running events. The injected
daemon clock is enabled only in the integration build; native screenshots retain
their separate fixed display clock and existing reviewed PNGs.

PNG goldens are tracked in `goldens/linux`, `goldens/macos` and `goldens/windows`.
Only configured source-path regions are masked; the fixed update time remains
visible and comparable. Other content remains visible and comparable. The
product uses an explicit kerning policy to keep word-boundary glyph advances
stable across native sessions; capture metadata retains measured line rectangles
and loaded font faces as well as asserting the configured policy.
The visual configuration disables native window decorations to exclude the macOS
translucent rounded frame and its dependency on desktop pixels. Integration
scenarios retain ordinary decorated windows; the production window is unchanged.
The cursor is moved outside the client to exclude ambient hover state. Windows
visual cases configure software rendering, grayscale text and sRGB explicitly;
ordinary integration cases retain default WebView2 rendering. Native desktop
capture avoids PrintWindow's partially blank WebView2 surfaces. Configured
viewports fit the runner's visible work area without taskbar occlusion.
The product styles its scrollbars explicitly, avoiding macOS's asynchronous
native scrollbar expansion/fading during updates without masking scrollable content.
The pinned Pixelmatch comparator uses a strict 0.01 perceptual threshold and
antialias-edge detection, allowing zero differing visual pixels. This handles
measured native rasterization noise (single-channel changes at SVG/rounded edges),
not missing content, moved geometry or changed state. Both independent renders
must pass this comparison, and verify compares both against the golden. Raw pixel
difference counts remain in the JSON report; diff PNGs show antialiasing in yellow
and regressions in red. Missing goldens and dimension changes fail. Actual,
difference and JSON evidence are uploaded even when CI fails. No comparison job
writes or accepts golden changes.

To run locally after installing `tooling/requirements-desktop.txt`:

```sh
cargo build --locked -p anyq -p anyq-desktop --features anyq-desktop/integration-test-hooks,anyq-desktop/custom-protocol
python tooling/test_desktop.py --cli target/debug/anyq --panel target/debug/anyq-panel --mode verify
```

Use `.exe` binaries on Windows. Linux needs a graphical X11 session; CI uses
Xvfb, a real window manager and D-Bus. The ordinary-window/no-tray fallback is
exercised when no compatible host exists. Real GNOME/KDE/Wayland host behavior
remains additional native acceptance rather than being inferred from Xvfb.
macOS capture requires the test runner's screen-capture permission.

To update goldens intentionally, use `--mode generate` on the corresponding
native platform, inspect every changed PNG and commit the result in the PR.
The native UI workflow also exposes `verify`/`generate` through workflow_dispatch.
Before that workflow reaches main, invoke the existing CI workflow on the PR
branch with `desktop_goldens=true`; this runs only the native generator matrix.
It deliberately cannot satisfy `CI passed`, whose gate still rejects skipped
normal checks. Every PR always runs the complete required verify matrix and other
categories. Generation never
commits files or grants a CI pass for missing/unreviewed goldens.
The initial hosted-runner images may be collected from CI artifacts, inspected,
and committed. A missing initial baseline deliberately fails comparison until
that review exists. Never fabricate one platform's images from another platform.

## Autolaunch settings goldens

The settings scenarios include the initial Russian view and explicit bottom-scroll
states for Russian/off, English/on and English/registration-error. Every case uses
the same 1000 x 620 native viewport, including the smaller hosted macOS display.

[Generation run](https://github.com/itzephir/anyq/actions/runs/43894323491) on
`d71161bc5037f3c33a01da589de8d32349550b1d` completed all 18 states twice from
independent clean profiles on each of Linux, macOS and Windows. The configured
comparison reported zero changed pixels between each pair; the settings pairs
were also byte-for-byte pixel identical. The four settings PNGs per platform
were visually inspected before committing. Other goldens and comparison thresholds
were retained. The PR verification run compares against those tracked files
without rewriting them.
