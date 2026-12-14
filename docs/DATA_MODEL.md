# FarmAtlas data model (schema version 1)

Everything FarmAtlas knows is stored as **append-only records** in `FarmAtlasDB.records`. A record is
added once and never edited. Every record has a unique `id`, so combining the data from two computers
later is simply "take every record whose id you do not have yet". Money is always whole **copper**
(1 silver = 100 copper, 1 gold = 100 silver). Times are unix seconds.

The rules below are enforced in code by `FarmAtlas/core/Records.lua` and tested in `tests/test_records.lua`.
A record that breaks them is rejected and a warning is written to the log; it is never stored.

## Common fields (added automatically)

| Field | Meaning |
|---|---|
| `id` | `<machine>-<unix time>-<counter>`, unique across machines |
| `v` | schema version (1) |
| `kind` | `"drop"` or `"price"` |
| `t` | when it happened (unix seconds) |
| `char`, `realm`, `faction` | who was playing (`Alliance`, `Horde` or `Neutral`) |
| `machine` | random id created once per computer (`m` + 8 hex digits) |

## `drop` : one loot window

One loot window is one drop, however many items it holds. A herb node that gives 3 Peacebloom and a
Swiftthistle is **one** record with two item lines, so drop rates and per-source profit come straight
from the records.

| Field | Meaning |
|---|---|
| `category` | `herb`, `ore`, `skin`, `fish`, `mob`, `chest` or `other` |
| `src.type` | `Creature`, `GameObject`, `Item` or `Unknown` |
| `src.id` | the source's type id (for example the Peacebloom node, 1618). Optional: omitted if the game does not give it |
| `src.name` | the source's name, as clicked or targeted. Optional |
| `items` | list of `{ id = <item id>, q = <quantity, 1 or more> }` |
| `money` | copper looted directly (optional, default 0) |
| `loc` | `{ mapID, x, y }` with x and y between 0 and 1. Optional; x and y come as a pair |

A drop must contain at least one item or some money.

How the recorder fills it (milestone 2, `core/Classify.lua`):
- `category` comes from the loot source, not the last spell: Creature = `mob`, or `skin` right after a
  successful Skinning cast; GameObject = `herb` / `ore` / `fish` right after a matching successful cast,
  otherwise `chest`; anything else = `other`. An interrupted cast never counts.
- `money` is the change in the character's coin around the window; 0 when there was no coin line or the
  coin was left in the window.
- `loc` is where the *player* stood, not the exact node position.
- Reopening the same source does not create a second record: a corpse is remembered for 10 minutes, a node for 60 seconds. Coin taken on a later visit is added to the existing record's `money` (the only edit ever made to a saved record, and only within those minutes).

Example:

```lua
{ id = "m3f1a09c2-1797250000-000412", v = 1, kind = "drop", t = 1797250000,
  char = "Rolla", realm = "...", faction = "Horde", machine = "m3f1a09c2",
  category = "herb",
  src = { type = "GameObject", id = 1618, name = "Peacebloom" },
  items = { { id = 2447, q = 3 }, { id = 2453, q = 1 } },
  loc = { mapID = 1429, x = 0.352, y = 0.581 } }
```

## `price` : one auction house observation

| Field | Meaning |
|---|---|
| `item` | item id |
| `minPrice` | cheapest unit price, copper |
| `qty` | total quantity listed |
| `median` | typical unit price, copper (optional) |
| `listings` | number of separate listings (optional) |

Several observations of the same item over time are what price trends are built from.

## Where it lives

```
FarmAtlasDB
  meta      schemaVersion, machineId, counter
  settings  one flat table: "section.name" -> value   (core/Settings.lua)
  log       ring buffer of text lines                  (core/Log.lua)
  ui        window position
  records
    drops   array of drop records
    prices  array of price records
```

## Changing the format

Bump `SCHEMA_VERSION` in `core/Constants.lua`, add a migration that upgrades old records, and add a test.
Old records are upgraded, never deleted.
