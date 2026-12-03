# desktop-queue-panel Specification

## Purpose

Let users observe one local anyq queue through a small desktop window and a
system-panel entry, with explicit database selection and visible freshness.

## Requirements

### Requirement: Topic browsing
The panel SHALL list every topic in the observed database, including empty topics, with its name, occupied slots, capacity, and queued-task count. Users SHALL be able to search topic names and select a topic. Selection and searching SHALL preserve queue state and resource ownership.

#### Scenario: Empty topic
- **WHEN** a topic has capacity two and no current tasks
- **THEN** it remains visible with zero occupied slots and zero queued tasks

#### Scenario: Find and select a topic
- **WHEN** a user searches for an existing topic and selects it
- **THEN** the panel shows that topic's current queue without changing any tasks or topics

### Requirement: Current task inspection
A selected topic SHALL show only queued and running tasks in registration order. Users SHALL be able to search current task names and inspect a task's canonical identity, state, complete topic membership, saved autostart default, and explicit stop status. Running SHALL mean acquired resource slots, without claiming external execution progress or success.

#### Scenario: Task requires several topics
- **WHEN** a user selects a running task linked to cpu and repo
- **THEN** details show both topics and acquired ownership without implying that an external process is alive

#### Scenario: Stopped predecessor
- **WHEN** a stopped queued task precedes another task
- **THEN** the queue preserves registration order and details identify its explicit stop status

#### Scenario: Task leaves current queue
- **WHEN** a selected task is completed by another client and a fresh snapshot arrives
- **THEN** it leaves the current queue and its previous details are cleared or explicitly identified as no longer current

### Requirement: Observation-only controls
The panel SHALL expose browsing, search, refresh, window navigation, and panel preferences. It SHALL NOT expose task/topic creation, linking, start, completion, capacity/autostart edits, queue pause, daemon stop, or execution controls. Opening, closing, searching, refreshing, and switching databases SHALL NOT mutate queue entities or release ownership.

#### Scenario: Inspect with autocreate enabled
- **WHEN** shared task.autocreate and topic.autocreate are enabled and the panel browses or refreshes
- **THEN** no missing task or topic is created and no queued task is admitted by observation

### Requirement: Main window and compact summary
The desktop application SHALL provide a main window for browsing and a compact system-panel summary where supported. The summary SHALL show connection state, distinct running/queued task totals, a bounded topic summary, and an action to open the main window. Clients exposing topic actions in the summary SHALL select that topic in the main window. Native macOS compact topic rows SHALL remain informational and use the explicit Open window action for navigation.

#### Scenario: Open topic from summary
- **WHEN** a user selects cpu in the Windows or Linux compact summary that exposes topic actions
- **THEN** the main window opens or becomes focused with cpu selected in the same database

#### Scenario: Summary has limited room
- **WHEN** more topics exist than the compact summary can display
- **THEN** it provides access to the complete main-window list and does not present the visible subset as all topics

### Requirement: Native system-panel integration
macOS SHALL provide a menu-bar icon opening a popover-style panel. Windows SHALL provide a notification-area icon opening a nearby compact flyout. Linux SHALL integrate with an available StatusNotifierItem/AppIndicator host using its supported menu or activation behavior. The main window SHALL remain launchable and usable when no usable tray host is available.

#### Scenario: macOS menu-bar access
- **WHEN** the user clicks the menu-bar icon while the main window is closed
- **THEN** the compact panel opens and offers access to the main window

#### Scenario: Windows tray access
- **WHEN** the user activates the notification-area icon
- **THEN** the compact flyout opens near that icon within the usable display area

#### Scenario: Linux host supports a menu
- **WHEN** the Linux desktop provides a compatible status-item host with menu activation
- **THEN** the icon offers a brief queue summary and a working action to open the main window through the host's menu

#### Scenario: Linux without a tray host
- **WHEN** a user launches the application in a desktop session with no usable tray host
- **THEN** the main window opens and supports the same queue inspection and settings

### Requirement: Panel lifecycle
Closing the main window SHALL retain the panel entry while a usable system-panel integration exists. Closing a popover SHALL leave the desktop application usable. An explicit Quit SHALL terminate the desktop client without stopping the daemon or changing task ownership. Window closure without a usable tray SHALL NOT strand an inaccessible background client. Removing or reinstalling the panel SHALL preserve a panel-started owner's availability and identity.

#### Scenario: Close and reopen main window
- **WHEN** a user closes the main window while its system-panel entry is usable and then chooses Open Window
- **THEN** the existing desktop client opens its main window for the selected database

#### Scenario: Quit with running tasks
- **WHEN** the user quits the desktop application while tasks hold slots
- **THEN** the daemon continues serving clients and those tasks retain their slots

#### Scenario: Close restored window after host loss
- **WHEN** the system-panel host disappears and a user closes the restored focused main window while the host remains absent
- **THEN** the desktop client exits and the same daemon preserves the queue and owned slots

#### Scenario: Remove and reinstall a macOS or Windows panel
- **WHEN** a panel-started owner is serving an existing queue and the user quits, removes and reinstalls the panel
- **THEN** the same owner runs from a retained build outside the removable installation and serves queue requests throughout removal without changing task ownership or saved preferences

### Requirement: Database selection precedence
The panel SHALL observe one database at a time. It SHALL select the path in the order panel-local override, inherited ANYQ_DB, shared db.path, platform default. The local override SHALL act like CLI --db for the panel. Settings SHALL expose automatic selection, a file-path override, and the effective path and source. Resetting the override SHALL restore automatic selection.

#### Scenario: Every source is configured
- **WHEN** a panel override, ANYQ_DB, shared db.path, and platform default are available
- **THEN** the panel observes only its override and settings identify that source

#### Scenario: Automatic selection
- **WHEN** the panel override is absent and ANYQ_DB is available
- **THEN** the panel uses ANYQ_DB instead of shared db.path or the platform default

#### Scenario: Shared configuration and default fallback
- **WHEN** automatic selection runs without ANYQ_DB
- **THEN** the panel uses shared db.path if configured, otherwise the same platform default as CLI

#### Scenario: Reset panel override
- **WHEN** the user returns database settings to automatic selection
- **THEN** the effective path is resolved again from the remaining sources and the displayed source is updated

### Requirement: Panel-local preference persistence
The database override SHALL persist across desktop launches in panel-local preferences, independently of shared queue configuration. Changing or resetting it SHALL NOT edit shared db.path, environment variables, or CLI invocation behavior. Failed preference persistence SHALL preserve the prior saved selection and report an error.

#### Scenario: Restart after selecting a file
- **WHEN** the user saves a panel database override and restarts the desktop application
- **THEN** the same database is selected and the shared CLI configuration is unchanged

#### Scenario: Preference write fails
- **WHEN** saving a new override fails before persistence completes
- **THEN** the application reports the failure and retains its previous saved and active selection

### Requirement: Isolated database switching
Applying a database selection SHALL invalidate previous in-flight reads and cached selections before displaying the new queue. Late responses from a previous database SHALL NOT update either desktop surface. An unavailable, missing, or incompatible selected database SHALL produce an explicit error without creating it or silently selecting a different database.

#### Scenario: Late response after switching
- **WHEN** the user switches from database A to B before an observation of A returns
- **THEN** the response from A is discarded and no A data appears under B's identity

#### Scenario: Alias points to another database
- **WHEN** the selected filesystem alias is retargeted from A to B and both contain task sequence 1
- **THEN** the next refresh detects the new canonical source, increments its generation, clears A's selected details, and publishes only B's state to both surfaces without stopping A's owner

#### Scenario: Bad selected path
- **WHEN** a saved override references an absent or inaccessible database
- **THEN** the panel shows that path and a connection error without creating a database or falling back to the default

### Requirement: Refresh and visible freshness
The panel SHALL refresh automatically while running and allow an immediate refresh request. Both surfaces SHALL use the same accepted snapshot. Loading, empty, disconnected, stale, and error states SHALL be distinguishable. Failed refreshes SHALL mark retained data as stale and expose its last successful update time; a successful refresh SHALL clear the stale state.

#### Scenario: External completion
- **WHEN** another client completes a task and the next refresh succeeds
- **THEN** both surfaces show the newly committed task counts, queues, and slot usage together

#### Scenario: Owner becomes unavailable
- **WHEN** the current daemon cannot be reached after a successful refresh
- **THEN** retained values are visibly stale and the panel indicates the connection failure instead of showing an empty live queue

### Requirement: Localized accessible presentation
The panel SHALL support English and Russian, light and dark themes, keyboard navigation, visible focus, and accessible names for controls and status icons. Resizing to a small window SHALL retain access to topic search, queue contents, task details, and settings. Status SHALL be communicated with text as well as visual styling.

#### Scenario: Russian dark theme
- **WHEN** the panel is displayed in Russian with the dark theme
- **THEN** labels, empty/error states, and settings are localized and controls and queue states remain readable

#### Scenario: Keyboard in a small window
- **WHEN** a keyboard user narrows the main window
- **THEN** search, topic selection, task details, and settings remain reachable with a visible focus indicator

### Requirement: Native integration acceptance
Desktop UI changes SHALL have automated integration scenarios against the real native application, daemon and queue on Linux, macOS and Windows. The stable CI passed gate SHALL require these scenarios. Builds, controller tests, mocks and ad hoc screenshots SHALL NOT replace them.

#### Scenario: Native cross-platform acceptance
- **WHEN** CI validates a desktop implementation PR
- **THEN** each supported operating system runs real application/daemon integration scenarios
- **AND** the stable CI passed check requires those scenarios to succeed

### Requirement: Reviewed screenshot regression baseline
Desktop UI changes SHALL compare representative native screenshots with reviewed platform-specific PNG goldens tracked in the repository. Missing goldens, unexpected dimensions and visual regressions SHALL fail the required CI gate and retain actual/difference artifacts. Comparison jobs SHALL NOT automatically update or accept golden files.

#### Scenario: Representative platform coverage
- **WHEN** CI validates the desktop presentation
- **THEN** it compares window, compact, settings, localized/theme, narrow and connection-state screenshots on Linux, macOS and Windows

#### Scenario: Missing or changed golden
- **WHEN** a required screenshot has no reviewed golden or has visual differences under the documented comparison
- **THEN** CI fails and retains the actual image and visual difference for review without silently accepting a new baseline


#### Scenario: Configured deterministic state
- **WHEN** a screenshot case is verified or generated
- **THEN** its fixtures, expected snapshot, source, preferences, viewport, selection, scroll, focus and fixed clock/timezone come from test configuration
- **AND** two independent clean launches must match under the documented visual comparison before verification or generation succeeds

#### Scenario: Explicit verification and generation
- **WHEN** the screenshot runner uses verify mode
- **THEN** it compares against the reviewed golden and fails on a regression without updating the golden
- **WHEN** the runner uses generate mode
- **THEN** it writes a new deterministic golden for explicit review and repository commit

### Requirement: System autolaunch control
Desktop settings SHALL expose a localized accessible login-launch control backed by the same OS registration as `anyq autolaunch on/off`. The control SHALL query system state, report failures and remain separate from panel and shared configuration persistence. Changing it SHALL NOT stop active owners, processes or tasks.

#### Scenario: CLI changes system registration
- **WHEN** the user changes autolaunch in CLI and opens desktop settings
- **THEN** the control reflects the operating system's current registration

#### Scenario: System write fails
- **WHEN** a user enables login launch and the OS registration fails
- **THEN** settings report the failure and do not display a successful enabled state

#### Scenario: Unsaved panel preferences
- **WHEN** the user changes system autolaunch with an unsaved database/theme draft
- **THEN** the system action neither saves that draft nor writes an autolaunch key into panel.toml

### Requirement: Default startup and custom connection
Application startup SHALL ensure the current default owner is available. Selecting, refreshing or observing a different database SHALL only connect to its explicitly started owner. A stopped custom owner SHALL produce a disconnected or stale state without starting it or falling back to another database.

#### Scenario: Select a stopped custom queue
- **WHEN** the user selects a valid custom database whose daemon is stopped
- **THEN** the application shows the unavailable owner and the database remains stopped

#### Scenario: Start selected custom owner externally
- **WHEN** the selected custom queue is disconnected and the user explicitly starts its owner through CLI
- **THEN** a subsequent refresh shows that queue without changing the selection

### Requirement: Stable scrollable layout
The panel SHALL preserve the horizontal position and width of content headers,
controls and cards when selecting a task introduces vertical overflow. It SHALL
preserve topic-card width when filtering removes or reintroduces sidebar overflow.
Responsive topic strips SHALL retain stable space for horizontal scrolling.

#### Scenario: Task details introduce scrolling
- **WHEN** a user selects a task whose details make a previously fitting panel scroll
- **THEN** the header controls, overview cards, search and task list keep their horizontal bounds
- **AND** the details remain reachable by scrolling at desktop and narrow widths

#### Scenario: Topic filtering changes overflow
- **WHEN** a user filters a scrollable topic list to a fitting result and clears the filter
- **THEN** topic cards retain the same horizontal position and width

### Requirement: Native macOS client
The macOS client SHALL use native macOS windows, controls, menus and file selection while preserving the existing observation, preferences, localization and theme behavior. Its main and compact views SHALL share one accepted snapshot from the same Rust observation runtime used by other desktop clients.

#### Scenario: Native inspection
- **WHEN** the user opens the macOS client and selects a topic and task
- **THEN** native controls display the current queue and complete task details without modifying ownership

#### Scenario: Narrow native window
- **WHEN** the user narrows the window
- **THEN** topic navigation, task inspection, search and settings remain accessible

#### Scenario: Preserve the anyq design system
- **WHEN** the native client displays main, compact and settings views in either theme
- **THEN** it preserves the existing anyq semantic colors, Plex typography, topic usage bars, summary cards, task table and details hierarchy, with native macOS window chrome and interaction

### Requirement: Distinct macOS status-item actions
A normal left click on the macOS menu-bar icon SHALL toggle an anchored transient popover. Right or Control click SHALL show the native context menu. Escape and interaction outside the popover SHALL dismiss it. Closing the main window SHALL leave both status-item actions usable.

#### Scenario: Immediate status-item double click
- **WHEN** macOS delivers the second left click of a double click on the status item
- **THEN** the main window opens directly in that event handler without a delayed gesture timer or dependency on a later reopen event
- **AND** this also works when activation resets the native click count or the transient popover consumes the second press before the status button receives it, with the compact summary initially open or closed
- **AND** presses more than 200 milliseconds apart (or outside a shorter system double-click interval) only toggle the compact summary without subsequently restoring the main window

#### Scenario: Left click with main window closed
- **WHEN** the user left-clicks the menu-bar icon with the main window closed
- **THEN** the compact queue summary opens instead of the context menu

#### Scenario: Right click
- **WHEN** the user right-clicks the icon
- **THEN** the menu offers localized Open window, Refresh, Settings and Quit actions

#### Scenario: Dismiss and reopen
- **WHEN** the user dismisses the popover with Escape or an outside click and left-clicks the icon again
- **THEN** the compact summary opens again

#### Scenario: Compact interaction does not restore the main window
- **WHEN** the user opens or interacts with the compact summary while the main window is closed, minimized or behind another application
- **THEN** the main window retains its visibility, minimized state and ordering until the user explicitly chooses Open window

#### Scenario: Informational compact topics
- **WHEN** the user clicks a compact topic row or presses Return without focusing Open window
- **THEN** the compact summary remains open and does not open or raise the main window

### Requirement: Separate macOS window dismissal and application exit
Command-Q SHALL close the client's interface windows and remove its Dock presence while preserving its menu-bar icon, observation helper and daemon. Explicit main-window opening SHALL restore Dock presence. The compact summary SHALL provide a localized explicit Quit action that terminates the graphical client and observation helper without stopping the daemon or changing task ownership.

#### Scenario: Command-Q from the main window
- **WHEN** the user presses Command-Q with the main window active
- **THEN** the window closes, the application leaves the Dock, and left-clicking the menu-bar icon still opens the compact summary
- **AND** the daemon identity and queue contents remain unchanged

#### Scenario: Restore main and Dock presence
- **WHEN** the menu-bar-only user explicitly opens the main window through the compact action or a status-item double click
- **THEN** the main window opens and the application returns to the Dock

#### Scenario: Explicit compact Quit
- **WHEN** the user chooses Quit in the compact summary
- **THEN** the graphical application and observation helper exit and the menu-bar icon disappears
- **AND** the independent daemon and all registered, running and queued tasks remain unchanged
