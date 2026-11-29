## MODIFIED Requirements

### Requirement: Explicit plugin registration
`plugin enable NAME` SHALL enable an independently installed user-wide executable by name. `plugin list`, `plugin status NAME` and `plugin disable NAME` SHALL expose lifecycle and pending/error state. Enablement SHALL persist across daemon restart and apply across active owners, while progress remains queue-local. Unknown metadata SHALL NOT enable plugins implicitly.

#### Scenario: Metadata without plugin
- **WHEN** a task contains shell metadata but shell has not been enabled
- **THEN** no command runs and queue ownership follows ordinary rules

#### Scenario: Name-only catalog registration
- **WHEN** the user enables an installed plugin by name
- **THEN** active queue owners adopt the shared policy without resetting their independent cursors, state or timers

#### Scenario: New owner after global enablement
- **WHEN** a custom queue is explicitly started after a plugin was globally enabled
- **THEN** that owner uses the enabled binary without another enable command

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

### Requirement: Durable per-plugin delivery
Each subscribed plugin SHALL have independent persisted delivery state for each queue identity. First enable for a queue SHALL begin with future committed events; restart SHALL resume its previous position. An event SHALL remain pending until acknowledged completely, including when transported in chunks. Unacknowledged events SHALL be retried with bounded backoff and visible failure state, preserving identity and the full original snapshot.

#### Scenario: Independent consumers
- **WHEN** one plugin fails to acknowledge a running event and another succeeds
- **THEN** only the failed consumer retries that event and unrelated queue requests remain usable

#### Scenario: Equal task names in two databases
- **WHEN** two queues contain a task named build and use the same globally enabled plugin
- **THEN** their deliveries, state, timers, managed work and completion receipts remain independent

#### Scenario: Large delivery replay
- **WHEN** an executable exits before acknowledging a large event and reconnects
- **THEN** the host retransmits the complete event with its original identity before delivering subsequent subscribed events

### Requirement: Persistent plugin state and timers
Enabled plugins SHALL have namespaced durable state and timers addressed by stable action IDs. Timer deadlines SHALL survive restart; overdue timers SHALL become eligible after recovery. Each live session SHALL traverse due timers fairly so requeueing a blocked timer cannot starve other due timers. No timer execution SHALL be promised while the daemon is stopped. Acknowledgement, state and requested timer changes SHALL commit together.

#### Scenario: Restart after deadline
- **WHEN** the daemon restarts after a saved plugin deadline
- **THEN** the plugin receives the original due timer without resetting its deadline

#### Scenario: Blocked overdue timer
- **WHEN** a plugin repeatedly preserves an overdue timer because managed completion cannot confirm stopped and other independent timers are due
- **THEN** the other timers are delivered and can complete their tasks while the blocked task retains every slot and its original deadline

### Requirement: Observable bounded failures
Plugin status SHALL expose enabled/running state, delivery lag, last failure, active timers and unresolved actions. Physical protocol lines, plugin-originated messages, response times and retained diagnostics SHALL be bounded. Complete host snapshots SHALL NOT be truncated to fit a physical line. Stored metadata, credentials and script output SHALL not be copied into ordinary status or logs by default.

#### Scenario: Plugin floods output
- **WHEN** a plugin exceeds protocol or diagnostic limits
- **THEN** it is isolated with a visible error and other clients and plugins remain responsive
