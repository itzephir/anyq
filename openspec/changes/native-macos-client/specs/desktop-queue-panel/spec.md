## ADDED Requirements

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

#### Scenario: Left click on macOS 27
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
