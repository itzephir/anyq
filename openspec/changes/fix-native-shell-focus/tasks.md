# Tasks

## 1. GNOME fixture readiness

- [x] 1.1 Wait for the compositor startup-complete marker, configure Alt+F4 explicitly, and require two isolated Wayland sessions in CI; verify shell syntax and document the readiness contract and retained failure evidence in docs/DESKTOP-VERIFICATION.md.

## 2. Integration verification

- [x] 2.1 Run all mandatory repository checks, obtain a current-head CI pass with every native/screenshot profile, and verify a second independent clean Wayland session with retained artifacts.
