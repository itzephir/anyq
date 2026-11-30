# Design

## Context

See proposal.md for motivation. The existing favicon and application SVG agree,
but the header redraws their bars and the panel uses a Lucide list-end symbol.
Native icon files and the tray SVG have no shared generation contract.

## Goals / Non-Goals

**Goals:** Keep the current identity, make its derivation reproducible and ensure
the installed preview and website consume the reviewed mark.

**Non-Goals:** Redesigning layouts, typography, queue behavior or native window
lifecycle; changing the approved personal-project design foundation.

## Decisions

- Maintain `branding/anyq.svg` for geometry and both palettes. Its light palette
  uses the approved light background/accent; the dark palette preserves the
  current favicon/application colors. Generate explicit theme variants so an
  application override takes precedence over the system's media query.
- The website updates its header image and favicon together after theme
  resolution and switching. Its default SVG favicon supports system media
  queries when JavaScript is unavailable. Both panel surfaces resolve the image
  path from the same resolved theme already used for their CSS.
- Generate platform icon formats with the pinned Tauri CLI. Generate a transparent
  monochrome tray derivative for macOS; use the tiled mark on other native trays.
  A full tile in a macOS template would become an opaque block.
- Generate an Icon Composer package with light/dark background and foreground
  specializations from those same palettes. Tauri compiles it into `Assets.car`
  and retains the light ICNS fallback. macOS packaging requires Xcode 26+ and
  verifies the signed catalog's appearance variants instead of silently shipping
  a fallback-only package. Other platform packages retain their standard icon formats.
- Pin Tauri CLI 2.12.6 for the upstream null-stdin fix in the Icon Composer
  subprocess. An older Node CLI can cause `actool` to fail before reading the
  valid icon document. Package acceptance reads the actual compiled catalog and
  checks both colors and identical foreground geometry in its light/dark stacks.
- Build and accept ARM64/Intel macOS packages on macOS 26, whose system
  frameworks match Icon Composer. Keep the existing macOS 15 native UI and
  shell matrices. Newer Xcode's icon compiler crashes on the macOS 15 host
  framework overrides; an SDK version check alone does not prevent that mismatch.
- Provide explicit generate and check commands. Check compares temporary generated
  files with tracked derivatives and never accepts changes. CI runs check using
  the existing Node and pinned Tauri tooling.
- Retain existing native screenshot scenarios, regenerate their platform goldens
  explicitly and inspect the differences before committing them. Extend the real
  native and website boundary checks to verify successful logo loading.
- Exercise the built website in pinned headed Chromium on all three operating
  systems. Verify real theme controls, saved/system choices and favicon HTTP
  resources. Capture displayed pixels from the configured page region, validate the crop against
  the current browser render, and compare two independent browser processes per
  EN/RU, light/dark, desktop/mobile state. Reuse the strict native comparison
  contract with separate explicit generate/verify modes and tracked PNG goldens.
  A 16 px page inset excludes native browser corners/scrollbar edges while
  retaining the complete logo and theme/language controls with asserted bounds.

## Risks / Trade-offs

- Native icon caches can retain old application pixels: replace the local app
  bundle and relaunch it after verifying the signed package.
- A renderer mismatch could make assets stale across hosts: use the locked Tauri
  dependency and verify all generated files on the required CI platform.
- The logo is intentionally decorative next to the existing product name:
  preserve accessible home-link labels and give image copies empty alternative text.

## Migration Plan

Generate assets and update the local preview, review native golden changes and
require current CI before release. The PR's website preview uses the normal
delivery workflow; production follows an explicitly authorized merge.
