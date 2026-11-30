# Proposal

## Why

Opening task details introduces a scrollbar that consumes content width. Cards,
search and header controls jump horizontally. Topic filtering has the same effect
in the sidebar.

## What Changes

- Reserve vertical scrollbar gutters in independent desktop scrollers and the
  responsive document; keep the horizontal topic-strip scrollbar space stable.
- Verify unchanged horizontal geometry when actual task details introduce
  overflow and filtering removes/reintroduces topic overflow.
- Review regenerated native PNG goldens on all three operating systems and
  update the locally installed preview.

## Capabilities

### Modified Capabilities

- `desktop-queue-panel`: Stable geometry when scrolling becomes necessary.

## Impact

Desktop CSS, native integration and screenshot baselines. Queue ownership and
commands retain their existing behavior.
