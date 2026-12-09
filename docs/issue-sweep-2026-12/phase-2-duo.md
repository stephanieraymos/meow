# Phase 2: Duo light fit pass (#2)

Decision (her, 2026-12-08): keep one layout; cap and centre so board, controls and menus fit when unfolded.
No tabletop layout, no hinge APIs, no vertical-bar changes unless a menu screen shows an empty rail.

## Criteria
- AC1 Board screens (solo, daily, race, tutorial): board square, centred, fully visible with controls on a
  near-square canvas; sized from available width AND height. No hard-coded device sizes, idiom or orientation checks.
- AC2 Home, level select, settings, race lobby, result card: no stretched cells or clipped content unfolded.
- AC3 Compact width looks as before.
- AC4 Resize keeps the in-progress board and timer (no `.id`/branch that recreates the session).
- AC5 Screenshots on an iPhone Duo simulator (open and closed) and, if no Duo runtime, an iPad or resizable stand-in, stated.
