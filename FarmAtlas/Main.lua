-- Main.lua
-- Wiring only: start the core modules, build the UI after login, and handle slash commands.
-- No feature logic lives here.
local ADDON_NAME, NS = ...
local C, S, L, R, F, P = NS.C, NS.Settings, NS.Log, NS.Records, NS.Format, NS.PriceCapture

-- Run fn; on error log it. While DEV_MODE is on the error is re-thrown so it is impossible to miss.
local function safely(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        L.error("core", "%s failed: %s", label, tostring(err))
        if C.DEV_MODE then error(label .. " failed: " .. tostring(err), 0) end
    end
    return ok
end

local function initCore()
    FarmAtlasDB = FarmAtlasDB or {}
    local db = FarmAtlasDB
    db.settings = db.settings or {}
    db.log = db.log or {}
    db.ui = db.ui or {}
    NS.db = db

    local repairs = S.Init(db.settings)   -- order matters: settings first, the rest follow them
    L.Init(db.log)
    R.Init(db)
    for _, message in ipairs(repairs) do L.warn("settings", "%s", message) end

    local drops, prices = R.Counts()
    L.info("core", "FarmAtlas %s loaded (schema %d, %d drops, %d prices)", C.VERSION, C.SCHEMA_VERSION, drops, prices)
end

-- Slash commands ---------------------------------------------------------------------------------

local function showHelp()
    L.Chat("commands:")
    L.Chat("  /fa            open or close the window")
    L.Chat("  /fa options    open the Options tab")
    L.Chat("  /fa stats      how many records are stored")
    L.Chat("  /fa price <item>   latest auction house price (item id, link or part of the name)")
    L.Chat("  /fa last [n]   show the last n saved drops (default " .. C.LOOT.LAST_SHOW_DEFAULT .. ")")
    L.Chat("  /fa log [n]    show the last n log lines (default " .. C.LOG_SHOW_DEFAULT .. ")")
    L.Chat("  /fa debug [off|error|warn|info|debug]   show or set the log level")
    L.Chat("  /fa reset      put all settings back to defaults")
end

local commands = {}

function commands.toggle() NS.UI.ToggleWindow() end
function commands.options() NS.UI.ShowWindow("Options") end

function commands.stats()
    local drops, prices = R.Counts()
    L.Chat(string.format("%d drop records, %d price records, machine id %s", drops, prices, R.MachineId()))
end

function commands.last(arg)
    local count = tonumber(arg) or C.LOOT.LAST_SHOW_DEFAULT
    local drops = R.Drops()
    if #drops == 0 then L.Chat("no drops saved yet") return end
    for i = math.max(1, #drops - count + 1), #drops do
        L.Chat(F.DropLine(drops[i], NS.LootRecorder.ItemName))
    end
end

function commands.price(arg)
    if arg == "" then L.Chat("usage: /fa price <item id, item link or part of the name>"); return end
    local prices = R.Prices()
    local ids = P.Match(prices, arg, NS.LootRecorder.ItemName)
    if #ids == 0 then
        L.Chat("no price saved for that yet. Open the auction house and look at the item first.")
        return
    end
    local now = time()
    for i = 1, math.min(#ids, C.PRICE.MATCH_SHOW_MAX) do
        local latest, count = P.Latest(prices, ids[i])
        L.Chat(F.PriceLine(NS.LootRecorder.ItemName(ids[i]), latest, count, now))
    end
    if #ids > C.PRICE.MATCH_SHOW_MAX then
        L.Chat(string.format("...and %d more matches; be more specific", #ids - C.PRICE.MATCH_SHOW_MAX))
    end
end

function commands.log(arg)
    local count = tonumber(arg) or C.LOG_SHOW_DEFAULT
    local lines = L.Lines(count)
    if #lines == 0 then L.Chat("the log is empty at the current log level") end
    for _, line in ipairs(lines) do L.Chat(line) end
end

function commands.debug(arg)
    if arg == "" then
        L.Chat("log level is " .. S.Get("debug.level") .. " (choices: " .. table.concat(C.LOG_LEVEL_ORDER, ", ") .. ")")
        return
    end
    local ok, reason = S.Set("debug.level", arg)
    if ok then L.Chat("log level set to " .. arg) else L.Chat("not changed: " .. tostring(reason)) end
end

function commands.reset()
    S.ResetAll()
    L.Chat("all settings are back to their defaults")
end

local function handleSlash(message)
    local command, arg = string.match(message or "", "^(%S*)%s*(.-)%s*$")
    command = string.lower(command or "")
    if command == "" then command = "toggle" end
    local handler = commands[command]
    if not handler then showHelp(); return end
    safely("/fa " .. command, handler, string.lower(arg or ""))
end

local function registerSlash()
    for i, name in ipairs(C.SLASH_COMMANDS) do
        _G["SLASH_FARMATLAS" .. i] = name
    end
    SlashCmdList["FARMATLAS"] = handleSlash
end

-- Events -------------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}   -- feature events, filled in at login from the feature modules
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        initCore()
    elseif event == "PLAYER_LOGIN" then
        registerSlash()
        safely("minimap button", NS.MinimapButton.Create)
        for _, feature in ipairs({ NS.LootRecorder, NS.PriceRecorder }) do
            for eventName, handler in pairs(feature.Handlers) do
                frame:RegisterEvent(eventName)
                handlers[eventName] = handler
            end
        end
        L.Chat("loaded. Type /fa to open the window.")
    elseif handlers[event] then
        safely(event, handlers[event], arg1, ...)
    end
end)
