# Website native browser goldens

Eight cases per platform cover desktop/mobile, English/Russian and light/dark
themes. Each case owns a new headed Chromium process, storage, locale, UTC clock,
viewport, media preference, scroll, focus and selection. Real controls and HTTP
resources verify logo/favicon theme switching, persistence and system changes.
Native browser contents are resized explicitly; 480 px viewport height leaves
room for browser controls on the smallest CI desktop. An emulated viewport alone
can extend beyond the visible native content area.

The pinned Playwright Chromium renders the built website on Linux, macOS and
Windows at the native primary-display scale. Pillow locates and crops the
displayed viewport from screen pixels using the browser's current render,
requiring a complete matching viewport under the comparison contract. This
avoids assumptions about asymmetric window frames and mobile-width clamping.
Browser render PNGs
are diagnostic references and never become goldens. Each golden must also match
a second independent clean browser capture. No region is masked.

The capture region is inset 16 CSS px from page edges to exclude native Chrome's
rounded viewport corners and system scrollbar edges. The logo and both appearance
controls must remain completely inside it; their complete bounds are asserted.
All pixels in that region are compared without masks or threshold exceptions.

The comparison uses threshold 0.01, excludes antialias-only differences and allows
zero changed pixels, including between independent runs. Verify fails for missing
or different PNGs without updating them. Generate creates review artifacts only:

```sh
gh workflow run ci.yml --ref codex/unify-anyq-logo -f website_goldens=true
```

Review generated PNGs before committing them. The normal CI gate always verifies.

The 24 reviewed files come from `6753a15` in
[the three-platform generator matrix](https://github.com/itzephir/anyq/actions/runs/46436763281).
All eight states per platform matched their independent clean repeats. Downloaded
ZIP digests matched the artifact metadata; evidence is recorded in
`openspec/changes/unify-anyq-logo/verification.md`.
