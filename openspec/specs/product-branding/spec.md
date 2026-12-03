# product-branding Specification

## Purpose

Keep anyq recognizable through one consistent product mark across its website,
browser icon, desktop application, native application icon and system panel.

## Requirements

### Requirement: Consistent product mark
The website header, favicon, desktop main and compact surfaces, installed application icon and system-panel icon SHALL use the same three-bar queue mark with identical proportions, spacing and opacity relationships. Size and platform-required tile or monochrome treatment MAY differ.

#### Scenario: Recognizable identity across surfaces
- **WHEN** a user visits the website and opens the installed desktop application
- **THEN** the header, favicon, application icon and both desktop surfaces show the same queue mark
- **AND** the native system-panel icon preserves that mark's geometry

#### Scenario: Native template icon
- **WHEN** macOS renders the menu-bar icon in either system appearance
- **THEN** the icon uses a transparent monochrome version of the same mark without an opaque background tile

### Requirement: Appearance-aware identity
The website header, favicon and both panel surfaces SHALL select the light or dark mark matching their resolved interface theme, including explicit overrides and live changes. The macOS package SHALL include system-selectable light and dark application icon appearances for macOS 26 and later, with a static fallback for older systems.

#### Scenario: Explicit light appearance
- **WHEN** the user selects light theme while the system uses dark appearance
- **THEN** the website header and favicon or both panel surfaces use the light palette with unchanged mark geometry

#### Scenario: Theme changes while open
- **WHEN** the resolved website or panel theme changes
- **THEN** its displayed mark changes to the matching palette without requiring a restart

#### Scenario: System application icon appearance
- **WHEN** macOS 26 or later selects the application's light or dark icon appearance
- **THEN** its icon uses the corresponding palette from the signed application's asset catalog

### Requirement: Reproducible brand assets
All shipped logo derivatives SHALL be reproducible from one maintained source. Repository verification SHALL reject missing or stale derivatives without rewriting them. Logo changes SHALL retain accessible navigation and readable presentation in both themes and supported viewport sizes.

#### Scenario: Source changes without regeneration
- **WHEN** the maintained mark changes while shipped derivatives remain stale
- **THEN** the brand verification command fails and identifies the mismatched assets without modifying them

#### Scenario: Reviewed native presentation
- **WHEN** the unified desktop mark is accepted
- **THEN** representative native screenshots pass reviewed PNG comparisons on Linux, macOS and Windows after deterministic generation from independent clean runs

#### Scenario: Reviewed website presentation
- **WHEN** the unified website mark is accepted
- **THEN** real headed-browser theme controls and favicon resources pass integration checks on Linux, macOS and Windows
- **AND** desktop/mobile EN/RU light/dark displayed screenshots pass tracked PNG comparisons after matching independent clean browser runs
