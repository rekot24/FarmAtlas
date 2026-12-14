# SPEC.md — FarmAtlas

**Milestone:** M3 Price capture
**Status:** in progress (code written and unit-tested; in-game check pending)
**Last updated:** 2026-12-14

---

## Goal
Whenever you browse or search the auction house, FarmAtlas saves the prices it shows as `price` records:
lowest price, quantity listed, and (for searches) the median and number of listings. Nothing is ever
queried automatically. `/fa price <item>` prints the latest saved price so you can check it in game.
No Prices screen and no trends yet (M4 to M6).

## Out of scope (not now)
- Any query the addon sends itself, scanning, or reacting to the AH on a timer — never (Blizzard automation rules)
- A Prices tab, trends, arrows against averages (M6 and later); session profit (M4)
- Price lookup for an item you have not looked at in the AH

## Design notes
- **Scope (Joshua's choice):** every item the AH shows you, not only items you looted.
- **Rate limit (Joshua's choice):** one record per item per 30 minutes, separately for browse rows and for searches (a search record carries a median, so it is its own slot).
- **Sources (all passive):** browse list rows (`AUCTION_HOUSE_BROWSE_RESULTS_UPDATED/ADDED`), commodity search (`COMMODITY_SEARCH_RESULTS_UPDATED`), item search (`ITEM_SEARCH_RESULTS_UPDATED`). Up to 500 listings read per search.
- **Median** is weighted by quantity (the price at which half of all listed items are cheaper).
- **Setting:** `features.recordPrices` is checked on every event; unticking it stops saving at once.
- **Lookup:** `/fa price` accepts an item id, an item link, or part of a name. Names only match items the game has cached; an id or link always works.
- **Files:** `core/PriceCapture.lua` (pure), `features/PriceRecorder.lua` (game events), `core/Format.lua` (Ago, PriceLine), wired in `Main.lua`.
- **Standards touched:** Layer 2 feature flag, 3/7 log layer, 4 modularity, 9 data model, 13 constants, 16 tests.

## Tasks
1. [x] **Pure logic** — `core/PriceCapture.lua` and Format additions, with tests
   - Done when: `lua tests/run.lua` passes (59 tests)
2. [x] **Recorder** — `features/PriceRecorder.lua`, wiring, `/fa price`
   - Done when: files pass a syntax check and a simulated AH session (fake game functions) saves the right records
3. [ ] **In-game check** (Joshua) — see the checklist below
   - Done when: every box is ticked, or its problem is on the ROADMAP issues list
4. [ ] **Close-out** — update ROADMAP and CLAUDE.md, reset this file, commit

## Risk and rollback
Only appends records to `FarmAtlasDB` and never talks to the server. A bad event is caught and logged.
- **Rollback:** untick "Record auction house prices" in Options; or `git revert` the M3 commit.
- **Watch:** save-file size. Browsing a whole category creates one record per item (hundreds). `/fa stats` shows the count.

## Verification checklist (in game)
`/console scriptErrors 1`, `/reload`, then open the auction house.
- [ ] Browse a category (for example Herb). `/fa stats` price count goes up; `/fa price peacebloom` (or another herb) prints a line with a price and quantity
- [ ] The price matches what the AH shows (lowest price and quantity listed)
- [ ] Search for one herb so its listings open. `/fa price <that herb>` now shows a median too
- [ ] Look at the same item again straight away: the price count does not jump (30-minute limit)
- [ ] Search a non-stacking item (a piece of gear): a record appears with its buyout price
- [ ] `/fa price` with an item link pasted in works; `/fa price zzzz` says no price saved
- [ ] Untick "Record auction house prices", browse something new: no new records; tick it again and it records
- [ ] `/reload`: `/fa stats` keeps the same price count
- [ ] No red error boxes

## Open questions
- Do the browse and search events fire with the same shapes on Forever as in the diagnostic? (checked by the first browse and search)
- Do commodity search results arrive in one event, or in parts? (parts could make the first, partial batch take the 30-minute slot)
