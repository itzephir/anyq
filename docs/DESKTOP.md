# Desktop queue panel

For the SwiftUI/AppKit macOS application and its build/acceptance workflow, see
[NATIVE-MACOS.md](NATIVE-MACOS.md). The Tauri renderer below remains the Linux/Windows
client and an additional macOS shared-runtime regression target during migration.

The panel, application icon and native tray share the logo maintained in
[branding/](../branding/README.md), also used by the website and favicon.
Both panel surfaces select its light/dark palette from their resolved theme.
macOS 26+ independently selects its application-icon appearance from the signed
Icon Composer catalog; older systems use the light ICNS fallback. Packaging
on macOS requires a macOS 26+ build host with Xcode 26+ and verifies the catalog
alongside the code signature. Native UI and shell acceptance still runs on
macOS 15; package install/reinstall acceptance runs on macOS 26 ARM64 and Intel.

The optional `anyq-panel` application observes one existing local queue through
its daemon. It provides topics, current tasks, occupied/free slots, full task
memberships, and saved start preferences. Running means that slots are owned;
it does not describe an external process. Search, refresh, source selection,
and appearance settings do not change queue state.

## Selection and preferences

Database selection is panel override, inherited `ANYQ_DB`, shared `db.path`, then
the same platform default as the CLI. The config domain owns that precedence;
the config file adapter supplies the shared path resolver used by both clients.
The CLI's explicit `--db` still has first priority. Configured `~/` paths expand
as before; shell/environment paths keep the CLI's existing interpretation.

Preferences live in `~/.anyq/panel.toml`, independently of `~/.anyq/config.toml`:

```toml
database_override = "/absolute/path/to/queue.db"
theme = "system"
language = "en"
```

Settings accepts an existing database selected with the native file picker or a
manually entered path. Manual relative overrides are stored as absolute paths
before saving. Automatic selection removes the override. Saving uses an
exclusive preference-file lock and atomic replacement; a failed save preserves
the old active source. Malformed/unknown preferences are reported rather than
silently overwritten. The panel does not change the shell environment, shared
configuration, CLI selection, or install login items.

The settings screen displays the effective path and source. A GUI launched from
Finder, the Start menu, or a Linux launcher inherits that launcher's environment,
which can differ from a terminal's. For example, a terminal's `ANYQ_DB` export
usually is not inherited by an app opened separately from Finder. An explicit
panel override makes the selection independent of its launcher.

Only existing databases are opened. Missing, incompatible, inaccessible and
oversized targets report errors without falling back or creating a new queue.
Changing source clears previous rows/details immediately. Responses from an old
source generation cannot overwrite the current view. Both surfaces consume one
accepted snapshot. Visible polling is approximately once per second, hidden
polling once per five seconds; refresh requests coalesce behind one active
request. A ten-second watchdog cancels slow requests through the daemon's
bounded cancellation cleanup. Stale data is labeled and retained only for its
own source. Refresh/recovery never releases resource ownership.

## Native interaction

| Platform | System access | Window lifecycle |
| --- | --- | --- |
| macOS | Menu-bar icon opens a compact borderless panel; right-click opens its native menu | Clicking away dismisses the compact panel. Closing the main window keeps the icon; Open window or Dock activation restores it. Quit exits the client. |
| Windows | Notification-area icon opens a nearby compact flyout; right-click menu | Placement uses the icon's monitor, physical coordinates and work area, clamped to its bounds. Closing the main window keeps the tray client. Quit exits it. |
| Linux | AppIndicator/StatusNotifierItem native status menu with counts, Open window, Refresh, Settings and Quit | A compatible host is detected through the StatusNotifierWatcher service. Without a host, use the ordinary window; closing it exits. Host loss restores a reachable window. |

Linux's tray event adapter does not provide portable icon-coordinate callbacks,
so its compact access is a native menu rather than a macOS-style popup. KDE
Plasma and desktops with a StatusNotifier host are intended targets. GNOME needs
its AppIndicator integration/extension. X11/Wayland support depends on that host
and GTK/WebKit availability. Unsupported sessions retain the normal window.
The verified native configurations are listed below and in
[DESKTOP-VERIFICATION.md](DESKTOP-VERIFICATION.md). Other desktop/version
combinations require their own acceptance evidence.

The client and owner have separate lifetimes. Quitting/uninstalling the panel
does not stop the owner, complete tasks, release slots, or delete queue data.
When no owner exists for an existing database, the bundled executable starts
its hidden `daemon run --db PATH` mode before initializing any GUI. The daemon
protocol must match the CLI/panel build. See [OBSERVATION.md](OBSERVATION.md).

## Build and packages

The renderer uses Tauri **2.11.6**, tauri-build **2.6.3**, dialog plugin **2.7.3**,
and the pinned npm CLI **2.12.6**. Cargo/npm lock files pin transitive versions.
It uses system WebKit on macOS, WebView2 on Windows, and WebKit2GTK 4.1 plus
AppIndicator on Linux. Node, Python and a local HTTP server are not application
runtime dependencies. Build prerequisites follow the official
[Tauri prerequisites](https://v2.tauri.app/start/prerequisites/) and
[system tray adapter](https://v2.tauri.app/learn/system-tray/) documentation.

The current package matrix builds macOS ARM64/Intel app bundles, a Windows x64
NSIS installer, and an Ubuntu 24.04 x64 Debian package. Review artifacts have
no publisher identity; release signing/notarization and public desktop release
are separate work.
The existing CLI installers and static Linux CLI distribution remain independent.

### Verified platform baseline

| Environment | Native shell/display acceptance | Production package |
| --- | --- | --- |
| macOS 15 ARM64 | Menu bar, three WindowServer outputs, 1x/2x, negative origins, native file picker, SystemUIServer restart | ARM64 app bundle |
| macOS 15 Intel | Installed native-window launch; full UI/shell profiles run on ARM64 | Intel app bundle |
| Windows Server 2025 x64 with Explorer (hosted runner) | Notification area, three outputs, 100%/150%, negative origin, Explorer loss/restart | x64 NSIS installer |
| Ubuntu 24.04 x64, Xorg + Xfce StatusNotifier host | Two native outputs, menu activation, host loss/restart | x64 Debian package |
| Ubuntu 24.04 x64, GNOME 46.2 Wayland + AppIndicator extension | Two compositor outputs, 1x/2x, monitor moves, extension loss/restart | Same Debian package |
| Ubuntu 24.04 x64, X11 without a status host | Ordinary-window fallback and exit on last-window close | Same Debian package |

These are the acceptance baselines, rather than a claim about every version
supported by the toolkit. Windows 10/11, older macOS versions and KDE Plasma
have not received separate shell qualification. GNOME's extension and a usable
StatusNotifier host on other Linux desktops remain runtime prerequisites for
system-panel access. The normal window remains available without a usable host.

macOS review bundles use an explicit ad-hoc identity to seal the complete bundle;
package acceptance verifies the seal again after installation. Windows webview
profiles live in `~/.anyq/panel-webview/main` and `compact`, outside the installation
directory, so package removal and replacement do not own browser-profile files.
On macOS and Windows, a panel-started owner runs an immutable, hash-verified copy
of the panel executable in `~/.anyq/owners/<sha256>/`: `anyq-owner` on macOS and
`anyq-owner.exe` on Windows. The macOS copy has private executable permissions.
Removing or replacing the app bundle or NSIS installation leaves the owner outside
the removable installation. Different panel builds retain separate copies;
removing the panel never removes a live owner's copy. Ordinary CLI startup
continues to launch its own executable.
The macOS shell uses the lock-file-pinned objc2 0.6.5 and AppKit bindings 0.3.2
for public screen/pointer coordinates. Private virtual-display interfaces and
the Windows virtual-display driver are CI tools only.

```sh
npm ci --ignore-scripts
# On Debian/Ubuntu, before compiling GUI features:
sudo apt-get install libwebkit2gtk-4.1-dev libayatana-appindicator3-dev libxdo-dev librsvg2-dev patchelf

cd apps/desktop
npx tauri build --features native --bundles app -- --locked   # macOS
# Use --bundles nsis on Windows, or --bundles deb on Linux.
```

The plugin build hook follows `TAURI_ENV_TARGET_TRIPLE` before Cargo defaults,
including `--target x86_64-apple-darwin` on Apple Silicon. Cargo reports the actual
artifact paths, so a custom Cargo target directory is supported. With
`--target universal-apple-darwin`, both Rust targets must be installed; the hook
combines and verifies both Mach-O architectures for each plugin. Native macOS CI
builds cross-target and universal payloads and starts the universal binaries over
the public plugin protocol.

Move `anyq.app` to Applications, run the NSIS installer, or install the generated
Debian package with the platform package manager. Remove the app/installer
package through the same platform mechanism. Preferences and databases are
preserved; remove panel.toml separately only when intentionally resetting panel
preferences. CI installs, launches, removes and reinstalls each production
package twice, preserving the same owner, queue, shared configuration and panel
preferences. CLI-only builds remain `cargo build --locked -p anyq` and do not
compile desktop dependencies.

## Design

[Editable OpenDesign project](https://opendesign.itzephir.com/projects/989a9d56-7944-4f7f-b2ae-3301735dcbd4/conversations/e6451dc1-603a-47df-ba5c-732f2739ff7d/files/design.html)
contains the window, compact view, settings, and connection states. Its source is
`apps/desktop/ui`, shared with the native application. Custom content follows
the personal product foundation: IBM Plex Sans/Mono, restrained neutral surfaces,
muted blue accents, light/dark/system themes, en/ru, keyboard focus and a narrow
window layout. Native window controls, menus and file pickers retain OS styling.
Icons use the licensed Lucide source pinned in the asset README; the app/tray
mark derives from the existing anyq favicon.

Rebuild the editable preview package with:

```sh
python3 tooling/export_desktop_design.py --output /tmp/anyq-desktop-design
```

Open `apps/desktop/ui/design.html` with a local static server for development.
OpenDesign's opaque authenticated iframe needs classic scripts and inline font
URLs; the exporter supplies those without changing the modular native source.
Preview fixtures contain synthetic queue data; the packaged application always
uses its Rust controller and IPC state.

## System launch at login

Settings exposes an EN/RU launch-at-login control. It reads native registration
state when opened and while visible, so CLI changes appear without saving panel
preferences. The action applies immediately; Cancel and Save settings do not
revert it. Errors retain the last confirmed state and offer retry/removal.
No system setting is written to panel.toml or config.toml.

Application startup ensures only the current default owner. Selecting a custom
database observes its already running owner; after disconnection, explicitly run
`anyq --db PATH daemon start` to reconnect. Missing, legacy and invalid observed
files are never initialized or migrated by the panel.

See [AUTOLAUNCH.md](AUTOLAUNCH.md) for native registration and launcher semantics.
