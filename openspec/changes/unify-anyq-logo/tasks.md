# Tasks

## 1. Shared identity

- [x] 1.1 Add the canonical SVG, explicit asset generation/check commands and documentation; verify missing/stale derivatives fail without writes and regeneration is repeatable.
- [ ] 1.2 Use the generated mark in the website, favicon, both panel surfaces and native application/tray icons; verify website and native boundary checks load the mark successfully.

## 2. Native visual acceptance

- [ ] 2.1 Generate Linux/macOS/Windows screenshot goldens from two independent clean runs, inspect the changed PNGs and commit the reviewed baselines with generation evidence.
- [ ] 2.2 Run the repository's required checks and current-head cross-platform CI, including native integration, screenshot verification and native Ctrl+C; record actual results.

## 3. Installed preview

- [ ] 3.1 Build and replace the locally installed panel, verify the signed icon/resources match the source and launch the updated application without changing queue ownership.

## Workflow follow-up

- Merge only after explicit user authorization and a current passed CI gate; normal delivery then updates the production website.
- Synchronize and archive verified requirements after review.
