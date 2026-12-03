# Proposal

## Why

A transient integration-test failure currently stops its CI job immediately.
Bounded automatic retries can recover from intermittent runner failures while
keeping persistent failures visible.

## What Changes

- Run every integration step at most three times in total, including the main
  matrix, native UI/screenshot/shell scenarios, desktop controllers and packages,
  SwiftUI, browser/website and installer checks, stopping on first success.
- Preserve live output and the final failure status; never retry cancellation.
- Retain failed native attempts' artifacts separately and start each graphical
  retry with a new session and isolated fixtures.
- Wait for observed native geometry changes and fresh exact rendered viewport
  measurements before serial decoration corrections, accounting for Wayland
  CSD/shadows; cover deferred resize with real native tests.
- Verify the retry runner through real subprocess scenarios on all three CI
  operating systems and document the retry policy.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `repository-delivery`: Bound automatic integration-step retries without
  weakening the required CI result.

## Impact

GitHub Actions integration workflows, the standard-library retry runner and its
process-boundary tests, the private native test transport/driver and acceptance
scenarios, and CI/test documentation. Builds, lint, ordinary unit tests and the
application's shipping behavior remain unchanged.
