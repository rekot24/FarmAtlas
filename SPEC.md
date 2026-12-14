# SPEC.md — FarmAtlas

**Milestone:** M1 Foundation
**Status:** done — in-game check passed 2026-12-14; next milestone not yet specced
**Last updated:** 2026-12-14

---

## Goal
After this milestone FarmAtlas loads in WoW: Forever with a ring-style minimap button that can be dragged
around the minimap edge, a main window with tabs, and an Options tab generated from a settings store. The
record format and its validation exist and are tested, so the later milestones only have to fill them.
Nothing is recorded yet.

## Out of scope (not now)
- Recording loot or prices (M2, M3), session screen (M4), map panel (M5), trends (M6), sync (M7)
- Anything that talks to the network (addons cannot; sync is a separate program later)

## Design notes
- **Data model:** `drop` and `price` records, see `docs/DATA_MODEL.md`. Settings are one flat table keyed `"section.name"`.
- **Interfaces:** `Settings.Get/Set/Subscribe/Reset/ResetAll`, `Log.error/warn/info/debug(category, format, ...)`,
  `Records.AddDrop(fields)`, `Records.AddPrice(fields)`, `UI.RegisterTab(name, builder)`.
- **Standards touched:** Layer 1 settings store, 2 feature flags (one per planned feature), 3 and 7 log layer,
  4 modularity (core has no UI code), 6 two-mode errors (`DEV_MODE`), 9 data model first, 13 constants, 16 tests.

## Tasks
1. [x] **Core modules** — Constants, SettingsSchema, Settings, Log, Records
   - Done when: `lua tests/run.lua` passes
2. [x] **UI** — Widgets, MainWindow, OptionsTab, MinimapButton, Main (slash commands)
   - Done when: all files pass a syntax check
3. [x] **Tests** — settings, log and record logic
   - Done when: 29 tests pass, and breaking the code on purpose makes tests fail
4. [ ] **In-game check** (Joshua) — see the checklist below
   - Done when: every box below is ticked, or its problem is on the ROADMAP issues list
5. [ ] **Close-out** — update ROADMAP and CLAUDE.md, reset this file, commit
   - Done when: the close-out commit is reviewed

## Risk and rollback
Nothing here can lose data: the addon only writes its own `FarmAtlasDB` saved-variables file.
- **Rollback:** delete the `FarmAtlas` folder from `Interface\AddOns` (and `FarmAtlas.lua` from `SavedVariables` to wipe its data).

## Verification checklist (in game)
- [x] Chat shows "FarmAtlas: loaded. Type /fa to open the window." after login
- [x] The minimap button has the round ring border and sits on the minimap edge
- [x] Dragging it moves it around the edge; after `/reload` it stays where you left it
- [x] Left click opens/closes the window; right click opens the Options tab; Esc closes the window
- [x] The window can be dragged and remembers its position after `/reload`
- [x] Options: unticking "Show minimap button" hides it at once; ticking brings it back (no reload)
- [x] Options: the window-scale slider changes the window size when you let go of the mouse
- [x] Options: the Log level button cycles off, error, warn, info, debug; `/fa debug` shows the same value
- [x] "Reset all to defaults" restores everything and the controls update
- [x] `/fa stats` prints "0 drop records, 0 price records" and a machine id
- [x] No red error boxes (turn them on first with `/console scriptErrors 1`)

## Open questions
- None
