# Website native browser goldens

Eight cases per platform cover desktop/mobile, English/Russian and light/dark
themes. Each case owns a new headed Chromium process, storage, locale, UTC clock,
viewport, media preference, scroll, focus and selection. Real controls and HTTP
resources verify logo/favicon theme switching, persistence and system changes.

The pinned Playwright Chromium renders the built website on Linux, macOS and
Windows. Pillow captures the displayed viewport; the capture must first match
the browser's current render under the comparison contract. Browser render PNGs
are diagnostic references and never become goldens. Each golden must also match
a second independent clean browser capture. No region is masked.

The comparison uses threshold 0.01, excludes antialias-only differences and allows
zero changed pixels, including between independent runs. Verify fails for missing
or different PNGs without updating them. Generate creates review artifacts only:

```sh
gh workflow run website-ui.yml --ref codex/unify-anyq-logo -f mode=generate
```

Review generated PNGs before committing them. The normal CI gate always verifies.
