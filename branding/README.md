# anyq identity

`anyq.svg` is the maintained logo. Its three bars, spacing, opacity and neutral
tile are shared by the website header, favicon, panel and native application icon.
The SVG's `data-light-fill` values define the light palette; regular fills define
the dark palette. Generated variants preserve all geometry and opacity.
The macOS menu-bar template removes the tile and uses black with the same alpha;
the operating system supplies its appearance. Other trays use the tiled icon.

The website header/favicon and panel follow their resolved theme, including
explicit choices that differ from the operating system. The default favicon
supports the system color-scheme media query before the page script loads.
macOS 26+ selects the light/dark variants in the generated `anyq.icon` package
independently of the panel theme. Tauri compiles that package on macOS 26+ using Xcode 26+;
the light ICNS remains the fallback for older systems and other native formats.
The pinned Tauri CLI is at least 2.12.6, which fixes Icon Composer compilation
under the Node CLI by supplying a valid null stdin to `actool`.

After `npm ci --ignore-scripts`, generate or verify the tracked derivatives:

```sh
python3 tooling/brand_assets.py
python3 tooling/brand_assets.py --check
```

Verification generates temporary candidates and fails on missing or stale files
without changing tracked assets. `--output DIRECTORY` generates candidates into
another directory for review. The locked Tauri CLI produces native PNG, ICO and
ICNS files; no raster editor or separate SVG renderer is required.
ICNS entries are sorted by resource type without re-encoding their images,
because the CLI emits its resource map in randomized order.

Edit the source instead of individual copies. Review updated native screenshot
goldens on Linux, macOS and Windows when changing the displayed identity.
