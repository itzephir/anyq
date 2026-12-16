# Design

## Context

AppKit currently draws a titled frame above a SwiftUI content view. The screenshot fixtures size and capture the usable content area.

## Goals / Non-Goals

Preserve native window behavior and the existing content layout. Keep the system frame, status bar and other windows unchanged.

## Decisions

- Retain the titled window and its semantic title. Extend the content under a transparent title bar and hide the title and separator. A borderless window would require custom window controls and dragging.
- Extend only background fills and the column divider into the top safe area. Let AppKit reserve space for controls as title bar heights vary.
- Capture the entire content view, including the newly exposed top, at the configured viewport size. Verify the panel colors, column boundaries and system buttons in reviewed WindowServer screenshots.

## Risks / Trade-offs

A different title bar height or a layout switch can leave a gap or obscure controls. Check the actual title area and control geometry at both widths in each appearance.
