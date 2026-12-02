# Proposal

## Why

A transient integration-test failure currently stops its CI job immediately.
Bounded automatic retries can recover from intermittent runner failures while
keeping persistent failures visible.

## What Changes

- Run each test and example step in the main integration-tests matrix at most
  three times in total, stopping as soon as it succeeds.
- Preserve live output and the final failure status; never retry cancellation.
- Verify the retry runner through real subprocess scenarios on all three CI
  operating systems and document the retry policy.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `repository-delivery`: Bound automatic integration-step retries without
  weakening the required CI result.

## Impact

The main GitHub Actions integration-tests job, a Python standard-library retry
runner and its process-boundary tests, and CI documentation. Other CI categories
and application runtime behavior remain unchanged.
