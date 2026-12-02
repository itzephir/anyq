# Tasks

## 1. Shared observation and native bridge

- [x] 1.1 Extract the existing desktop runtime and verify controller, architecture and existing desktop tests still pass.
- [x] 1.2 Add the bundled Rust observation helper and protocol documentation; verify real-process integration covers updates, source switching, persistence, malformed input and owner survival.

## 2. Native macOS application

- [x] 2.1 Implement SwiftUI browsing, details, source/settings, EN/RU and both themes with AppKit lifecycle; verify the native package builds and integration exercises the real daemon.
- [x] 2.2 Add reproducible native screenshot and OS-input acceptance with reviewed PNG goldens; verify two clean renders and separate generate/verify modes in required CI.
- [x] 2.3 Package canonical adaptive branding and bundled plugins; verify installed app signature, resources, owner and queue preservation.

## 3. Delivery

- [x] 3.1 Run required local checks and current-head CI, document evidence and open a separate reviewable PR without merging it.

## 4. Preserve product design and independent compact interaction

- [x] 4.1 Restore the existing anyq design system in native main, compact and settings views: semantic palettes, Plex typography, topic usage, summary cards, task table and details; verify both themes and narrow layouts with reviewed native goldens.
- [x] 4.2 Keep compact activation and interaction independent of the main window, including topic rows and keyboard input; verify real OS clicks with the main window closed, minimized and behind another application, and retain an explicit Open window action.
- [x] 4.3 Run required checks, regenerate and independently verify native screenshots, update the existing PR and install the verified native app without changing the owner or queue.
- [x] 4.4 Replace slow EC2 Ubuntu mirrors in Linux CI prerequisites with Ubuntu's primary HTTPS archive and verify the same package and native-shell checks on fresh runners.

## 5. Separate window dismissal from application exit

- [x] 5.1 Make Command-Q close the interface windows while keeping the regular Dock application, menu-bar popover, helper and daemon running; provide a localized explicit Quit action in the compact footer and verify both paths through real OS input in test and production bundles.
- [x] 5.2 Review deterministic replacement compact screenshots in both themes, run required checks and CI, update the PR and install the app while preserving the running owner and queue.

## 6. Immediate status-item gestures and menu-bar-only dismissal

- [x] 6.1 Recognize only fast status-item pairs within 200 ms (or a shorter system double-click interval) and handle them immediately even when popover activation resets AppKit's click count or consumes the second press; keep separate single clicks independent of main-window reopening. Preserve menu-bar-only Command-Q and explicit main opening restoring Dock presence. Cover native input without preclassified double-click metadata and production lifecycle boundaries.
- [x] 6.2 Verify the existing native screenshot baseline and required checks, update the PR and install the corrected bundle with the same daemon and queue.
