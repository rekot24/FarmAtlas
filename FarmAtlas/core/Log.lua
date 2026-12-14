-- core/Log.lua
-- One place for all diagnostic output (dev-standards Layers 3 and 7).
--   Log.error / warn / info / debug (category, format, ...)
-- Lines are kept in SavedVariables (a ring buffer) so they survive a reload and can be read with
-- "/fa log". The level, chat echo and number of lines kept all come from the settings store and
-- change live. Nothing else in the addon calls print() for diagnostics.
-- Never log secrets or personal data.
local _, NS = ...
local C = NS.C

local L = {}
NS.Log = L

local buffer = nil
local level = C.LOG_DEFAULT_LEVEL
local toChat = false
local keep = C.LOG_DEFAULT_KEEP

local function stamp()
    local now = time and time() or 0
    return date and date("%Y-%m-%d %H:%M:%S", now) or tostring(now)
end

local function write(lvl, category, fmt, ...)
    if C.LOG_LEVELS[lvl] > C.LOG_LEVELS[level] then return end
    local ok, message = pcall(string.format, fmt, ...)
    if not ok then message = tostring(fmt) .. " [log format error]" end
    local line = string.format("%s [%s] %s: %s", stamp(), lvl, category, message)
    if buffer then
        buffer[#buffer + 1] = line
        local excess = #buffer - keep
        for _ = 1, excess do table.remove(buffer, 1) end
    end
    if toChat and print then print("|cff33ccffFarmAtlas|r " .. line) end
end

function L.error(category, fmt, ...) write("error", category, fmt, ...) end
function L.warn(category, fmt, ...) write("warn", category, fmt, ...) end
function L.info(category, fmt, ...) write("info", category, fmt, ...) end
function L.debug(category, fmt, ...) write("debug", category, fmt, ...) end

--- Always prints to chat (used for slash command replies, not for diagnostics).
function L.Chat(message)
    if print then print("|cff33ccffFarmAtlas|r " .. tostring(message)) end
end

--- Attach the saved buffer and follow the logging settings. Settings.Init must have run first.
-- @param logTable table  FarmAtlasDB.log
function L.Init(logTable)
    assert(type(logTable) == "table", "Log.Init needs a table")
    buffer = logTable
    local S = NS.Settings
    level = S.Get("debug.level")
    toChat = S.Get("debug.printToChat")
    keep = S.Get("debug.keepLines")
    S.Subscribe("debug.level", function(v) level = v end)
    S.Subscribe("debug.printToChat", function(v) toChat = v end)
    S.Subscribe("debug.keepLines", function(v) keep = v end)
end

--- The last `count` saved lines (all of them when count is nil), oldest first.
function L.Lines(count)
    local lines = buffer or {}
    if not count or count >= #lines then return lines end
    local out = {}
    for i = #lines - count + 1, #lines do out[#out + 1] = lines[i] end
    return out
end

function L.Clear()
    if not buffer then return end
    for i = #buffer, 1, -1 do buffer[i] = nil end
end
