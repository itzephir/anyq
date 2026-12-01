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
