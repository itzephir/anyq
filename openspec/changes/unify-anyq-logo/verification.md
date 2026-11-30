# Verification

## Local checks

- 257 workspace tests and 35 native Ctrl+C scenarios passed on macOS.
- All 18 website tests passed, including URL/saved/system theme precedence,
  explicit switching and live system-theme changes for the header and favicon.
- Asset generation/check contracts passed: both palettes preserve geometry;
  repeat generation is byte-identical; missing/stale files fail without writes.
- Seven screenshot-comparison/native test-tool contracts passed.
- Rustfmt, Clippy with all workspace targets/features, both architecture checks,
  Ruff, Prettier, strict OpenSpec and `git diff --check` passed.
- Website build, packaging and five receiver tests passed with both SVG variants.

## Native screenshot generation and review

[Run 46409923585](https://github.com/itzephir/anyq/actions/runs/46409923585)
passed Linux, macOS and Windows native application/daemon integration and generated
18 PNGs per platform from `83b3e92`. Each case passed the configured comparison
between two independent clean launches before generation. This round isolated
the logo change; later scrollbar stabilization changes panel layout widths and
has its own reviewed generation evidence in
`../stabilize-panel-scrollbars/verification.md`. The displayed SVGs remain unchanged.

The downloaded ZIP SHA-256 values matched the artifact metadata:

| Platform | SHA-256 |
| --- | --- |
| Linux | `ea7926291a0eea923b7b84b6f977700e058c71c8cd52fd615d6f326a5cc0f602` |
| macOS | `f2a17d0e4c67dbd9ca30f11802f91e391438a43f2e77470861a0855d4e01c6e3` |
| Windows | `dbac14b8a16c5b7d2711cc48b42360ba0f18aec01e5f73ba33ac7fb000b1818c` |

The actual native screenshots were inspected without synthesizing or replacing
pixels. Under the existing perceptual/antialias comparison, changes outside the
logo region are zero for all 54 images. Four settings cases per platform remain
unchanged. Native antialias-only differences in Windows `main-dark-en` and macOS
`stale-dark-en` remain within the existing comparison contract.

## Package and final CI acceptance

The local production bundle built with Tauri CLI 2.12.6 passed strict signature
verification. Inspection of its actual `Assets.car` verified light/dark
background and foreground colors against the maintained SVG and an identical
foreground-image digest across both native appearance stacks. The installed
application matches that signed bundle, including its ICNS and asset catalog.
Restarting the panel preserved the daemon PID and exact task states.

CLI 2.12.6 includes the upstream [Icon Composer null-stdin fix](https://github.com/tauri-apps/tauri/pull/16564).
The previous pinned CLI inherited a closed stdin, which reproduced `Bad file
descriptor` even with a valid control document. The patched CLI builds normally.

[CI run 46421068034, attempt 3](https://github.com/itzephir/anyq/actions/runs/46421068034/attempts/3)
passed for functional head `1ee0291`, including the aggregate `CI passed` gate:

- Native integration and all 54 screenshot verifications passed on Linux,
  macOS and Windows against the reviewed goldens.
- All three operating systems passed native Ctrl+C and queue/daemon integration.
- Linux and Windows package installation/removal/reinstallation passed.
- Both macOS 26 ARM64 and Intel packages passed signature/catalog validation,
  native menu Quit, retained-owner checks and two installation cycles. Both
  installed catalogs passed the light/dark palette and shared-geometry checks.
- All five native shell profiles passed, including GNOME Wayland in two clean
  sessions. That job needed retries after an Ubuntu mirror download stall and
  a transient viewport-initialization failure; successful jobs were retained.
- Website, lint, all five CLI distributions and the complete distribution set
  passed.

The macOS 15 host cannot run the newer Icon Composer runtime reliably; package
builders use macOS 26 ARM64/Intel while native UI/shell acceptance retains
macOS 15. The native adapter reads application-owned Accessibility status-item
bounds on macOS 26, where Control Center hosts their windows, and still performs
the actual menu click. No comparison threshold, golden mask or required check
was weakened.

## Native website browser acceptance

The `website-goldens` matrix in
[run 46436763281](https://github.com/itzephir/anyq/actions/runs/46436763281)
passed on Linux, macOS and Windows from `6753a15`. Each platform generated eight
reviewed desktop/mobile, EN/RU, light/dark PNGs from two independent clean headed
Chromium processes per state. The built website's actual controls and HTTP
favicon resources passed theme override, persistence and live system-theme checks.

Native screen pixels were located against the current browser render and saved
without replacing them with renderer-buffer images. The documented 16 px page
inset excludes native browser corner/scrollbar edges; complete logo and appearance
control bounds are asserted inside it. All captured pixels and independent runs
use the same zero-change comparison contract, without masks.

Downloaded ZIP SHA-256 values matched GitHub's artifact metadata:

| Platform | SHA-256 |
| --- | --- |
| Linux | `b048d7fa0d8b171b9727e78733cff4333e470c8490050a49d544381199878f26` |
| macOS | `fe6c475933dcee5297a692a568d8687b70e747a6bffd34171630ea13b86c560f` |
| Windows | `39ab5248fca048f643b51e862e742a2f67fc871b31134180b3bbba09f739ee96` |

The generate-only workflow does not satisfy the aggregate CI gate: verification
categories are deliberately skipped. Normal PR CI requires website-browser
verification against these committed PNGs in addition to every existing category.
