# Reviewed native screenshot goldens

Each platform directory contains 18 reviewed PNGs generated from `df51f11` by
[the native generator matrix](https://github.com/itzephir/anyq/actions/runs/46432083053).
All three native jobs passed real application/daemon integration and two independent
clean launches of every configured visual state before creating these 54 files.
The downloaded ZIP digests matched the GitHub artifact digests. The source PNGs
were reviewed without replacing or synthesizing the native pixels.

| Platform | Native runner | Reviewed files |
| --- | --- | --- |
| Linux | Ubuntu 24.04, X11/Xvfb and Openbox | 18 |
| macOS | macOS 15, ARM64 | 18 |
| Windows | Windows hosted runner, native WebView2 | 18 |

The shared logo retains both reviewed palettes. Stable scrollbar tracks now
reserve space before overflow, so cards and controls use their scrollable widths
consistently. Main, empty/error, source-switch and compact states change as
expected; details, narrow and all four settings states remain pixel-identical.
Thirty-six PNGs changed and 18 retained their existing bytes. No masks or
comparison thresholds changed.

The fixture, clock/timezone, preferences, viewport, selection, scroll/focus,
cursor, capture readiness, kerning policy and comparison settings are owned by
[`../config.json`](../config.json). See the [runner contract](../README.md) for
explicit `verify` and `generate` modes and native antialias handling.

Missing files, unexpected dimensions, unstable independent renders and visual
regressions fail verification. Updating these images requires an explicit
native `generate` run, inspection and a repository commit.
