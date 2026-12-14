-- tests/test_classify.lua
return function(T, H)
    local test, eq, truthy, falsy = T.test, T.eq, T.truthy, T.falsy
    local NS = H.newNS()
    local K = NS.Classify

    local PEACEBLOOM = "GameObject-0-4379-0-1146-1618-0000ABCDEF"
    local OGRE = "Creature-0-4379-0-1146-2252-0000ABCDEF"
    local link = function(id) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::::|h[Thing]|h|r" end

    test("classify: GUID parsing gives type and object id", function()
        local t, id = K.ParseGuid(PEACEBLOOM)
        eq(t, "GameObject"); eq(id, 1618)
        t, id = K.ParseGuid(OGRE)
        eq(t, "Creature"); eq(id, 2252)
    end)

    test("classify: odd or missing GUIDs become Unknown instead of erroring", function()
        eq(select(1, K.ParseGuid(nil)), "Unknown")
        eq(select(1, K.ParseGuid("")), "Unknown")
        eq(select(1, K.ParseGuid("Vehicle-0-1-2-3-4-5")), "Unknown")
        local t, id = K.ParseGuid("Creature-0-1-2-3-notanumber-5")
        eq(t, "Creature"); eq(id, nil)
        t, id = K.ParseGuid("Item-4379-0-4000000ABC")
        eq(t, "Item"); eq(id, nil)
    end)

    test("classify: item id comes out of a link, bad links give nil", function()
        eq(K.ItemIdFromLink(link(2447)), 2447)
        eq(K.ItemIdFromLink(nil), nil)
        eq(K.ItemIdFromLink("[Peacebloom]"), nil)
    end)

    test("classify: gather spells match by id then by name, case-insensitive", function()
        eq(K.GatherCategory(11993, nil), "herb")
        eq(K.GatherCategory(nil, "Herbalism"), "herb")
        eq(K.GatherCategory(nil, "MINING"), "ore")
        eq(K.GatherCategory(nil, "Skinning"), "skin")
        eq(K.GatherCategory(nil, "Fishing"), "fish")
        eq(K.GatherCategory(99999, "Fireball"), nil)
    end)

    test("classify: creature loot is a mob, even right after an interrupted herb cast", function()
        local cat = K.Category("Creature", { category = "herb", t = 100 }, 105, OGRE)
        eq(cat, "mob")
    end)

    test("classify: skinning succeeds on a creature -> skin", function()
        local cat, used = K.Category("Creature", { category = "skin", t = 100 }, 102, OGRE)
        eq(cat, "skin"); truthy(used)
    end)

    test("classify: node with a fresh gather cast -> herb, ore or fish", function()
        eq(K.Category("GameObject", { category = "herb", t = 100 }, 103, PEACEBLOOM), "herb")
        eq(K.Category("GameObject", { category = "ore", t = 100 }, 103, PEACEBLOOM), "ore")
        eq(K.Category("GameObject", { category = "fish", t = 100 }, 120, PEACEBLOOM), "fish")
    end)

    test("classify: a stale gather cast no longer counts, node becomes a chest", function()
        local cat, used = K.Category("GameObject", { category = "herb", t = 100 }, 100 + NS.C.GATHER.WINDOW_SECONDS + 1, PEACEBLOOM)
        eq(cat, "chest"); falsy(used)
    end)

    test("classify: a gather cast already spent on another source is ignored", function()
        local gather = { category = "herb", t = 100, usedGuid = PEACEBLOOM }
        eq(K.Category("GameObject", gather, 105, "GameObject-0-4379-0-1146-2744-0000FFFFFF"), "chest")
        eq(K.Category("GameObject", gather, 105, PEACEBLOOM), "herb")   -- reopening the same node still counts
    end)

    test("classify: no gather cast, unknown source and item source", function()
        eq(K.Category("GameObject", nil, 100, PEACEBLOOM), "chest")
        eq(K.Category("Unknown", nil, 100, nil), "other")
        eq(K.Category("Item", { category = "herb", t = 100 }, 101, "x"), "other")
        eq(K.Category("Unknown", { category = "fish", t = 100 }, 110, nil), "fish")
    end)

    test("classify: duplicate items are added up in first-seen order", function()
        local merged = K.MergeItems({ { id = 2447, q = 1 }, { id = 2453, q = 1 }, { id = 2447, q = 2 } })
        eq(#merged, 2); eq(merged[1].id, 2447); eq(merged[1].q, 3); eq(merged[2].id, 2453)
    end)

    test("classify: BuildDrop makes a valid herb drop with a bonus item", function()
        local NS2, db = H.readyNS()
        local fields, info = NS2.Classify.BuildDrop({
            guid = PEACEBLOOM, srcName = "Wintersbite",
            slots = { { link = link(2044), q = 1 }, { link = link(2450), q = 1 } },
            gather = { category = "herb", t = 100 }, now = 104,
            loc = { mapID = 1429, x = 0.352, y = 0.581 },
        })
        truthy(fields, "fields built")
        truthy(info.gatherUsed)
        eq(fields.category, "herb"); eq(fields.src.id, 1618); eq(fields.src.name, "Wintersbite"); eq(#fields.items, 2)
        local ok, id = NS2.Records.AddDrop(fields)
        truthy(ok, tostring(id))
        eq(#db.records.drops, 1)
    end)

    test("classify: BuildDrop keeps coin-only mob loot and rejects empty windows", function()
        local NS2 = H.readyNS()
        local fields = NS2.Classify.BuildDrop({ guid = OGRE, slots = {}, money = 35 })
        truthy(fields); eq(fields.money, 35); eq(fields.category, "mob")
        local ok, id = NS2.Records.AddDrop(fields)
        truthy(ok, tostring(id))
        local none, reason = NS2.Classify.BuildDrop({ guid = OGRE, slots = {}, money = 0 })
        eq(none, nil); truthy(reason)
    end)

    test("classify: BuildDrop skips slots with bad links or quantities and bad money or location", function()
        local NS2 = H.readyNS()
        local fields = NS2.Classify.BuildDrop({
            guid = OGRE,
            slots = { { link = nil, q = 1 }, { link = link(2447), q = 0 }, { link = link(2447), q = 2 } },
            money = -5, loc = { mapID = 1429, x = 4, y = 0.5 },
        })
        eq(#fields.items, 1); eq(fields.items[1].q, 2)
        eq(fields.money, nil)
        eq(fields.loc.mapID, 1429); eq(fields.loc.x, nil)   -- bad coordinates dropped, map kept
        local ok = NS2.Records.AddDrop(fields)
        truthy(ok)
    end)

    local function recent(entry) return { entry } end
    local mobEntry = { guid = OGRE, t = 100, category = "mob", srcType = "Creature", id = "m-1" }

    test("classify: a corpse looted again within the corpse memory is a revisit; later or elsewhere is not", function()
        eq(K.FindRepeat(recent(mobEntry), OGRE, "mob", "Creature", 110), mobEntry)
        eq(K.FindRepeat(recent(mobEntry), OGRE, "mob", "Creature", 100 + NS.C.LOOT.CORPSE_MEMORY_SECONDS - 1), mobEntry)
        eq(K.FindRepeat(recent(mobEntry), OGRE, "mob", "Creature", 100 + NS.C.LOOT.CORPSE_MEMORY_SECONDS + 1), nil)
        eq(K.FindRepeat(recent(mobEntry), "Creature-0-1-0-9-2253-0000DD", "mob", "Creature", 105), nil)
        eq(K.FindRepeat(nil, OGRE, "mob", "Creature", 105), nil, "nothing saved yet")
        eq(K.FindRepeat(recent(mobEntry), nil, "mob", "Creature", 105), nil, "no GUID is never a revisit")
    end)

    test("classify: a node only counts as reopened for a short time, since it respawns", function()
        local node = { guid = PEACEBLOOM, t = 100, category = "herb", srcType = "GameObject", id = "m-2" }
        eq(K.FindRepeat(recent(node), PEACEBLOOM, "herb", "GameObject", 130), node)
        eq(K.FindRepeat(recent(node), PEACEBLOOM, "herb", "GameObject", 100 + NS.C.LOOT.REPEAT_WINDOW_SECONDS + 1), nil)
    end)

    test("classify: skinning a corpse right after looting it is a new drop, not a revisit", function()
        eq(K.FindRepeat(recent(mobEntry), OGRE, "skin", "Creature", 103), nil)
        local skinEntry = { guid = OGRE, t = 100, category = "skin", srcType = "Creature", id = "m-3" }
        eq(K.FindRepeat(recent(skinEntry), OGRE, "skin", "Creature", 105), skinEntry, "reopened skinning window")
    end)

    test("classify: Remember keeps the newest entries only and drops expired ones", function()
        local list = {}
        for n = 1, NS.C.LOOT.RECENT_MAX + 5 do
            K.Remember(list, { guid = "Creature-0-1-0-9-" .. n .. "-0", t = 100 + n, category = "mob", srcType = "Creature", id = "m-" .. n }, 100 + n)
        end
        eq(#list, NS.C.LOOT.RECENT_MAX)
        eq(list[#list].id, "m-" .. (NS.C.LOOT.RECENT_MAX + 5))
        K.Remember(list, { guid = "x", t = 5000, category = "mob", srcType = "Creature", id = "late" }, 5000)
        eq(#list, 1, "everything older than the corpse memory is forgotten")
    end)
end
