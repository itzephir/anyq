# repository-delivery Specification

## Purpose

Changes pass separate verifiable CI stages; the default branch accepts them only through a PR with a current successful result for all required checks.

## Requirements

### Requirement: Separate CI categories
CI SHALL run a separate lint job only on Linux, and build-and-unit-tests and integration-tests natively on Linux, macOS, and Windows. Failure on one OS SHALL NOT cancel the others.

#### Scenario: One linter run
- **WHEN** a PR is created or updated
- **THEN** lint runs once on Linux while builds and tests run on three operating systems

#### Scenario: Integration failure
- **WHEN** an integration step fails on Windows after exhausting its automatic attempts
- **THEN** Windows integration fails while the other platforms continue their checks

### Requirement: Required aggregate status
The final CI passed SHALL run after all categories and pass only when every category succeeds. Failure, cancelled, and skipped SHALL NOT produce a successful final status.

#### Scenario: Skipped job
- **WHEN** any required job is skipped or cancelled
- **THEN** the final CI passed does not permit merging

### Requirement: Default branch protection
GitHub SHALL require a PR and current successful CI passed from GitHub Actions before merging into the default branch, including for administrators. Force pushes and default branch deletion SHALL be forbidden; PR discussions SHALL be resolved before merge.

#### Scenario: CI did not pass
- **WHEN** a PR lacks a current successful CI passed
- **THEN** GitHub blocks merging into the default branch

#### Scenario: Direct push
- **WHEN** an administrator attempts to push directly to the default branch or force-push
- **THEN** GitHub rejects bypassing the configured PR/CI workflow

### Requirement: Repository and interface language policy
Repository documentation, specifications, instructions, and code comments SHALL be written in English. Websites and other graphical interfaces SHALL support English (`en`) and Russian (`ru`). The CLI SHALL remain English-only without language selection or translations. Localization resources and language-specific test fixtures SHALL be allowed to contain Russian. AGENTS.md and OpenSpec context SHALL carry the same policy.

#### Scenario: Contributor writes new content
- **WHEN** a contributor adds documentation, specifications, instructions, comments, or interface content
- **THEN** repository prose and CLI content are English, graphical interface content supports EN/RU, and Russian is confined to localization or language-specific fixtures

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
