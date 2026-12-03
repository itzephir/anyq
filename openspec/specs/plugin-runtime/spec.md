# plugin-runtime Specification

## Purpose

Run explicitly enabled local extensions against committed events while retaining queue validation, durable progress and visible recovery behavior.

## Requirements

### Requirement: Explicit plugin registration
`plugin enable NAME` SHALL enable a catalog binary for every active and subsequently started owner. `plugin list` SHALL expose user-wide installation/enablement, `plugin disable NAME` SHALL change it, and `plugin status NAME` SHALL expose queue-local progress/errors. Enablement SHALL survive restart; progress SHALL remain queue-local. Metadata SHALL NOT imply enablement. Resolution SHALL preserve absolute invocation paths and symbolic links.

#### Scenario: Metadata without plugin
- **WHEN** a task contains shell metadata but shell has not been enabled
- **THEN** no command runs and queue ownership follows ordinary rules

#### Scenario: New owner after global enablement
- **WHEN** a custom queue is explicitly started after a plugin was globally enabled
- **THEN** that owner uses the enabled binary without another enable command

#### Scenario: Virtual environment executable
- **WHEN** an explicitly enabled plugin uses a virtual environment interpreter through its symbolic link, either explicitly or through PATH
- **THEN** the plugin runs with that interpreter's environment before and after daemon restart

### Requirement: Versioned executable protocol
Plugins SHALL use protocol version 3 with JSON-lines handshake, subscriptions, deliveries, acknowledgements, requests and results. Host messages larger than a physical line SHALL use consecutive validated chunks and be reassembled completely before processing. Physical lines and plugin-originated messages SHALL remain bounded at 16 MiB. Incompatible, malformed or unresponsive plugins SHALL fail visibly without blocking the queue. Stderr SHALL remain diagnostic output.

#### Scenario: Incompatible plugin
- **WHEN** a plugin announces an unsupported protocol version
- **THEN** status reports incompatibility and no event is treated as acknowledged

#### Scenario: Snapshot exceeds one physical frame
- **WHEN** a valid subscribed event snapshot exceeds 16 MiB
- **THEN** the consumer receives the complete original snapshot through bounded ordered chunks and can acknowledge it and process later events without a protocol failure

#### Scenario: Interrupted chunk sequence
- **WHEN** a chunk sequence is incomplete, out of order, inconsistent or interrupted by another frame
- **THEN** the receiver rejects it without treating a partial snapshot as a delivery

#### Scenario: Large delivery replay
- **WHEN** an executable exits before acknowledging a large event and reconnects
- **THEN** the host retransmits the complete event with its original identity before delivering subsequent subscribed events

### Requirement: Durable per-plugin delivery
Each subscribed plugin SHALL have independent persisted delivery state for each queue identity. First enable for a queue SHALL begin with future committed events; restart SHALL resume its previous position. An event SHALL remain pending until acknowledged completely, including when transported in chunks. Unacknowledged events SHALL be retried with bounded backoff and visible failure state, preserving identity and the full original snapshot.

#### Scenario: Independent consumers
- **WHEN** one plugin fails to acknowledge a running event and another succeeds
- **THEN** only the failed consumer retries that event and unrelated queue requests remain usable

#### Scenario: Equal task names in two databases
- **WHEN** two queues contain a task named build and use the same globally enabled plugin
- **THEN** their deliveries, state, timers, managed work and completion receipts remain independent

### Requirement: Replay-safe plugin actions
Plugins SHALL receive event/action IDs usable as durable receipt keys. Queue capability requests SHALL deduplicate repeated action IDs and reject conflicting reuse. The runtime SHALL NOT claim exactly-once external side effects or automatically repeat an ambiguously started non-idempotent action.

#### Scenario: Lost completion response
- **WHEN** a plugin repeats the same completion action after losing its response
- **THEN** the original durable result is returned without duplicate completion or successor transitions

### Requirement: Narrow queue capabilities
Plugins SHALL access queue state and request completion through validated typed operations. They SHALL NOT receive database handles or bypass admission, canonical identity or completion invariants. Capability access SHALL be limited to the enabled plugin's declared needs.

#### Scenario: Invalid completion
- **WHEN** a plugin requests ordinary completion of a queued task
- **THEN** it receives a domain error and no task or resource changes

### Requirement: Persistent plugin state and timers
Enabled plugins SHALL have namespaced durable state and timers addressed by stable action IDs. Timer deadlines SHALL survive restart; overdue timers SHALL become eligible after recovery. Each live session SHALL traverse due timers fairly so requeueing a blocked timer cannot starve other due timers. No timer execution SHALL be promised while the daemon is stopped. Acknowledgement, state and requested timer changes SHALL commit together.

#### Scenario: Restart after deadline
- **WHEN** the daemon restarts after a saved plugin deadline
- **THEN** the plugin receives the original due timer without resetting its deadline

#### Scenario: Blocked overdue timer
- **WHEN** a plugin repeatedly preserves an overdue timer because managed completion cannot confirm stopped and other independent timers are due
- **THEN** the other timers are delivered and can complete their tasks while the blocked task retains every slot and its original deadline

### Requirement: Existing-only background recovery
Starting a default owner automatically or a custom owner explicitly on a complete current queue SHALL resume globally enabled plugin delivery and timers without another queue request. Background recovery SHALL NOT create or migrate missing, uninitialized, legacy or incompatible custom storage. Such storage SHALL leave lifecycle and observation sessions available until ordinary queue initialization succeeds.

#### Scenario: Observation starts the owner after a deadline
- **WHEN** an observation client starts the current default owner of a complete schema-6 queue with a globally enabled plugin and overdue persisted timer
- **THEN** the original timer becomes eligible without another queue RPC and completion receipts and uncertain-work barriers still apply

#### Scenario: Observation of legacy or incomplete storage
- **WHEN** an explicitly started custom owner addresses missing, empty, schema-2/3/4/5 or incomplete schema-6 storage
- **THEN** background startup leaves selected storage unchanged and lifecycle and observation remain available without triggering creation, upgrade or repair

#### Scenario: Disabled recovery preserves state
- **WHEN** an owner starts after a globally disabled plugin's saved deadline
- **THEN** that plugin does not launch and its cursor, state, receipts and original deadline remain saved

### Requirement: Managed execution completion barrier
A plugin SHALL be able to register managed execution against a running task before launching work. Completion requests SHALL require that execution to report stopped before releasing slots. Cancellation failure or uncertain execution state SHALL retain ownership and expose a recoverable error. Pending launch and completion SHALL be serialized for the same task.

#### Scenario: Completion races launch
- **WHEN** completion arrives while managed launch is pending
- **THEN** launch is prevented or execution is confirmed stopped before resource release

### Requirement: Disable and daemon shutdown
Disabling a plugin SHALL pause its deliveries and timers without deleting receipts or silently completing tasks. Disabling or stopping a plugin with managed execution SHALL first resolve cancellation; failure SHALL retain ownership and show the blocked execution. Daemon shutdown SHALL follow the same managed-work barrier.

#### Scenario: Disable active worker
- **WHEN** a managed worker cannot confirm process termination during disable
- **THEN** the task retains all slots and status explains why shutdown or disable remains unresolved

#### Scenario: Client transaction blocks background storage
- **WHEN** a live queue transaction holds the database beyond the ordinary lock timeout
- **THEN** the background host waits without terminating the daemon, retries only pre-mutation lock acquisition and stops waiting when owner shutdown requires cancellation without releasing committed task ownership

### Requirement: Observable bounded failures
Plugin status SHALL expose enabled/running state, delivery lag, last failure, active timers and unresolved actions. Physical protocol lines, plugin-originated messages, response times and retained diagnostics SHALL be bounded. Complete host snapshots SHALL NOT be truncated to fit a physical line. Stored metadata, credentials and script output SHALL not be copied into ordinary status or logs by default.

#### Scenario: Plugin floods output
- **WHEN** a plugin exceeds protocol or diagnostic limits
- **THEN** it is isolated with a visible error and other clients and plugins remain responsive
