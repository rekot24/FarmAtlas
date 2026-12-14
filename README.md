# FarmAtlas

A private addon for World of Warcraft: Forever that tracks what you gather and loot, what it sells for on the
auction house, and how much gold per hour your farming earns.

**Status:** milestone 1 (foundation). It shows a minimap button, a window and an options screen. It does not record anything yet. See `ROADMAP.md`.

## Install
1. Copy the `FarmAtlas` folder into `World of Warcraft\_forever_\Interface\AddOns\` (the folder name for Forever may differ on your machine).
2. You should end up with `...\AddOns\FarmAtlas\FarmAtlas.toc`.
3. Start the game. If it says the addon is out of date, tick "Load out of date AddOns" at character select.

## Use
| Command | What it does |
|---|---|
| `/fa` | open or close the window |
| `/fa options` | open the Options tab |
| `/fa stats` | how many records are stored |
| `/fa log [n]` | show the last n log lines |
| `/fa debug [level]` | show or set the log level (off, error, warn, info, debug) |
| `/fa reset` | put all settings back to defaults |

The minimap button: left click opens the window, right click opens Options, drag to move it around the edge.
If something breaks, run `/console scriptErrors 1` to see Lua errors on screen.

## Develop
Run the tests from the repo root (needs plain Lua 5.1): `lua tests/run.lua`.
`CLAUDE.md` explains how the code is organised; `docs/DATA_MODEL.md` describes what is stored.
