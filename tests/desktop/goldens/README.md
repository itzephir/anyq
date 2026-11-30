# Reviewed native screenshot goldens

Each platform directory contains 18 reviewed PNGs generated from `83b3e92` by
[the native generator matrix](https://github.com/itzephir/anyq/actions/runs/46409923585).
All three native jobs passed real application/daemon integration and two independent
clean launches of every configured visual state before creating these 54 files.
The downloaded ZIP digests matched the GitHub artifact digests. The source PNGs
were reviewed without replacing or synthesizing the native pixels.

| Platform | Native runner | Reviewed files |
| --- | --- | --- |
| Linux | Ubuntu 24.04, X11/Xvfb and Openbox | 18 |
| macOS | macOS 15, ARM64 | 18 |
| Windows | Windows hosted runner, native WebView2 | 18 |

The shared logo update changes only the product-mark region under the configured
comparison. Settings states are unchanged. Minor native text-antialias differences
in Windows `main-dark-en` and macOS `stale-dark-en` remain below the existing
comparison contract; no masks or thresholds were changed to accept them.

The fixture, clock/timezone, preferences, viewport, selection, scroll/focus,
cursor, capture readiness, kerning policy and comparison settings are owned by
[`../config.json`](../config.json). See the [runner contract](../README.md) for
explicit `verify` and `generate` modes and native antialias handling.

Missing files, unexpected dimensions, unstable independent renders and visual
regressions fail verification. Updating these images requires an explicit
native `generate` run, inspection and a repository commit.
