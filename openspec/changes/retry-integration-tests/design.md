# Design

## Context

The main integration matrix already uses a three-attempt wrapper, but reusable
desktop, native macOS, distribution and website workflows still invoke their
integration commands directly. The Wayland native driver can read an old
viewport before a requested resize has been applied. See proposal.md for scope.

## Goals / Non-Goals

**Goals:** Apply the same bounded policy to every test/example step, preserve
ordinary process arguments, environment, working directory and live output, and
retain the existing required CI gate.

**Non-Goals:** Rerunning entire jobs, retrying builds/lint/ordinary unit tests,
changing reviewed goldens, or changing the shipping UI.

## Decisions

- Use a small Python standard-library command wrapper, avoiding another GitHub
  Action dependency and shell-specific loops. Invoke an argument list directly
  without a shell so Cargo and Python commands work identically across platforms.
- Interpret the limit as three total attempts (the initial run plus two retries).
  Stop immediately on success and return the final command exit code otherwise.
  Print attempt numbers and inherit standard streams for ordinary CI logs.
- Do not retry negative signal return codes, conventional interruption statuses
  130/143, or the Windows Ctrl+C status. Map Unix signals to shell exit statuses;
  handle KeyboardInterrupt as 130. Existing job timeouts remain the overall bound.
- Wrap all integration commands across reusable workflows. Wrap the complete
  D-Bus/display/compositor session rather than its inner test process; GNOME's
  two independent sessions remain one retry unit. Never nest retry wrappers.
  Keep builds/prerequisites and ordinary unit tests direct. The retry runner's
  own process contract suite stays direct on every OS.
- An optional artifact-directory argument moves failed output into sibling
  attempt directories before another execution. Artifact uploads include those
  directories as well as a successful attempt's ordinary output. Tests verify
  failed evidence survives and subsequent attempts receive a fresh directory.
- Native resize prepares focus/decorations/position while preserving size, then
  measures stable geometry. An already correct viewport retains its native size.
  Otherwise serial size corrections wait for changed native geometry and two
  fresh stable viewport readings. Native rectangle dimensions are not an equality
  target because Wayland CSD/shadows make them larger than the viewport. Every
  request and observation remains within the setup deadline.
- A private file gate defers actual native resizing while the driver observes
  the old geometry. Real desktop and shell scenarios release it only after
  several observations, then require the exact viewport and restore the fixture.
  The gate and transport changes are feature-gated out of shipping builds.
- Use deterministic child commands with isolated attempt records to verify first
  success, recovery on attempts two and three, the hard limit, final exit status,
  interruption, output and argument/environment/working-directory preservation.

## Risks / Trade-offs

- [Transient failures become green] → Keep every failed attempt in live logs;
  persistent failures still fail the required gate.
- [Retries consume more job time] → Retry only failed steps, with no backoff, and
  retain existing job timeouts as the total bound.
- [A failed suite leaves external state] → Keep existing fixture ownership and
  cleanup; the wrapper does not change application state or terminate daemons.
