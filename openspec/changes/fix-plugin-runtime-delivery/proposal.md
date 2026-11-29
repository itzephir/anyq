# Proposal

## Why

A repeatedly blocked overdue timer starves independent deadlines. Valid committed event snapshots can exceed the plugin frame limit and exhaust delivery retries, permanently blocking subsequent events for that consumer.

## What Changes

- Rotate fairly through due timers while preserving their original deadlines, durable identities and managed-work barriers.
- Deliver large host messages through bounded JSON-lines chunks without truncating snapshots, advancing cursors early or increasing plugin-output limits.
- **BREAKING**: advance the plugin protocol to version 3 and update bundled consumers and the observer example to reassemble chunked host messages.
- Add native CLI/daemon/executable integration regressions for starvation, complete large snapshots, replay and subsequent delivery.
- Synchronize protocol, catalog, schema and implementation-status documentation with current behavior. Do not change package versions, create a tag or prepare a release.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `plugin-runtime`: fair overdue timer delivery, complete chunked host messages and current name-only global registration.

## Impact

Plugin scheduling, wire framing, native process output, first-party plugin input, test fixtures and developer documentation change. External plugins must implement protocol 3 host-message reassembly. Queue admission, persisted timer deadlines and database schemas remain unchanged.
