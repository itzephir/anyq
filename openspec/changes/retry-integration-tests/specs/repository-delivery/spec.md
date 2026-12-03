# Spec Delta

## MODIFIED Requirements

### Requirement: Separate CI categories
CI SHALL run a separate lint job only on Linux, and build-and-unit-tests and integration-tests natively on Linux, macOS, and Windows. Failure on one OS SHALL NOT cancel the others.

#### Scenario: One linter run
- **WHEN** a PR is created or updated
- **THEN** lint runs once on Linux while builds and tests run on three operating systems

#### Scenario: Integration failure
- **WHEN** an integration step fails on Windows after exhausting its automatic attempts
- **THEN** Windows integration fails while the other platforms continue their checks

## ADDED Requirements

### Requirement: Bounded integration retries
All integration steps, including native UI/shell/screenshots, controllers/packages, SwiftUI, website/browser and installers, SHALL use at most three total attempts, stopping on first success. CI SHALL stream output, identify attempts, and preserve final failure status. Cancellation or signals SHALL stop without retrying. Builds, lint, ordinary unit tests and the retry runner's own contracts SHALL retain direct execution.

#### Scenario: Immediate success
- **WHEN** an integration step succeeds on its first attempt
- **THEN** it succeeds without a second execution

#### Scenario: Transient failure
- **WHEN** an integration step fails and a later attempt succeeds within three total attempts
- **THEN** the step succeeds and subsequent integration steps continue
- **AND** logs retain output from every attempt

#### Scenario: Persistent failure
- **WHEN** an integration step fails three consecutive times
- **THEN** it stops with the third attempt's failure status and the integration job fails
- **AND** no fourth attempt runs and CI passed cannot succeed

#### Scenario: Interrupted execution
- **WHEN** an integration command is interrupted or terminated by a signal
- **THEN** the step stops without starting another attempt and reports failure

#### Scenario: Native integration retry
- **WHEN** a native UI or shell integration attempt fails
- **THEN** its failed artifacts remain available under its attempt number
- **AND** the next attempt starts a fresh graphical session and isolated fixture
- **AND** nested retries cannot multiply the three-attempt limit

#### Scenario: Persistent visual difference
- **WHEN** screenshot verification differs from the reviewed goldens on every attempt
- **THEN** the step fails and preserves actual/diff evidence without updating goldens

### Requirement: Observed native viewport setup
Native UI setup SHALL wait for requested window geometry to be applied and the rendered viewport to match its exact fixture dimensions. Deferred native resize SHALL NOT consume immediate stale correction attempts or permit a wrong-sized viewport to pass. Inability to obtain the exact viewport within the setup deadline SHALL fail the test.

#### Scenario: Delayed native resize
- **WHEN** a native window continues reporting its previous size until a fixture-controlled gate opens
- **THEN** setup waits for the applied resize and exact rendered viewport before continuing
- **AND** the scenario exercises the real application and restores its original viewport on every supported desktop platform
