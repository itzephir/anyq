# Design

## Context

See proposal.md for the failing boundary. Main run [46321266486](https://github.com/itzephir/anyq/actions/runs/46321266486) has no `GNOME Shell started at` message; the passing PR run [46319856306](https://github.com/itzephir/anyq/actions/runs/46319856306) has it before the first native close. The failed Wayland trace records keyboard focus followed by Alt+F4, with no `xdg_toplevel.close` event.

In GNOME 46.2, [main.js](https://github.com/GNOME/gnome-shell/blob/46.2/js/ui/main.js) switches action mode from NONE to NORMAL and writes that message in the startup-complete handler. Its session-manager readiness notification runs earlier. [windowManager.js](https://github.com/GNOME/gnome-shell/blob/46.2/js/ui/windowManager.js) filters keybindings while action mode is NONE.

## Goals / Non-Goals

**Goals:** Send native input only after the compositor finishes startup, with the fixture owning the shortcuts used by its scenarios.

**Non-Goals:** Change application lifecycle, replace native close input, alter screenshot goldens, or relax existing assertions and deadlines.

## Decisions

- Focus the outer nested stage as before, then poll its captured log for the startup-complete message with a bounded 30-second deadline. Send Escape and launch the application only afterwards. This also prevents the scenario's initial Escape or application mapping from interfering with startup animation. Waiting only for application focus is insufficient: focus was already present in the failing trace.
- Set the close shortcut to Alt+F4 in the private GNOME configuration. Keep actual xdotool input and the application's visibility/exit assertions; do not call an application close hook or GNOME Eval.
- Run the Wayland job's full native scenario twice, with a fresh D-Bus/Xvfb session and mktemp runtime/configuration directories each time. Retain both reports in separate artifact subdirectories and stop on the first failure. This proves repeated startup without retrying a failed scenario. Verify the complete CI matrix; test-tooling changes need no new product capability or screenshot baseline.

## Risks / Trade-offs

- The readiness marker belongs to the supported GNOME implementation → retain the GNOME log as an artifact and fail explicitly if the marker does not arrive; re-evaluate the marker when updating the supported host.
- Startup might fail independently of readiness synchronization → the fixture must fail at startup with its logs rather than retrying native actions or claiming success.
