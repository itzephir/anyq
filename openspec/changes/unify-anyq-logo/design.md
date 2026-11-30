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

- Maintain `branding/anyq.svg`, preserving the current favicon/application tile.
  Use that exact asset for the website header/favicon and panel images. This
  avoids separate manually drawn or CSS-styled copies of the mark.
- Generate platform icon formats with the pinned Tauri CLI. Generate a transparent
  monochrome tray derivative for macOS; use the tiled mark on other native trays.
  A full tile in a macOS template would become an opaque block.
- Provide explicit generate and check commands. Check compares temporary generated
  files with tracked derivatives and never accepts changes. CI runs check using
  the existing Node and pinned Tauri tooling.
- Retain existing native screenshot scenarios, regenerate their platform goldens
  explicitly and inspect the differences before committing them. Extend the real
  native and website boundary checks to verify successful logo loading.

## Risks / Trade-offs

- Native icon caches can retain old application pixels: replace the local app
  bundle and relaunch it after verifying the signed package.
- A renderer mismatch could make assets stale across hosts: use the locked Tauri
  dependency and verify all generated files on the required CI platform.
- The logo is intentionally decorative next to the existing product name:
  preserve accessible home-link labels and give image copies empty alternative text.

## Migration Plan

Generate and commit assets, review native golden changes, require current CI,
then update the local application. The PR's website preview uses the normal
delivery workflow; production follows an explicitly authorized merge.
