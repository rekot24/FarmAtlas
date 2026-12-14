-- tests/helpers.lua
-- Loads the pure-logic modules of the addon into a fresh namespace table, the same way WoW does
-- (each file is called with the addon name and a shared table). Run tests from the repo root.
local H = {}

-- WoW provides these as globals; plain Lua calls them os.time / os.date.
time = time or os.time
date = date or os.date
math.randomseed(os.time())

local CORE_FILES = {
    "FarmAtlas/core/Constants.lua",
    "FarmAtlas/core/SettingsSchema.lua",
    "FarmAtlas/core/Settings.lua",
    "FarmAtlas/core/Log.lua",
    "FarmAtlas/core/Records.lua",
    "FarmAtlas/core/Classify.lua",
    "FarmAtlas/core/Format.lua",
    "FarmAtlas/core/PriceCapture.lua",
}

--- A fresh namespace with every core module loaded and nothing initialised.
function H.newNS()
    local NS = {}
    for _, path in ipairs(CORE_FILES) do
        local chunk = assert(loadfile(path))
        chunk("FarmAtlas", NS)
    end
    return NS
end

--- A namespace with settings, log and records all initialised on empty tables.
-- @return table, table  the namespace and the fake FarmAtlasDB
function H.readyNS()
    local NS = H.newNS()
    local db = { settings = {}, log = {} }
    NS.Settings.Init(db.settings)
    NS.Log.Init(db.log)
    NS.Records.Init(db)
    return NS, db
end

--- Run fn with print() replaced by a collector; returns the collected lines.
function H.capturePrint(fn)
    local lines = {}
    local original = print
    print = function(text) lines[#lines + 1] = text end
    local ok, err = pcall(fn)
    print = original
    if not ok then error(err, 0) end
    return lines
end

return H
