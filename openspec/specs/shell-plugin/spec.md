# shell-plugin Specification

## Purpose

Execute explicitly configured task commands or scripts after admission, preserving durable outcomes and coordinating process lifetime with resource ownership.

## Requirements

### Requirement: Explicit shell plan
An enabled shell plugin SHALL interpret only the running task snapshot's shell object. Exactly one nonempty array of nonempty strings, sh or src, SHALL be required; autocomplete SHALL be a boolean defaulting to false. Topic metadata SHALL NOT inject commands. Invalid plans SHALL fail visibly without launching work or releasing slots.

#### Scenario: Conflicting execution sources
- **WHEN** shell metadata contains both sh and src
- **THEN** the plugin records a validation failure and executes neither

### Requirement: Sequential native execution
The plugin SHALL run sh entries through an explicitly resolved native interpreter or execute src paths as native programs. Entries SHALL run in order and stop after the first launch failure or nonzero exit. Interpreter, arguments and working directory SHALL be recorded before launch. Paths SHALL NOT be implicitly shell-expanded.

#### Scenario: Second command fails
- **WHEN** the second of three sh entries returns nonzero
- **THEN** the first two outcomes are recorded and the third entry is not launched

### Requirement: Stable execution context
Task creation with shell metadata SHALL capture an absolute working directory, defaulting to the creating client's directory. Relative src paths SHALL resolve against it. Execution SHALL NOT depend on the daemon's own current directory. Environment inheritance and explicit overrides SHALL be documented and credentials SHALL NOT enter ordinary diagnostics.

#### Scenario: Client exits from another directory
- **WHEN** a task created in a project directory starts after its client exits
- **THEN** its relative script paths and commands use the captured project directory

### Requirement: Managed launch and recovery receipts
The plugin SHALL register managed work and persist launch intent before spawning. Duplicate event delivery SHALL NOT relaunch a recorded execution. If recovery cannot establish whether work launched or remains alive, it SHALL expose an uncertain state, retain slots, and require explicit resolution before another launch or completion.

#### Scenario: Crash around spawn
- **WHEN** the plugin crashes after launch intent but before a durable launch result
- **THEN** recovery does not blindly rerun the script or release the task's resources

### Requirement: Outcome and output inspection
Execution inspection SHALL show planned/running/exited/cancelled/uncertain status, entry outcomes and bounded stdout/stderr logs. A nonzero exit SHALL remain distinguishable from successful execution even if the task becomes completed. Task completed SHALL continue to mean released resource ownership.

#### Scenario: Failed command inspected
- **WHEN** a command exits with code 7
- **THEN** inspection retains that code and output independently of the queue task state

### Requirement: Automatic completion policy
With autocomplete true, confirmed final exit, including failure with no remaining process, SHALL request ordinary completion with one stable action identity. With autocomplete false, exit SHALL retain ownership. Cancellation SHALL follow the managed-work barrier. Live and recovered pending completion SHALL retry without relaunching work, retire after another caller completes the task, and use bounded fair request flow control.

#### Scenario: Failed work with autocomplete
- **WHEN** a command exits nonzero with autocomplete true
- **THEN** its failure outcome is retained and a validated completion request releases resources

#### Scenario: Recovered completion waits for another worker
- **WHEN** recovery finds confirmed stopped autocomplete work and another managed action temporarily blocks its completion
- **THEN** the task retains all slots until that action confirms stopped, and the plugin retries the same completion action until completion succeeds and successors are admitted

#### Scenario: Recovered work was already completed
- **WHEN** a recovered autocomplete action refers to a task that another caller already completed
- **THEN** recovery recognizes the terminal state without relaunching work or creating another logical completion

#### Scenario: Manual completion wins a live autocomplete race
- **WHEN** a live shell plugin confirms command exit and another caller completes its task before autocomplete succeeds
- **THEN** the live plugin confirms the terminal task state and retires that execution without restarting the plugin, repeating completion indefinitely, relaunching work or creating another completion event

#### Scenario: Sixteen commands finish together
- **WHEN** 16 admitted shell tasks exit after a shared release signal with autocomplete enabled
- **THEN** bounded fair protocol output completes each task once, preserves the plugin process without protocol failure or uncertain work, and makes all released slots reusable

### Requirement: Process-tree cancellation barrier
Timeout, manual completion, plugin disable and daemon shutdown SHALL coordinate termination of managed work and descendants. Resource release SHALL wait for confirmed termination; failure or uncertainty SHALL keep ownership and expose a recoverable error. Cancellation SHALL prevent later queued entries from launching.

#### Scenario: Script starts a descendant
- **WHEN** timeout expires while a command and its descendant use task resources
- **THEN** both are confirmed stopped before any successor receives those resources

### Requirement: Native optional execution
The plugin SHALL use native process supervision on Linux, macOS and Windows without requiring WSL. The core queue SHALL not require an interpreter. An unavailable configured interpreter or non-executable src SHALL produce a visible launch failure rather than silently choosing another execution mode.

#### Scenario: Missing interpreter
- **WHEN** sh is configured but its selected interpreter is unavailable
- **THEN** no command executes and the launch failure follows the configured autocomplete policy

### Requirement: Independent shell executable
The first-party shell plugin SHALL ship as an independent native binary in the common user plugin directory. `plugin enable shell` SHALL select it without requiring a CLI executable path or runtime-mode arguments. It SHALL use the public plugin protocol and retain existing task metadata, native containment, receipts and completion behavior.

#### Scenario: Enable packaged shell
- **WHEN** the user installs anyq and enables shell by name
- **THEN** a separate shell binary executes valid future running task plans without using the CLI as its plugin process

#### Scenario: Same plan in two databases
- **WHEN** two explicitly active queues use shell metadata with the same task name
- **THEN** each queue executes its own committed plan and retains its own outcomes and resource ownership
