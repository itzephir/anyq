# Proposal

## Why

The main CI run failed in the GNOME Wayland shell scenario while waiting for the first native close to hide the main window. The failure artifact shows that the window already had focus and received Alt+F4, but GNOME never emitted its startup-complete message or sent a native close request. The fixture currently treats the Wayland socket and D-Bus name as readiness even though GNOME enables normal keybindings later.

## What Changes

- Wait for GNOME's observable startup-complete message before dismissing the initial overview or launching the native test application.
- Configure the fixture's native close shortcut explicitly, alongside its existing monitor/move shortcuts.
- Verify the existing real native shell scenarios on all supported hosts and require two independent clean Wayland sessions in CI, retaining both reports.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. This change repairs test synchronization and does not change application behavior; specification deltas are skipped.

## Impact

Only native shell test tooling, its CI invocation and verification documentation change. Existing timeouts, native OS input, visibility/owner assertions and screenshot comparison remain the verification boundary.
