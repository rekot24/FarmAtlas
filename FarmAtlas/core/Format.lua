-- core/Format.lua
-- Display-only text helpers. Money is stored as whole copper everywhere and only turned into
-- "1g 20s 5c" here (CLAUDE.md key decision). Pure logic, tested outside the game.
local _, NS = ...
local C = NS.C

local F = {}
NS.Format = F

--- 12345 -> "1g 23s 45c"; zero parts are left out; 0 -> "0c".
function F.Money(copper)
    copper = math.floor(tonumber(copper) or 0)
    if copper <= 0 then return "0c" end
    local gold = math.floor(copper / C.COPPER_PER_GOLD)
    local silver = math.floor((copper % C.COPPER_PER_GOLD) / C.COPPER_PER_SILVER)
    local rest = copper % C.COPPER_PER_SILVER
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "g" end
    if silver > 0 then parts[#parts + 1] = silver .. "s" end
    if rest > 0 then parts[#parts + 1] = rest .. "c" end
    return table.concat(parts, " ")
end

--- One readable line for a drop record, e.g.
--   herb | Peacebloom (1618) | Peacebloom x3, Swiftthistle x1 | 12s 5c
-- @param nameOf function|nil  item id -> name or nil (the game supplies it; falls back to "item <id>")
function F.DropLine(rec, nameOf)
    local items = {}
    for _, item in ipairs(rec.items or {}) do
        local name = nameOf and nameOf(item.id) or nil
        items[#items + 1] = string.format("%s x%d", name or ("item " .. item.id), item.q)
    end
    local src = rec.src or {}
    local source = src.name or src.type or "?"
    if src.id then source = string.format("%s (%d)", source, src.id) end
    local line = string.format("%s | %s | %s", rec.category or "?", source, #items > 0 and table.concat(items, ", ") or "no items")
    if rec.money and rec.money > 0 then line = line .. " | " .. F.Money(rec.money) end
    return line
end
