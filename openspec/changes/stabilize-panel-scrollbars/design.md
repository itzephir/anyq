# Design

## Decisions

The custom 10 px scrollbars occupy layout space. Use `scrollbar-gutter: stable`
on the main content and topic list instead of compensating individual cards.
At the mobile breakpoint, reserve the document gutter and retain a horizontal
scrollbar track for the topic strip; its transparent track avoids a visible empty
control when there is no overflow. Content continues to scroll normally.

The native test uses the real primary queue and actual selection/filter controls.
Record horizontal bounds before and after task details introduce overflow at
desktop and narrow viewports, then repeat for sidebar filtering. Assert both
that overflow actually changes and that relevant bounds stay identical.
Existing light/dark EN/RU main, details and narrow screenshot cases provide
reviewed visual coverage from two independent clean runs per state.

## Delivery

Generate and review replacement PNGs on Linux/macOS/Windows, require the current
CI gate, and replace the locally installed signed application. Merge only after
explicit authorization.
