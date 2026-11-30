# Tasks

## 1. Shared identity

- [x] 1.1 Add the canonical SVG with both palettes, explicit asset generation/check commands and documentation; verify missing/stale derivatives fail without writes and regeneration is repeatable.
- [x] 1.2 Use the generated mark in the website, favicon, both panel surfaces and native application/tray icons; verify website and native boundary checks load the mark successfully.
- [x] 1.3 Match website/favicon and panel icons to the resolved theme, package native macOS light/dark appearances and verify theme switching and both catalog renditions at their real boundaries.

## 2. Native visual acceptance

- [x] 2.1 Generate Linux/macOS/Windows screenshot goldens from two independent clean runs, inspect the changed PNGs and commit the reviewed baselines with generation evidence.
- [x] 2.2 Run the repository's required checks and current-head cross-platform CI, including native integration, screenshot verification and native Ctrl+C; record actual results.
- [x] 2.3 Add real website-browser theme/favicon integration and native screenshot scenarios on Linux/macOS/Windows, generate and review deterministic desktop/mobile EN/RU light/dark PNG goldens and require verification in the CI gate.

## 3. Installed preview

- [x] 3.1 Build and replace the locally installed panel with both appearances, verify the signed icon/resources match the source and launch the updated application without changing queue ownership.

## Workflow follow-up

- Merge only after explicit user authorization and a current passed CI gate; normal delivery then updates the production website.
- Synchronize and archive verified requirements after review.
