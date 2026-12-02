# Tasks

## 1. Retry runner

- [x] 1.1 Implement the three-attempt command runner with live output and interruption handling; verify success, recovery, exhaustion and command-context preservation through real subprocess tests.

## 2. CI integration

- [x] 2.1 Wrap the main integration matrix's test/example commands, run the runner's regression suite directly on all three platforms, and document the policy; verify repository checks and Linux/macOS/Windows CI integration jobs pass.

Verified by CI runs 46929311459 and 46935143428, including all three main
integration jobs; the latter separately exposed the uncovered Wayland UI failure.

## 3. Complete integration coverage and native resize

- [x] 3.1 Preserve each failed attempt's artifact directory while keeping the three-attempt/interruption contract; verify through real subprocess regressions.
- [x] 3.2 Wrap all native UI, shell, package, controller, SwiftUI, website/browser and installer integration steps with no nested retries; verify workflow coverage and document fresh sessions, retained evidence and unchanged golden verification.
- [ ] 3.3 Await changed native geometry and two fresh exact rendered viewport sizes before serial corrections; add a gated real-native resize regression to desktop and shell scenarios, restore fixture dimensions and verify on Linux/macOS/Windows with existing screenshot goldens.

## 4. Verification

- [ ] 4.1 Run mandatory repository checks and the full CI suite, fix observed failures, and record a successful required CI passed run for the final PR implementation.
