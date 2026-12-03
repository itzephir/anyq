## MODIFIED Requirements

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
