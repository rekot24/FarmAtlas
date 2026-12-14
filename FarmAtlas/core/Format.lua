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

--- Seconds -> "just now", "12 min ago", "3 h ago", "2 d ago".
function F.Ago(seconds)
    seconds = tonumber(seconds) or 0
    if seconds < 60 then return "just now" end
    if seconds < 3600 then return math.floor(seconds / 60) .. " min ago" end
    if seconds < 86400 then return math.floor(seconds / 3600) .. " h ago" end
    return math.floor(seconds / 86400) .. " d ago"
end

--- One readable line for the latest price record of an item, e.g.
--   Peacebloom: 1s 20c lowest, 340 listed, median 1s 50c, 10 min ago (3 seen)
-- @param name string|nil  item name (falls back to "item <id>"); @param count number  how many observations exist
function F.PriceLine(name, rec, count, now)
    local label = name or ("item " .. tostring(rec.item or "?"))
    local parts = { F.Money(rec.minPrice) .. " lowest", (rec.qty or 0) .. " listed" }
    if rec.median then parts[#parts + 1] = "median " .. F.Money(rec.median) end
    parts[#parts + 1] = F.Ago((now or 0) - (rec.t or 0))
    return string.format("%s: %s (%d seen)", label, table.concat(parts, ", "), count or 1)
end
