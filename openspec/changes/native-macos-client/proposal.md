# Proposal

## Why

The macOS client should use native windows, controls and menu-bar behavior. The current webview shell also loses left-click popover access on macOS 27 because of its tray adapter.

## What Changes

- Add a SwiftUI macOS application hosted by AppKit windows and an anchored transient popover.
- Keep Command-Q as window dismissal into a menu-bar-only application; explicit main-window opening restores Dock presence. Provide immediate native status-item double-click opening and explicit compact exit without stopping the queue owner.
- Share the existing Rust observation controller and preferences through a bundled, bounded JSONL helper; retain the existing daemon and queue semantics.
- Keep the Tauri client available for Linux and Windows.
- Build signed native app bundles with the canonical adaptive icon and test real native interaction and reviewed screenshots.
- Keep cross-platform acceptance reliable by using Ubuntu's primary HTTPS archive for affected Linux CI prerequisites without changing dependency sets or checks.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `desktop-queue-panel`: require a native SwiftUI/AppKit macOS client with separate left-click popover and right-click menu behavior.

## Impact

New apps/macos Swift package and Rust helper; shared desktop runtime extraction; native macOS packaging and CI acceptance. No queue schema or protocol change. This PR is stacked on the separate branding/scrollbar PR.
