# Spec Delta

## ADDED Requirements

### Requirement: Continuous macOS main window backgrounds

The macOS main window SHALL extend its opaque panel backgrounds to the top edge in either theme, without a separate title strip, centered title or horizontal seam. The standard close, minimize and zoom buttons and dragging from the top SHALL remain available.

#### Scenario: Wide window
- **WHEN** the main window shows the topic sidebar beside the queue
- **THEN** the sidebar, vertical divider and queue background reach the top edge at their existing horizontal positions
- **AND** the app name and queue controls remain below the window controls

#### Scenario: Narrow window
- **WHEN** resizing replaces the sidebar with the topic picker
- **THEN** the navigation background spans the full top edge behind the window controls
- **AND** the navigation controls remain unobstructed
