# ROADMAP.md — FarmAtlas

> The path. Permanent and living. Completed items are checked off, never deleted.
> The current step in detail lives in `SPEC.md`. How to work and where things are lives in `CLAUDE.md`.

Last updated: 2026-12-14

---

## Goal
A private World of Warcraft: Forever addon that records everything looted (herbs, ore, skinning, fishing,
mob drops), the auction house prices of those items, and shows how much gold per hour a farming session
earns. Later: price trends, a herb-by-zone table on the world map, and syncing between Joshua's two
computers through his homelab. Success = Joshua can farm and see his real gold per hour.

## Status right now
Milestone 0 (API diagnostic) is finished: the auction house, map and gathering APIs all work on
Forever 1.60.1. Milestone 1 (foundation) is finished and verified in game. Milestone 2 (drop recording) is next; nothing is recorded yet.

## Done
- [x] 2026-12-14 M0 Diagnostic addon — proved AH prices, map position and loot/node info are readable on Forever
- [x] 2026-12-14 M1 Foundation — code, 29 unit tests, and in-game checklist all passed

## Now
- [ ] M2 Drop recording — code written and unit-tested; in-game check pending (SPEC.md)

## Next
1. [ ] M3 Price capture — passively save AH prices whenever the AH is open, for every looted item
2. [ ] M4 Session screen — items gathered, time elapsed, AH value, gold per hour, split by category
3. [ ] M5 Herb zone data + world-map panel — bundled herb-by-zone table (Wowhead), togglable on the map, limited to the zone being viewed
4. [ ] M6 In-game price trends — arrow and % against the 7-day average per item

## Later
- [ ] M7 Companion sync program: reads SavedVariables, merges both computers through a small API on the homelab, writes a data file the addon loads on reload
- [ ] Homelab dashboard: weekday/hour price heatmap, best day to sell, gold-per-hour history
- [ ] Route optimisation from recorded node locations
- [ ] Vendor-price and coin accounting in profit totals

## Not now
- 2026-12-14 Unattended or automated AH scanning / auto login-logout — against Blizzard's automation rules; never build
- 2026-12-14 Making the data public or multi-user — private on the homelab for now; the `machine` field keeps that door open

## Issues to be addressed
- [x] Minimap ring art and alignment — checked in game 2026-12-14, looks right
- [x] Mob loot and bonus-drop confirmed in the diagnostic (2026-12-14); coin amount capture still to verify in M2
- [ ] `/hadiag fullscan` (whole-AH snapshot) never run — optional, targeted queries work — found 2026-12-14
- [x] luacheck and the GitHub Actions workflow — first run found one warning, fixed; green since run #4, 2026-12-14

## Decisions worth keeping
- 2026-12-14 One addon with modules, named FarmAtlas — herbs, ore, mobs share one drop record and one profit screen
- 2026-12-14 Append-only records with unique ids — merging two computers is a union, no conflicts
- 2026-12-14 Private data on Joshua's homelab (Postgres behind a small API over Tailscale) — decided later, not in the addon
- 2026-12-14 Prices are collected passively when the AH is open — no unattended scanning

## Log
- 2026-12-14 Diagnostic run on Forever 1.60.1 (build 71346): AH, map and gather APIs work, prices readable, loot source id readable. Foundation milestone written with 29 passing unit tests.
- 2026-12-14 M1 verified in game: minimap ring, window, tabs, options, settings persistence, no Lua errors. Linked repo into AddOns with a junction.
- 2026-12-14 M2 drop recording written (Classify, Format, LootRecorder, `/fa last`), 47 tests pass. In-game check pending.
