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
Each test or example step in the main integration-tests matrix SHALL run at most three times in total, stopping on its first success. CI SHALL stream output, identify attempts, and preserve the final failure status when all attempts fail. Cancellation or signal termination SHALL stop without retrying. Other CI categories SHALL retain their existing execution policy.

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
