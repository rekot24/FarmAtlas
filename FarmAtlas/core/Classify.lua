-- core/Classify.lua
-- Turns a loot window into a drop record (dev-standards Layers 4 and 9). Pure logic: no WoW
-- functions, so it is unit-tested outside the game. features/LootRecorder.lua gathers the raw facts
-- from the game and hands them to BuildDrop.
--
-- The loot source decides the category, not the last cast (see CLAUDE.md, facts about Forever):
--   Creature   -> mob, or skin when a Skinning cast just succeeded
--   GameObject -> herb / ore / fish when a matching gather cast just succeeded, otherwise chest
--   Item or anything else -> other
local _, NS = ...
local C = NS.C

local K = {}
NS.Classify = K

--- Split a GUID such as "Creature-0-4379-0-1146-2252-0000ABCDEF" into its type and object id.
-- Server, instance and spawn fields are obfuscated per corpse; only type and id are usable.
-- @return string, number|nil  the type ("Unknown" when the GUID is missing or odd) and the id
function K.ParseGuid(guid)
    if type(guid) ~= "string" or guid == "" then return "Unknown", nil end
    local parts = {}
    for piece in string.gmatch(guid, "[^-]+") do parts[#parts + 1] = piece end
    local srcType = parts[1]
    if not C.SOURCE_TYPE_SET[srcType] or srcType == "Unknown" then return "Unknown", nil end
    if srcType == "Creature" or srcType == "GameObject" then
        local id = tonumber(parts[C.GUID_ID_FIELD])
        if id and id > 0 and id == math.floor(id) then return srcType, id end
        return srcType, nil
    end
    return srcType, nil
end

--- The item id inside an item link ("|cff...|Hitem:2447::::|h[Peacebloom]|h|r"), or nil.
function K.ItemIdFromLink(link)
    if type(link) ~= "string" then return nil end
    local id = tonumber(string.match(link, "item:(%d+)"))
    if id and id > 0 then return id end
    return nil
end

--- Which gather category a successful spell cast stands for, or nil when it is not a gather spell.
function K.GatherCategory(spellId, spellName)
    local byId = spellId and C.GATHER.SPELL_IDS[spellId]
    if byId then return byId end
    if type(spellName) == "string" then return C.GATHER.SPELL_NAMES[string.lower(spellName)] end
    return nil
end

local function isFresh(gather, now)
    return gather ~= nil and type(gather.t) == "number" and type(now) == "number"
        and now >= gather.t and (now - gather.t) <= C.GATHER.WINDOW_SECONDS
end

--- Decide the category of one loot window.
-- @param srcType string  from ParseGuid
-- @param gather table|nil  { category, t, usedGuid? } of the last successful gather cast
-- @param now number  the clock gather.t was taken from
-- @param guid string|nil  the loot source GUID
-- @return string, boolean  the category and whether the gather cast was used to decide it
function K.Category(srcType, gather, now, guid)
    -- A cast already spent on a different source (a chest opened after a herb) no longer applies.
    if gather and gather.usedGuid and gather.usedGuid ~= guid then gather = nil end
    local fresh = isFresh(gather, now)
    local g = fresh and gather.category or nil

    if srcType == "Creature" then
        if g == "skin" then return "skin", true end
        return "mob", false
    elseif srcType == "GameObject" then
        if g == "herb" or g == "ore" or g == "fish" then return g, true end
        return "chest", false
    elseif srcType == "Unknown" then
        if g == "fish" then return "fish", true end   -- fishing loot may arrive without a usable GUID
        return "other", false
    end
    return "other", false
end

--- Add up repeated item ids (the same item in two slots) keeping first-seen order.
-- @param list table  { { id = n, q = n }, ... }
function K.MergeItems(list)
    local merged, position = {}, {}
    for _, item in ipairs(list) do
        local at = position[item.id]
        if at then
            merged[at].q = merged[at].q + item.q
        else
            merged[#merged + 1] = { id = item.id, q = item.q }
            position[item.id] = #merged
        end
    end
    return merged
end

--- Build the fields for Records.AddDrop from the raw facts of one loot window.
-- @param snap table  { guid, srcName, slots = { { link=, q= }, ... }, money = copper, gather, now, loc }
-- @return table|nil, table|string  the fields plus { gatherUsed = bool }, or nil plus the reason
function K.BuildDrop(snap)
    if type(snap) ~= "table" then return nil, "no loot snapshot" end

    local items = {}
    for _, slot in ipairs(snap.slots or {}) do
        local id = K.ItemIdFromLink(slot.link)
        local q = tonumber(slot.q)
        if id and q and q >= 1 and q == math.floor(q) then
            items[#items + 1] = { id = id, q = q }
        end
    end
    items = K.MergeItems(items)

    local money = tonumber(snap.money) or 0
    if money < 0 or money ~= math.floor(money) then money = 0 end
    if #items == 0 and money == 0 then return nil, "nothing was looted" end

    local srcType, srcId = K.ParseGuid(snap.guid)
    local category, gatherUsed = K.Category(srcType, snap.gather, snap.now, snap.guid)

    local src = { type = srcType, id = srcId }
    -- The cast target names the node, but only when that cast is what decided the category.
    local name = snap.srcName
    if (type(name) ~= "string" or name == "") and gatherUsed and snap.gather then name = snap.gather.name end
    if type(name) == "string" and name ~= "" then src.name = name end

    local fields = { category = category, src = src, items = items }
    if money > 0 then fields.money = money end

    local loc = snap.loc
    if type(loc) == "table" and type(loc.mapID) == "number" then
        fields.loc = { mapID = loc.mapID }
        if type(loc.x) == "number" and type(loc.y) == "number" and loc.x >= 0 and loc.x <= 1 and loc.y >= 0 and loc.y <= 1 then
            fields.loc.x, fields.loc.y = loc.x, loc.y
        end
    end
    return fields, { gatherUsed = gatherUsed }
end

-- Revisits ----------------------------------------------------------------------------------------
-- A window is a revisit when it is the same source and category as a drop already saved. Items are
-- recorded when the window opens (what dropped), so a revisit never adds items; only coin taken on the
-- later visit is new. Skinning a corpse you just looted has the same source but another category, so it
-- is a new drop. A corpse is remembered for a long time (it stays on the ground), a node only briefly
-- because it respawns, and a respawned node may share its GUID.

--- The remembered entry this window revisits, or nil.
-- @param recent table|nil  list of { guid, t, category, srcType, id }
-- @param guid string|nil, category string, srcType string, now number  this window (same clock as entry.t)
function K.FindRepeat(recent, guid, category, srcType, now)
    if type(recent) ~= "table" or not guid or guid == "" or type(now) ~= "number" then return nil end
    local window = (srcType == "Creature") and C.LOOT.CORPSE_MEMORY_SECONDS or C.LOOT.REPEAT_WINDOW_SECONDS
    for i = #recent, 1, -1 do
        local entry = recent[i]
        if entry.guid == guid and entry.category == category and type(entry.t) == "number"
            and now >= entry.t and (now - entry.t) <= window then
            return entry
        end
    end
    return nil
end

--- Remember a saved drop; forgets entries older than the corpse memory and keeps the newest RECENT_MAX.
function K.Remember(recent, entry, now)
    for i = #recent, 1, -1 do
        if type(recent[i].t) ~= "number" or (now - recent[i].t) > C.LOOT.CORPSE_MEMORY_SECONDS then
            table.remove(recent, i)
        end
    end
    recent[#recent + 1] = entry
    while #recent > C.LOOT.RECENT_MAX do table.remove(recent, 1) end
end
