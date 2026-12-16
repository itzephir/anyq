# Proposal

## Why

The gray macOS title bar breaks the continuity of the two panels and repeats the anyq name already shown in navigation.

## What Changes

- Extend the main window backgrounds to the top edge in wide and narrow layouts, in both themes.
- Hide the centered title and horizontal seam while preserving native window buttons and dragging.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `desktop-queue-panel` gains a continuous top edge in the native macOS main window.

## Impact

Only the SwiftUI main view, its AppKit window and native acceptance coverage change. Settings, the popover, other platforms and queue behavior stay unchanged.
