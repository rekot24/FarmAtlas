-- core/Records.lua
-- The record format and the append-only store (dev-standards Layer 9: data model first).
-- Two kinds of record exist today; the full field list is in docs/DATA_MODEL.md.
--   drop  = one loot window: what the source was, where, what came out, how much money
--   price = one auction house observation for one item
-- Records are only ever added, never edited. Every record has a unique id, so merging the data
-- of two computers later is just "take the union by id". Money is always whole copper.
-- This file uses WoW functions only inside Identity(), so the rest is unit-tested outside the game.
local _, NS = ...
local C = NS.C

local R = {}
NS.Records = R

local meta = nil       -- FarmAtlasDB.meta: schema version, machine id, id counter
local records = nil    -- FarmAtlasDB.records: { drops = {}, prices = {} }

local function isNumber(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end
local function isInt(v) return isNumber(v) and v == math.floor(v) end
local function isText(v) return type(v) == "string" and v ~= "" end

local function newMachineId()
    return string.format("%s%04x%04x", C.MACHINE_ID_PREFIX, math.random(0, 0xFFFF), math.random(0, 0xFFFF))
end

--- Attach to the saved database and create anything missing.
-- @param db table  FarmAtlasDB
function R.Init(db)
    assert(type(db) == "table", "Records.Init needs a table")
    db.meta = db.meta or {}
    meta = db.meta
    meta.schemaVersion = meta.schemaVersion or C.SCHEMA_VERSION
    meta.machineId = meta.machineId or newMachineId()
    meta.counter = meta.counter or 0
    db.records = db.records or {}
    records = db.records
    records.drops = records.drops or {}
    records.prices = records.prices or {}
end

function R.MachineId() return meta and meta.machineId or "unknown" end

--- A new unique record id: machine, unix time and a counter that never repeats on this machine.
function R.NewId()
    meta.counter = meta.counter + 1
    return string.format("%s-%d-%06d", meta.machineId, time and time() or 0, meta.counter)
end

-- The game can hand back nothing or an empty string for a name (Forever does for the realm);
-- try the fallback, then a fixed stand-in, so a record is never rejected for it.
local function nameOrFallback(value, fallback)
    if type(value) == "string" and value ~= "" then return value end
    if fallback then
        local alt = fallback()
        if type(alt) == "string" and alt ~= "" then return alt end
    end
    return C.UNKNOWN_NAME
end

--- Who is playing right now (character, realm, faction) plus this machine's id.
function R.Identity()
    local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
    if not C.FACTION_SET[faction] then faction = "Neutral" end
    return {
        char = nameOrFallback(UnitName and UnitName("player") or nil),
        realm = nameOrFallback(GetRealmName and GetRealmName() or nil, GetNormalizedRealmName),
        faction = faction,
        machine = R.MachineId(),
    }
end

-- Validation -----------------------------------------------------------------------------------

--- Check a drop record. @return boolean, string|nil  (false plus the first problem found)
function R.ValidateDrop(rec)
    if type(rec) ~= "table" then return false, "record is not a table" end
    if rec.kind ~= "drop" then return false, "kind must be 'drop'" end
    if rec.v ~= C.SCHEMA_VERSION then return false, "unsupported schema version" end
    if not isText(rec.id) then return false, "missing id" end
    if not (isInt(rec.t) and rec.t > 0) then return false, "bad time" end
    if not C.CATEGORY_SET[rec.category] then return false, "unknown category" end
    for _, field in ipairs({ "char", "realm", "machine" }) do
        if not isText(rec[field]) then return false, "missing " .. field end
    end

    local src = rec.src
    if type(src) ~= "table" then return false, "missing src" end
    if not C.SOURCE_TYPE_SET[src.type] then return false, "unknown src type" end
    if src.id ~= nil and not (isInt(src.id) and src.id > 0) then return false, "bad src id" end
    if src.name ~= nil and not isText(src.name) then return false, "bad src name" end

    if type(rec.items) ~= "table" then return false, "missing items list" end
    for i, item in ipairs(rec.items) do
        if type(item) ~= "table" then return false, "item " .. i .. " is not a table" end
        if not (isInt(item.id) and item.id > 0) then return false, "item " .. i .. " has a bad id" end
        if not (isInt(item.q) and item.q >= 1) then return false, "item " .. i .. " has a bad quantity" end
    end
    local money = rec.money or 0
    if not (isInt(money) and money >= 0) then return false, "bad money" end
    if #rec.items == 0 and money == 0 then return false, "drop has no items and no money" end

    local loc = rec.loc
    if loc ~= nil then
        if type(loc) ~= "table" then return false, "bad loc" end
        if not (isInt(loc.mapID) and loc.mapID > 0) then return false, "bad loc mapID" end
        local hasX, hasY = loc.x ~= nil, loc.y ~= nil
        if hasX ~= hasY then return false, "loc needs both x and y or neither" end
        if hasX then
            if not (isNumber(loc.x) and loc.x >= 0 and loc.x <= 1) then return false, "loc x out of range" end
            if not (isNumber(loc.y) and loc.y >= 0 and loc.y <= 1) then return false, "loc y out of range" end
        end
    end
    return true
end

--- Check a price record. @return boolean, string|nil
function R.ValidatePrice(rec)
    if type(rec) ~= "table" then return false, "record is not a table" end
    if rec.kind ~= "price" then return false, "kind must be 'price'" end
    if rec.v ~= C.SCHEMA_VERSION then return false, "unsupported schema version" end
    if not isText(rec.id) then return false, "missing id" end
    if not (isInt(rec.t) and rec.t > 0) then return false, "bad time" end
    for _, field in ipairs({ "char", "realm", "machine" }) do
        if not isText(rec[field]) then return false, "missing " .. field end
    end
    if not C.FACTION_SET[rec.faction] then return false, "unknown faction" end
    if not (isInt(rec.item) and rec.item > 0) then return false, "bad item id" end
    if not (isInt(rec.minPrice) and rec.minPrice >= 0) then return false, "bad minPrice" end
    if not (isInt(rec.qty) and rec.qty >= 0) then return false, "bad qty" end
    if rec.median ~= nil and not (isInt(rec.median) and rec.median >= 0) then return false, "bad median" end
    if rec.listings ~= nil and not (isInt(rec.listings) and rec.listings >= 0) then return false, "bad listings" end
    return true
end

-- Adding records -------------------------------------------------------------------------------

local function stamp(rec, kind, fields)
    local who = R.Identity()
    for k, v in pairs(fields) do rec[k] = v end
    rec.id = R.NewId()
    rec.v = C.SCHEMA_VERSION
    rec.kind = kind
    rec.t = rec.t or (time and time() or 0)
    rec.char, rec.realm, rec.faction, rec.machine = who.char, who.realm, who.faction, who.machine
    return rec
end

local function log(level, fmt, ...)
    if NS.Log then NS.Log[level]("records", fmt, ...) end
end

--- Add one loot window. `fields` holds category, src, items, money (optional) and loc (optional);
-- the id, time, character, realm, faction and machine are filled in here.
-- @return boolean, string  true plus the new id, or false plus the reason it was rejected
function R.AddDrop(fields)
    local rec = stamp({}, "drop", fields)
    local ok, reason = R.ValidateDrop(rec)
    if not ok then
        log("warn", "rejected drop record: %s", reason)
        return false, reason
    end
    records.drops[#records.drops + 1] = rec
    log("debug", "drop %s saved (%s)", rec.id, rec.category)
    return true, rec.id
end

--- Add one auction house observation. `fields` holds item, minPrice, qty and optionally
-- median and listings (all copper / counts).
function R.AddPrice(fields)
    local rec = stamp({}, "price", fields)
    local ok, reason = R.ValidatePrice(rec)
    if not ok then
        log("warn", "rejected price record: %s", reason)
        return false, reason
    end
    records.prices[#records.prices + 1] = rec
    log("debug", "price %s saved (item %d)", rec.id, rec.item)
    return true, rec.id
end

--- Add coin to a drop saved moments ago: the character came back to the same corpse and took the coin
-- it left behind. This is the one place a record changes after it was saved, and only its money.
-- @param id string  the drop's id (as AddDrop returned it)
-- @param copper number  whole copper, more than 0
-- @return boolean  false (and a warning in the log) when the id is unknown or the amount is bad
function R.AddMoneyToDrop(id, copper)
    if not (isInt(copper) and copper > 0) then
        log("warn", "coin not added to drop: bad amount")
        return false
    end
    local drops = records and records.drops or {}
    for i = #drops, math.max(1, #drops - 200), -1 do   -- recent drops are at the end
        if drops[i].id == id then
            drops[i].money = (drops[i].money or 0) + copper
            log("debug", "drop %s: +%d copper from a later visit", id, copper)
            return true
        end
    end
    log("warn", "coin not added to drop: unknown id")
    return false
end

--- @return number, number  how many drop records and price records are stored
function R.Counts()
    if not records then return 0, 0 end
    return #records.drops, #records.prices
end

--- The stored drop records (read-only by convention).
function R.Drops() return records and records.drops or {} end

--- The stored price records (read-only by convention).
function R.Prices() return records and records.prices or {} end
