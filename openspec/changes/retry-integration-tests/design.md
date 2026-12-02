# Design

## Context

The main workflow has a dedicated integration-tests matrix with Python 3.12 on
Linux, macOS and Windows. Its Cargo suites, Python process tests and runnable
examples currently execute directly. See proposal.md for motivation.

## Goals / Non-Goals

**Goals:** Apply the same bounded policy to every test/example step, preserve
ordinary process arguments, environment, working directory and live output, and
retain the existing required CI gate.

**Non-Goals:** Rerunning entire jobs, retrying builds or prerequisites, changing
individual test semantics, or extending retries to other CI categories.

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
- Wrap each existing test/example command in the integration-tests job. Keep
  build and system prerequisite commands direct. Run retry-runner process tests
  directly before those steps on every OS so a broken retry contract fails CI.
- Use deterministic child commands with isolated attempt records to verify first
  success, recovery on attempts two and three, the hard limit, final exit status,
  interruption, output and argument/environment/working-directory preservation.

## Risks / Trade-offs

- [Transient failures become green] → Keep every failed attempt in live logs;
  persistent failures still fail the required gate.
- [Retries consume more job time] → Retry only failed steps, with no delay, and
  retain the existing 15-minute job timeout.
- [A failed suite leaves external state] → Keep existing fixture ownership and
  cleanup; the wrapper does not change application state or terminate daemons.
