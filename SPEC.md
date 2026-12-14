# SPEC.md — FarmAtlas

**Milestone:** M2 Drop recording
**Status:** in progress (code written and unit-tested; in-game check pending)
**Last updated:** 2026-12-14

---

## Goal
Every loot window you open is saved as one `drop` record: herb, ore, skin, fish, mob or chest, with what
the source was, where you stood, which items (with quantities) and how much coin. `/fa last` shows the
latest drops in chat so you can check it works without opening any file. No profit maths yet (M4) and no
prices (M3).

## Out of scope (not now)
- Prices, session screen, map panel, trends, sync (M3 to M7)
- Pinning the exact node location (the record stores where the *player* stood)
- Opening-a-lockbox or bag loot beyond a plain "other" record

## Design notes
- **Source decides the category** (CLAUDE.md, facts about Forever): Creature = mob, or skin right after a
  successful Skinning cast; GameObject = herb / ore / fish right after a matching successful cast,
  otherwise chest; anything else = other. A cast counts for 30 s and is spent on its first source.
- **One loot window = one record.** Same item in two slots is added up. Reopening the same corpse or
  node within 60 s is ignored (a partly looted corpse must not become a second drop).
- **Coin** = change in your money around the window, saved 0.5 s after it closes. It is 0 if the window
  had no coin line or you left the coin behind. Unconfirmed on Forever until the checklist below passes.
- **Setting:** `features.recordDrops` is checked on every event. Switch it off in Options and nothing is saved.
- **Files:** `core/Classify.lua` (pure: GUID parsing, category, record building), `core/Format.lua`
  (money and drop text), `features/LootRecorder.lua` (the game events), wired in `Main.lua`.
- **Standards touched:** Layer 2 feature flag, 3/7 log layer, 4 modularity, 9 data model, 13 constants, 16 tests.

## Tasks
1. [x] **Classifier** — `core/Classify.lua` with tests
   - Done when: `lua tests/run.lua` passes (48 tests; CI green)
2. [x] **Formatting** — `core/Format.lua` with tests
3. [x] **Recorder** — `features/LootRecorder.lua`, events wired in `Main.lua`, `/fa last` command
   - Done when: files pass a syntax check and a simulated session (fake game functions) saves the right records
4. [ ] **In-game check** (Joshua) — see the checklist below
   - Done when: every box is ticked, or its problem is on the ROADMAP issues list
5. [ ] **Close-out** — update ROADMAP and CLAUDE.md, reset this file, commit

## Risk and rollback
Only appends records to `FarmAtlasDB`. A bad loot event is caught and logged, it cannot break the game.
- **Rollback:** untick "Record loot drops" in Options; or `git revert` the M2 commit.

## Verification checklist (in game)
Turn errors on first: `/console scriptErrors 1`, then `/reload`. Use `/fa last` after each step.
- [x] Herb: gather one herb node. `/fa last` shows `herb | <node name> (<id>) | <items>`; the node name is right
- [ ] Herb with a bonus item: one record with two item lines, not two records
- [x] Mining node: shows `ore`
- [x] Mob: kill and loot a mob. Shows `mob | <name> (<npc id>)`, items, and coin matching what you got
- [x] Skinning the same mob: shows `skin`, not a second `mob`
- [x] Fishing: shows `fish` (source is GameObject 35591, the bobber; confirmed 2026-12-14)
- [x] A chest or other object: shows `chest`
- [ ] Reopen a corpse you only half looted: no duplicate record
- [ ] Loot a mob and skin the same corpse straight away: two records, `mob` then `skin` (fixed 2026-12-14: reopen check now compares category)
- [ ] Interrupt a herb cast (move away), then loot a mob: the mob is `mob`, not `herb`
- [ ] Take only the items and leave the coin: record has money 0 (known limit, see design notes)
- [ ] Untick "Record loot drops": loot something, `/fa last` shows nothing new; tick it again and it records again
- [ ] `/reload`: `/fa stats` still shows the same drop count
- [ ] No red error boxes

## Open questions
- ~~Does `GetLootSlotInfo` give the right quantity for stacks on Forever?~~ Yes: Kingsblood x3 and Fadeleaf x2 recorded correctly (2026-12-14)
- ~~Does coin arrive within 0.5 s of closing?~~ Yes: 3s 38c, 1s 19c and 62c all matched the loot messages (2026-12-14)
- ~~Which GUID type does a fishing bobber report?~~ GameObject 35591; the fallback for no GUID was not needed
