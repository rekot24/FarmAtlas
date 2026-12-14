-- core/PriceCapture.lua
-- Turns what the auction house shows into price records (dev-standards Layers 4 and 9). Pure logic: no
-- WoW functions, so it is unit-tested outside the game. features/PriceRecorder.lua reads the game and
-- hands plain tables to the functions here.
local _, NS = ...
local C = NS.C

local P = {}
NS.PriceCapture = P

local function isInt(v) return type(v) == "number" and v == v and v == math.floor(v) end

--- Summarize a set of listings.
-- @param listings table  { { price = copper per item, qty = how many }, ... }; bad rows are ignored
-- @return table|nil  { minPrice, qty, median, listings } or nil when no row was usable
function P.Summarize(listings)
    if type(listings) ~= "table" then return nil end
    local rows = {}
    for _, row in ipairs(listings) do
        if type(row) == "table" and isInt(row.price) and row.price > 0 and isInt(row.qty) and row.qty > 0 then
            rows[#rows + 1] = { price = row.price, qty = row.qty }
        end
    end
    if #rows == 0 then return nil end
    table.sort(rows, function(a, b) return a.price < b.price end)

    local total = 0
    for _, row in ipairs(rows) do total = total + row.qty end
    local median, running = rows[#rows].price, 0
    for _, row in ipairs(rows) do
        running = running + row.qty
        if running >= total / 2 then median = row.price; break end
    end
    return { minPrice = rows[1].price, qty = total, median = median, listings = #rows }
end

--- One row of the browse list (an item with its lowest price and total quantity).
-- @return table|nil, string|nil  { item, minPrice, qty } or nil plus the reason
function P.BrowseRow(row)
    if type(row) ~= "table" then return nil, "no row" end
    local item = type(row.itemKey) == "table" and row.itemKey.itemID or nil
    if not (isInt(item) and item > 0) then return nil, "no item id" end
    if not (isInt(row.minPrice) and row.minPrice > 0) then return nil, "no usable price" end
    if not (isInt(row.totalQuantity) and row.totalQuantity >= 0) then return nil, "no quantity" end
    return { item = item, minPrice = row.minPrice, qty = row.totalQuantity }
end

--- Rate limit: true (and remembered) when this item has not been taken for this kind of look within
-- the interval. `seen` is a plain table the caller keeps; `now` is any steady clock in seconds.
function P.TakeSlot(seen, item, kind, now)
    local key = tostring(item) .. ":" .. tostring(kind)
    local last = seen[key]
    if last and (now - last) < C.PRICE.MIN_INTERVAL_SECONDS then return false end
    seen[key] = now
    return true
end

--- The newest price record of an item and how many records exist for it.
-- @return table|nil, number
function P.Latest(prices, item)
    local latest, count = nil, 0
    for i = #prices, 1, -1 do
        if prices[i].item == item then
            count = count + 1
            latest = latest or prices[i]
        end
    end
    return latest, count
end

--- Item ids in the price records that a typed query means, most recently seen first.
-- The query can be an item id, an item link, or part of an item name (case-insensitive).
-- @param nameOf function  item id -> name or nil
function P.Match(prices, query, nameOf)
    local found, taken = {}, {}
    if type(query) ~= "string" or query == "" then return found end
    local wanted = tonumber(query) or tonumber(string.match(query, "item:(%d+)"))
    local needle = string.lower(query)
    for i = #prices, 1, -1 do
        local id = prices[i].item
        if not taken[id] then
            taken[id] = true
            local hit = false
            if wanted then
                hit = (id == wanted)
            else
                local name = nameOf and nameOf(id) or nil
                hit = type(name) == "string" and string.find(string.lower(name), needle, 1, true) ~= nil
            end
            if hit then found[#found + 1] = id end
        end
    end
    return found
end
