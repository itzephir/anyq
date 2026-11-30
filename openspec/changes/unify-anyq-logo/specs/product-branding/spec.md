# Spec Delta

## Purpose

Keep anyq recognizable through one consistent product mark across its website,
browser icon, desktop application, native application icon and system panel.

## ADDED Requirements

### Requirement: Consistent product mark
The website header, favicon, desktop main and compact surfaces, installed application icon and system-panel icon SHALL use the same three-bar queue mark with identical proportions, spacing and opacity relationships. Size and platform-required tile or monochrome treatment MAY differ.

#### Scenario: Recognizable identity across surfaces
- **WHEN** a user visits the website and opens the installed desktop application
- **THEN** the header, favicon, application icon and both desktop surfaces show the same queue mark
- **AND** the native system-panel icon preserves that mark's geometry

#### Scenario: Native template icon
- **WHEN** macOS renders the menu-bar icon in either system appearance
- **THEN** the icon uses a transparent monochrome version of the same mark without an opaque background tile

### Requirement: Reproducible brand assets
All shipped logo derivatives SHALL be reproducible from one maintained source. Repository verification SHALL reject missing or stale derivatives without rewriting them. Logo changes SHALL retain accessible navigation and readable presentation in both themes and supported viewport sizes.

#### Scenario: Source changes without regeneration
- **WHEN** the maintained mark changes while shipped derivatives remain stale
- **THEN** the brand verification command fails and identifies the mismatched assets without modifying them

#### Scenario: Reviewed native presentation
- **WHEN** the unified desktop mark is accepted
- **THEN** representative native screenshots pass reviewed PNG comparisons on Linux, macOS and Windows after deterministic generation from independent clean runs
