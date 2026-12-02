# Spec Delta

## ADDED Requirements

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
