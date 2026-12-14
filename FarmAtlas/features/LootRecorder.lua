-- features/LootRecorder.lua
-- Records every loot window as one drop record (milestone 2). This file only talks to the game:
-- it collects the raw facts and hands them to core/Classify.lua, which decides the category and
-- builds the record. Main.lua registers the events listed in Handlers and calls them safely.
--
-- Rules (see CLAUDE.md):
--   * features.recordDrops is checked every time an event arrives, never once at startup.
--   * No automation: this only listens to what the player does.
--   * Money is the change in the character's coin around the window, saved shortly after it
--     closes. It is 0 when the window had no coin line, or when the coin was left behind.
local _, NS = ...
local C, S, L, R, K = NS.C, NS.Settings, NS.Log, NS.Records, NS.Classify

local Rec = {}
NS.LootRecorder = Rec

local gather = nil        -- last successful gather cast: { category, t, name, usedGuid }
local sentTarget = {}     -- castGUID -> name of the node being gathered (only for gather spells)
local pending = nil       -- the open window waiting to be saved
local recent = {}      -- recently saved drops, for revisit checks: { guid, t, category, srcType, id }

local function enabled() return S.Get("features.recordDrops") end

local function spellNameOf(spellId)
    if spellId and C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellId) end
    return nil
end

--- Item name for display, or nil when the game has not cached it yet.
function Rec.ItemName(itemId)
    if C_Item and C_Item.GetItemInfo then
        local name = C_Item.GetItemInfo(itemId)
        if type(name) == "string" then return name end
    end
    return nil
end

local function playerLocation()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local loc = { mapID = mapID }
    local position = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    if position and position.GetXY then
        local x, y = position:GetXY()
        loc.x, loc.y = x, y
    end
    return loc
end

-- Gather spell tracking ------------------------------------------------------------------------

local function onSent(unit, target, castGUID, spellId)
    if unit ~= "player" or not enabled() then return end
    if K.GatherCategory(spellId, spellNameOf(spellId)) and castGUID and type(target) == "string" and target ~= "" then
        sentTarget[castGUID] = target
    end
end

local function onCastWorked(unit, castGUID, spellId)
    if unit ~= "player" or not enabled() then return end
    local category = K.GatherCategory(spellId, spellNameOf(spellId))
    if not category then return end
    gather = { category = category, t = GetTime(), name = castGUID and sentTarget[castGUID] or nil }
    sentTarget = {}
    L.debug("loot", "gather cast %s (%s) on %s", tostring(spellNameOf(spellId)), category, tostring(gather.name))
end

-- Loot windows ---------------------------------------------------------------------------------

local function finalize(snap)
    if snap.done then return end
    snap.done = true
    if pending == snap then pending = nil end
    if not enabled() then return end

    local money = 0
    if snap.hasMoney then money = math.max(0, GetMoney() - snap.moneyBefore) end

    local fields, info = K.BuildDrop({
        guid = snap.guid, srcName = snap.srcName, slots = snap.slots, money = money,
        gather = snap.gather, now = snap.now, loc = snap.loc,
    })
    if not fields then
        -- A window that held slots but gave nothing readable is unexpected: say so at warn level.
        local level = (#snap.slots > 0) and "warn" or "debug"
        L[level]("loot", "no drop saved: %s (%d slot(s), first link: %s)", tostring(info), #snap.slots,
            tostring(snap.slots[1] and snap.slots[1].link))
        return
    end
    local again = K.FindRepeat(recent, snap.guid, fields.category, fields.src.type, snap.now)
    if again then
        if fields.money and R.AddMoneyToDrop(again.id, fields.money) then
            L.info("loot", "revisit: added %d copper to the %s drop from this source", fields.money, fields.category)
        else
            L.debug("loot", "same source and category opened again, nothing new to save")
        end
        return
    end
    local ok, result = R.AddDrop(fields)
    if not ok then
        L.warn("loot", "drop not saved: %s", tostring(result))
        return
    end
    K.Remember(recent, { guid = snap.guid, t = snap.now, category = fields.category,
        srcType = fields.src.type, id = result }, snap.now)
    if info.gatherUsed and snap.gather then snap.gather.usedGuid = snap.guid end
    L.info("loot", "saved %s drop from %s: %d item line(s), %d copper", fields.category,
        tostring(fields.src.name or fields.src.id or fields.src.type), #fields.items, fields.money or 0)
end

local function onLootOpened()
    L.info("loot", "LOOT_OPENED received (recording %s)", tostring(enabled()))
    if not enabled() then return end
    if pending then finalize(pending) end       -- the previous window is saved before a new one starts

    local now = GetTime()
    local slots, hasMoney, guid = {}, false, nil
    for slot = 1, GetNumLootItems() do
        local slotType = GetLootSlotType(slot)
        if slotType == C.LOOT.SLOT_MONEY then
            hasMoney = true
        elseif slotType == C.LOOT.SLOT_ITEM then
            local _, _, quantity = GetLootSlotInfo(slot)
            slots[#slots + 1] = { link = GetLootSlotLink(slot), q = quantity or 1 }
        end
        if not guid and GetLootSourceInfo then guid = GetLootSourceInfo(slot) end
    end

    if #slots == 0 and not hasMoney then
        L.warn("loot", "window opened but no readable loot slots (GetNumLootItems=%d)", GetNumLootItems())
    end

    local srcName = nil
    if guid and UnitGUID("target") == guid then srcName = UnitName("target") end

    pending = {
        guid = guid, srcName = srcName, slots = slots, hasMoney = hasMoney, gather = gather,
        moneyBefore = GetMoney(), now = now, loc = playerLocation(),
    }
    L.debug("loot", "window opened: %d item slot(s), coin line: %s, source %s", #slots, tostring(hasMoney), tostring(guid))
end

local function onLootClosed()
    local snap = pending
    if not snap then return end
    if snap.hasMoney then
        C_Timer.After(C.LOOT.MONEY_SETTLE_SECONDS, function()
            local ok, err = pcall(finalize, snap)
            if not ok then L.error("loot", "saving the drop failed: %s", tostring(err)) end
        end)
    else
        finalize(snap)
    end
end

--- Event name -> handler. Main.lua registers each name and calls the handler through its guard.
Rec.Handlers = {
    LOOT_OPENED = onLootOpened,
    LOOT_CLOSED = onLootClosed,
    UNIT_SPELLCAST_SENT = onSent,
    UNIT_SPELLCAST_SUCCEEDED = onCastWorked,
    UNIT_SPELLCAST_CHANNEL_START = onCastWorked,
}
