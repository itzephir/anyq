# Proposal

## Why

The website header, favicon, application icon, panel and tray currently use
different anyq marks. One maintained source should keep the product recognizable
across these surfaces and prevent future drift.

## What Changes

- Keep the existing three-bar queue mark and its neutral tile and muted blue colors.
- Generate website, favicon, panel, native application and tray assets from one SVG.
- Provide light and dark palettes with the same geometry, including the macOS application icon's system appearance variants.
- Replace the unrelated arrow mark inside both desktop surfaces.
- Check generated assets and review updated native screenshot goldens on all three operating systems.

## Capabilities

### New Capabilities

- `product-branding`: Consistent anyq identity across web and native surfaces, including reproducible derived assets.

### Modified Capabilities

None.

## Impact

Brand asset tooling, website header/favicon, desktop renderer and packaged icons,
native tray resources, development documentation and visual regression baselines.
Queue behavior, public protocols and application preferences are unchanged.
