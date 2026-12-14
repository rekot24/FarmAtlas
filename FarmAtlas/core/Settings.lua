-- core/Settings.lua
-- The settings store: single source of truth for every switch and value (dev-standards Layer 1).
--   * Values live in a table inside FarmAtlasDB, so WoW saves them for us at logout.
--   * Features read a setting every time they run, never once at startup, so a change takes effect
--     immediately with no reload and no "apply" button.
--   * Anything can subscribe to a key and is told when it changes.
-- This file uses no WoW functions, so it is unit-tested outside the game (tests/).
local _, NS = ...
local C = NS.C

local S = {}
NS.Settings = S

local entries = {}     -- key -> schema entry
local store = nil      -- the saved table
local listeners = {}   -- key -> { fn, ... };  the key "*" receives every change

-- Layer 6 two-mode error handling: loud while developing, quiet (but logged) in release.
local function fail(message)
    if C.DEV_MODE then error("FarmAtlas settings: " .. message, 3) end
    if NS.Log then NS.Log.error("settings", "%s", message) end
end

local function isFiniteNumber(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

-- Returns the cleaned-up value, or nil plus a reason when the value cannot be used.
local function coerce(entry, value)
    if entry.type == "boolean" then
        if type(value) ~= "boolean" then return nil, "expected true or false" end
        return value
    elseif entry.type == "number" then
        if not isFiniteNumber(value) then return nil, "expected a number" end
        if entry.min and value < entry.min then value = entry.min end
        if entry.max and value > entry.max then value = entry.max end
        if entry.step then
            local base = entry.min or 0
            value = base + math.floor((value - base) / entry.step + 0.5) * entry.step
            value = math.floor(value * 10000 + 0.5) / 10000   -- remove floating-point dust
            if entry.max and value > entry.max then value = entry.max end
        end
        return value
    elseif entry.type == "enum" then
        for _, allowed in ipairs(entry.values) do
            if allowed == value then return value end
        end
        return nil, "must be one of: " .. table.concat(entry.values, ", ")
    end
    return nil, "unknown setting type '" .. tostring(entry.type) .. "'"
end

local function notify(key, newValue, oldValue)
    for _, name in ipairs({ key, "*" }) do
        for _, fn in ipairs(listeners[name] or {}) do
            local ok, err = pcall(fn, newValue, oldValue, key)
            if not ok and NS.Log then
                NS.Log.error("settings", "listener for %s failed: %s", key, tostring(err))
            end
        end
    end
end

--- Attach the store to its saved table and fill in anything missing or invalid.
-- @param dbTable table  FarmAtlasDB.settings (created by the caller if it did not exist)
-- @return table  list of text lines describing values that had to be reset (for the log)
function S.Init(dbTable)
    assert(type(dbTable) == "table", "Settings.Init needs a table")
    store = dbTable
    entries = {}
    local repairs = {}
    for _, entry in ipairs(NS.SettingsSchema) do
        assert(not entries[entry.key], "duplicate setting key " .. entry.key)
        assert(entry.default ~= nil, "setting " .. entry.key .. " has no default")
        entries[entry.key] = entry
        local current = store[entry.key]
        if current == nil then
            store[entry.key] = entry.default
        else
            local good, reason = coerce(entry, current)
            if good == nil then
                repairs[#repairs + 1] = string.format("%s: saved value %s was invalid (%s); reset to default",
                    entry.key, tostring(current), reason)
                store[entry.key] = entry.default
            else
                store[entry.key] = good
            end
        end
    end
    return repairs
end

function S.IsReady()
    return store ~= nil
end

--- The list of setting definitions (used by the options screen).
function S.Schema()
    return NS.SettingsSchema
end

--- Read a setting. Unknown keys are a programming error (see fail()).
function S.Get(key)
    if not store then fail("settings used before Settings.Init"); return nil end
    local entry = entries[key]
    if not entry then fail("unknown setting '" .. tostring(key) .. "'"); return nil end
    local value = store[key]
    if value == nil then return entry.default end
    return value
end

--- Change a setting and tell subscribers. Numbers are clamped into range and snapped to their step.
-- @return boolean, string|nil  true on success; false plus a reason if the value is unusable
function S.Set(key, value)
    if not store then fail("settings used before Settings.Init"); return false, "not ready" end
    local entry = entries[key]
    if not entry then fail("unknown setting '" .. tostring(key) .. "'"); return false, "unknown setting" end
    local good, reason = coerce(entry, value)
    if good == nil then return false, reason end
    local old = store[key]
    if old == good then return true end
    store[key] = good
    notify(key, good, old)
    return true
end

--- Put one setting back to its default.
function S.Reset(key)
    local entry = entries[key]
    if not entry then fail("unknown setting '" .. tostring(key) .. "'"); return false end
    return S.Set(key, entry.default)
end

--- Put every setting back to its default.
function S.ResetAll()
    for _, entry in ipairs(NS.SettingsSchema) do
        S.Set(entry.key, entry.default)
    end
end

--- Call fn(newValue, oldValue, key) whenever the key changes. Use "*" for every key.
function S.Subscribe(key, fn)
    assert(type(fn) == "function", "Subscribe needs a function")
    if key ~= "*" and store and not entries[key] then fail("unknown setting '" .. tostring(key) .. "'"); return end
    listeners[key] = listeners[key] or {}
    table.insert(listeners[key], fn)
end

--- Test helper: forget the store and every subscription.
function S._ResetForTests()
    entries, store, listeners = {}, nil, {}
end
