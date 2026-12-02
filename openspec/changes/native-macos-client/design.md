# Design

## Context

See proposal.md. The existing observation controller is framework independent. Preferences, source resolution, observation and autolaunch already have typed Rust contracts. The desktop GUI is observation only.

## Goals / Non-Goals

**Goals:** Native Mac interaction and feature parity without duplicating queue or preference policy.

**Non-Goals:** Queue mutation controls, replacing the daemon, changing Linux/Windows presentation, public release signing or notarization.

## Decisions

- SwiftUI supplies views; AppKit owns NSWindow, NSStatusItem, a transient NSPopover, menus and the file picker. The status item never retains a menu: right-click presents NSMenu explicitly, avoiding macOS 27 menu interception. Escape and click-away close the popover. Its 320-point width and intrinsic SwiftUI content height avoid blank vertical padding; compact one-topic, empty and error states have explicit native geometry and screenshot coverage.
- Extract Controller, session, preference parsing and presentation into desktop/impl/runtime. Both composition roots inject existing typed ports. This keeps stale/generation/deadline behavior identical.
- Use a bundled Rust helper process with bounded JSONL transport and named observation/preference/autolaunch messages. A C ABI was considered but would introduce unsafe lifetime handling and a separate ABI. Transport routing is an outer adapter, never a replacement for typed business contracts. No human CLI output is parsed.
- The helper retains its immutable owner executable before observing and handles daemon start/run without initializing SwiftUI. The Swift application closes the helper input on termination and never stops the daemon.
- The application menu routes Command-Q to closing its interface windows and switching to accessory activation policy, removing Dock presence without terminating the menu-bar application or observation helper. Explicit main opening switches back to regular policy. The compact footer provides a localized power button for explicit application exit; explicit Quit in the application and context menus uses the same termination action without a keyboard shortcut. System termination remains handled by AppKit. Every exit preserves the independent daemon and queue ownership.
- Native topic selection keys use UTF-8 bytes. Swift's canonically equivalent String equality must not merge distinct canonical queue names; real-daemon fixtures verify both spellings independently.
- Preserve panel.toml and the canonical branded assets. Port the existing anyq panel composition and semantic tokens, rather than replacing them with default SwiftUI List/Form presentation. Keep the recessed branded topic sidebar, capacity bars, bordered summary cards, compact task table, separate details card, Plex typography, muted selected surfaces and both palettes. AppKit supplies window chrome, menus, focus, scrolling and file selection. A narrow window switches topic navigation into a menu.
- Compact topic rows are informational. Explicit Open window and a native status-item double click open the main window; activating the popover, clicking its contents, refreshing or pressing Return elsewhere must not restore, unminimize or raise the main window. Left mouse-down timestamps and screen positions identify successive status-item presses within the shorter of 200 milliseconds and the system double-click interval, with four-point movement tolerance. Both the status-button action and the transient popover close delegate feed the same handler: AppKit can reset clickCount when activation changes and consume the second press before the button sees it. Single clicks toggle immediately; the second press requests the main window directly, without a delayed gesture timer or inferred reopen action. Explicit closes use NSPopover.close to avoid re-entering the automatic-close handler. Escape, outside interactions and explicit window/menu actions clear the pending sequence. Dock reopen remains an explicit main-window action when no compact interaction is active.
- Compact opening remembers the previously active application. The popover's close delegate restores its focus for Escape and a single mouse-down on the status item, because AppKit can consume that click without dispatching the button action. Programmatic toggling also restores focus. Explicit main/settings opening clears this return target first; double clicks and outside clicks keep their respective explicit-open and ordinary system-focus behavior. Completing a double-click pair clears its recognition state, so the next independent single click is immediately usable. Duplicate delivery of the same mouse-down has a separate timestamp guard and cannot dispatch the action twice.
- When the context menu opens over the compact panel, the panel remains its key parent until menu tracking ends. Dismissal then returns focus and closes the panel; explicit main/settings actions clear the return target instead. This prevents a pending activation change from cancelling the native menu or raising the background main window.
- Native integration uses isolated real databases/owners and OS input. Test-only control hooks are compiled out of production. Screenshots use displayed WindowServer pixels, configured state, two clean launches, and explicit generate/verify modes with reviewed tracked PNGs. Existing Linux/Windows checks remain required.
- Linux desktop CI normalizes EC2 regional Ubuntu archives to the primary HTTPS archive before installing the existing dependency sets. Package suites, signing and all tests remain unchanged; this avoids the slow regional downloads observed during cross-platform acceptance.

## Risks / Trade-offs

- A helper crash disconnects the view: clear live status and offer reconnect; keep last snapshot visibly stale.
- SwiftUI rendering varies by macOS release: pin the screenshot host and retain actual/diff artifacts; package on supported Xcode hosts.
- Replacing the installed GUI can overlap clients: stop only the installed GUI/helper, preserve daemon identity and queue rows, and keep a rollback app bundle.

## Migration Plan

Build a separate native bundle with the existing application identity and preference path. Verify queue/owner preservation around installation. Keep Tauri packages for Linux and Windows; document both build paths. This PR is based on the branding PR and must not merge ahead of that dependency.
