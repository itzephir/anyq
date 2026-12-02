# Verification

- All required local Rust checks passed: Rustfmt, Clippy (all workspace targets
  and features), the workspace suite, 35 native Ctrl+C scenarios and the Rust
  architecture linter. Log: `/tmp/anyq-scroll-rust-checks.log`.
- The Python architecture checker, Ruff, Prettier, strict OpenSpec, seven native
  screenshot contracts and brand-asset verification passed.
- The release application built and passed strict code-signature validation.
  Both compiled native icon palettes and their shared image geometry passed.
- The signed application was installed and reopened locally. Installed binary,
  ICNS and asset-catalog hashes matched the production bundle. The daemon status
  and every row in topics, tasks and task_topics stayed identical across replacement.

## Native integration and screenshot acceptance

[Run 46432083053](https://github.com/itzephir/anyq/actions/runs/46432083053)
passed native integration and deterministic generation on Linux, macOS and
Windows from `df51f11`. The real selection/filter scenarios asserted that
overflow changed while content/card/control bounds stayed identical at desktop
and narrow widths, including the horizontal topic strip and sidebar.

Each of the 18 visual cases per platform matched a second independent clean
launch under the existing comparison. All 54 PNGs were compared to the previous
baseline, with main/detail, compact, narrow, errors, localization and focus states
visually reviewed. Thirty-six PNGs changed as expected for reserved scrollbar
space; details, narrow and all settings images remained pixel-identical.

Downloaded ZIP SHA-256 values matched GitHub's artifact metadata:

| Platform | SHA-256 |
| --- | --- |
| Linux | `62e24178ae4f20957992deb0bac88fcca61f44aaf019caa675157dcbb05a6ea8` |
| macOS | `7b8fb3ccc41c6c1937d6ce9fb40c87dfea37cffdbfc46b683c022baefa404112` |
| Windows | `6b530bccad50ee65c4c154f408f668ce0c129b2cf67650a600c00590a2e84772` |

Subsequent source changes adjust website-browser capture fixtures and evidence;
the panel CSS and its visual-case definitions remain unchanged. Full [CI run 46442050596](https://github.com/itzephir/anyq/actions/runs/46442050596)
passed on `ddc1726`, including all native integrations, screenshot verification,
packages, native Ctrl+C suites and the required CI passed aggregate.
