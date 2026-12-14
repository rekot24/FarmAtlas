# CLAUDE.md

> Read automatically at the start of every Claude session. Follow the standing instructions without being prompted.

---

## Project summary
FarmAtlas is a private World of Warcraft: Forever addon (Lua) for Joshua. It records every loot window
(herbs, ore, skinning, fishing, mobs), the auction house prices of those items, and shows farming profit
and gold per hour. Later: price trends, a herb-by-zone map table, and sync between his two computers
through his homelab. Data stays private.

## Standards
This project follows https://github.com/Rekot24/dev-standards (the 17 layers in `app-framework.md`).
That framework is written for Python apps; the layers carry over, the Python tooling does not (see deviations).
If asked to do something that conflicts with those standards, flag it before proceeding.

## Known deviations
| Deviation | Why | What fixes it (milestone) |
|---|---|---|
| No uv / ruff / pytest / pre-commit | WoW addons are Lua; none of those run on Lua | luacheck + `tests/run.lua`; an `addon-framework.md` in dev-standards (after M1) |
| Settings persist in WoW SavedVariables, not `config/settings.json` | The game owns persistence for addons | None — by design |

## Working docs
- `ROADMAP.md` — the path: goal, milestones, "not now" list, issues, log
- `SPEC.md` — the current milestone only. Build only what it lists.
- `docs/DATA_MODEL.md` — the record format (schema version 1)
- This file — how to work here and where things are

## Toolchain
Lua 5.1 (the version WoW uses) · luacheck (`.luacheckrc`) · `lua tests/run.lua` from the repo root.
There is no way to run the game from the sandbox: UI code is checked for syntax only and verified by Joshua in game.

## Architecture
The addon lives in `FarmAtlas/` (the folder that goes into `Interface\AddOns`).
- `FarmAtlas.toc` — load order and the saved-variables name (`FarmAtlasDB`), interface 16001
- `core/Constants.lua` — every named value; `DEV_MODE` flag
- `core/SettingsSchema.lua` — what settings exist (type, default, limits, label); the options screen is generated from it
- `core/Settings.lua` — the settings store: get / set / subscribe, validation, repair of bad saved values
- `core/Log.lua` — the one diagnostic output path, ring buffer kept in SavedVariables
- `core/Records.lua` — record format, validation, append-only store, unique ids
- `core/Classify.lua` — pure logic: loot GUID parsing, category rules, builds a drop record from a loot window
- `core/Format.lua` — display-only text: money as g/s/c, one-line drop summaries
- `core/PriceCapture.lua` — pure logic: summarize listings (min, qty, weighted median), browse rows, 30-minute rate limit, item lookup
- `features/LootRecorder.lua` — game events (loot, gather casts) -> Classify -> Records. Checks `features.recordDrops` every event
- `ui/Widgets.lua` — hand-built checkbox / slider / cycle button (no reliance on UI templates)
- `ui/MainWindow.lua` — window frame and tabs; screens register with `UI.RegisterTab`
- `ui/OptionsTab.lua` — options screen generated from the schema
- `ui/MinimapButton.lua` — ring-style draggable minimap button
- `features/PriceRecorder.lua` — passive AH events (browse, commodity, item search) -> PriceCapture -> Records. Checks `features.recordPrices` every event; never sends a query
- `Main.lua` — wiring only: startup order, slash commands (`/fa`)
- `tests/` — pure-logic tests (core modules use no WoW functions, so they run outside the game)

## Key decisions
- 2026-12-14 One addon, modules not separate addons — herbs, ore and mobs share one drop record and one profit screen
- 2026-12-14 Records are append-only with unique ids — two computers merge by union
- 2026-12-14 Money is whole copper everywhere; format only at display time
- 2026-12-14 No unattended or automated AH scanning, ever — Blizzard's automation rules; prices are collected passively while the AH is open
- 2026-12-14 Controls are hand-built from basic frames and stock textures — avoids UI templates that change between game versions

- 2026-12-14 Loot money = change in the character's coin around the window (saved 0.5 s after it closes) — locale-independent, no text parsing; confirmed in game in M2
- 2026-12-14 A gather cast counts for 30 s and is spent on its first source; Creature loot is a mob unless Skinning just succeeded
- 2026-12-14 Loot revisits: items are recorded at window open (what dropped); a later visit to the same corpse only adds coin to its record, so kill counts stay right. Corpses are remembered 10 min, nodes 60 s (they respawn)
- 2026-12-14 Prices: passive only, per item and per kind of look (browse row vs search) at most once per 30 min; the median is weighted by quantity

## Tried and rejected
- 2026-12-14 Legacy Classic AH functions (`QueryAuctionItems` etc.) — do not exist on Forever; use `C_AuctionHouse`
- 2026-12-14 Area loot — not present in Forever; every loot window is one source

## Facts about Forever (from the M0 diagnostic, 2026-12-14, build 71346)
- Interface number 16001. `C_AuctionHouse` works fully; prices and quantities are readable. Queries are throttled by the server.
- Zone, map position and map-change hooks work. Professions: use `GetProfessions` (the old skill-line functions are missing).
- Use `C_Item.GetItemInfo` and `C_Spell.GetSpellName` (the global `GetItemInfo` / `GetSpellInfo` are missing).
- Herb cast: the spell is "Herbalism" (id 11993) and the cast target is the node name. LOOT_OPENED gives items with quantities.
- Loot source GUID is readable: `GameObject-0-<server>-0-<zone>-<objectId>-<spawn>`; the object id (1618 for Peacebloom) is intact.
- Mob loot GUID confirmed (2nd run, 2026-12-14): `Creature-0-<server>-0-<instance>-<npcId>-<spawn>`; npcId is intact (2252 for every Crushridge Ogre). Server/instance/spawn fields change per corpse (obfuscated): only type and id (field 6 when split on "-") are usable.
- Bonus drops confirmed: one loot window can hold two items (Wintersbite node 2044 gave Wintersbite x1 + Rosecap x1), so one loot window = one drop record.
- Loot source decides the category, not the last cast: an interrupted Herbalism cast (no CAST_SUCCEEDED) was followed by a corpse loot (Creature source). Creature = mob; GameObject + successful gather spell = herb/ore/etc.
- Coin appears as an item-less line "(currency/none) x0" in the loot window; the amount is measured as the change in the character's money around the window (confirmed in M2).
- Fishing loot source is GameObject 35591 (the bobber); the cast target is not reported, so fish drops have no source name.
- Quest-object pickups (e.g. Lady's Tear Moss, 619450) arrive as GameObject loot with no gather cast and are recorded as `chest`.
- Not yet confirmed: full-AH snapshot (`ReplicateItems`).

## Current state
- Working: core modules and their 59 unit tests (outside the game); M1 UI verified in game
- Done: M1 Foundation, verified in game 2026-12-14
- Done: M2 Drop recording, verified in game 2026-12-14 (51 unit tests, CI green)
- In progress: M3 price capture — code written, 59 unit tests plus a simulated AH session pass; in-game check pending (SPEC.md checklist)
- CI: luacheck + unit tests green on GitHub (run #4, 2026-12-14)
- Known broken: nothing known; UI verified in game (M1 checklist all passed)

## Session log
### 2026-12-14
- Diagnostic addon tested by Joshua; AH, map and gather APIs confirmed on Forever
- Chose the name FarmAtlas and M1 Foundation as the first build
- Wrote core modules, UI, tests (29 passing), docs
- First CI run caught one luacheck warning (shadowed variable in Main.lua), fixed; CI green
- Repo linked into `_forever_\Interface\AddOns` with a junction (`D:\Coding\FarmAtlas\FarmAtlas`); Joshua ran the in-game checklist, all passed. M1 closed. Next: spec M2
- Chose to build M2 right away after M1 passed. Drop recording written: Classify (pure) + LootRecorder (events), 47 tests, simulated loot session. Money = coin delta after the window closes (unconfirmed). Next: Joshua runs the M2 checklist with `/fa last`
- M2 verified in game and closed: herbs, ore, skin, fish, mobs, chests, interrupted casts, coin. Bugs found and fixed on the way: empty realm name from Forever rejected every record; skinning a just-looted corpse skipped as a repeat; coin taken on a later visit lost (now joins the corpse's record). CI green (run #4). Next: agree M3 scope
- M3 scope chosen by Joshua (everything the AH shows; one record per item per 30 min; `/fa price` only). Built PriceCapture (pure) + PriceRecorder (events), 59 tests, simulated AH session. Next: Joshua runs the M3 checklist at the AH

---

## Standing instructions
1. Read this file fully before touching any code.
2. Follow `SPEC.md` for the current milestone. New ideas go on the "Not now" list in `ROADMAP.md`, not into the build.
3. Explain what you will build and why, and wait for confirmation. One milestone per session.
4. Flag anything that conflicts with dev-standards before proceeding, unless it is in Known deviations.
5. No magic numbers or strings: named values go in `core/Constants.lua`.
6. No raw `print` for diagnostics: use `Log`. Slash-command replies use `Log.Chat`.
7. No feature runs unconditionally: every feature checks its `features.*` setting each time it runs.
8. Core modules stay free of WoW functions and UI code so they can be tested outside the game.
9. Error handling follows the two-mode pattern (`DEV_MODE`): loud while developing, logged and graceful in release.
10. Pure logic gets tests; every bug fix starts with a failing test. Run `lua tests/run.lua` before committing.
11. Never ask for passwords or tokens in chat.
12. Flag when planning runs long without building. If two sessions in a row end with no commit, say so.
13. Commits: detailed message (summary line, then Why / What changed / Verified / Notes), with exact commands, terminal and folder.
14. At the end of every session update the session log, current state, decisions and tried-and-rejected here.
