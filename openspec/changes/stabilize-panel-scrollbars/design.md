# Design

## Decisions

The custom 10 px scrollbars occupy layout space. Retain a vertical scrollbar
track with `overflow-y: scroll` on the main content and topic list. The native
Linux WebKit does not reserve space with `scrollbar-gutter: stable`; the real
boundary test reproduced the original 10 px shift with that property. At the
mobile breakpoint, retain the document's vertical track and the topic strip's
horizontal track. Tracks are transparent and only acquire a thumb when content
overflows. Content continues to scroll normally.

The native test uses the real primary queue and actual selection/filter controls.
Record horizontal bounds before and after task details introduce overflow at
desktop and narrow viewports, then repeat for sidebar filtering. The narrow
fixture filters to one visible task so it fits before selection on the smallest
CI display; both viewports are 620 px tall. Assert both
that overflow actually changes and that relevant bounds stay identical.
Existing light/dark EN/RU main, details and narrow screenshot cases provide
reviewed visual coverage from two independent clean runs per state.

## Delivery

Generate and review replacement PNGs on Linux/macOS/Windows, require the current
CI gate, and replace the locally installed signed application. Merge only after
explicit authorization.
