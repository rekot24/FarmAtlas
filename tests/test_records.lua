-- tests/test_records.lua
return function(T, H)
    local test, eq, truthy, falsy = T.test, T.eq, T.truthy, T.falsy

    local function herbDrop(overrides)
        local fields = {
            category = "herb",
            src = { type = "GameObject", id = 1618, name = "Peacebloom" },
            items = { { id = 2447, q = 2 } },
            loc = { mapID = 1429, x = 0.352, y = 0.581 },
        }
        for k, v in pairs(overrides or {}) do fields[k] = v end
        return fields
    end

    test("records: Init creates the structure and keeps the machine id on a second Init", function()
        local NS = H.newNS()
        local db = {}
        NS.Records.Init(db)
        local id = NS.Records.MachineId()
        truthy(string.find(id, "^m%x%x%x%x%x%x%x%x$"), "machine id looks like m + 8 hex digits")
        NS.Records.Init(db)
        eq(NS.Records.MachineId(), id)
        eq(#db.records.drops, 0)
        eq(#db.records.prices, 0)
    end)

    test("records: ids are unique and start with the machine id", function()
        local NS = H.readyNS()
        local seen = {}
        for _ = 1, 200 do
            local id = NS.Records.NewId()
            falsy(seen[id], "duplicate id " .. id)
            seen[id] = true
            eq(string.sub(id, 1, #NS.Records.MachineId()), NS.Records.MachineId())
        end
    end)

    test("records: a herb node with two of one item is stored as one drop", function()
        local NS, db = H.readyNS()
        local ok, id = NS.Records.AddDrop(herbDrop())
        truthy(ok, tostring(id))
        local drops, prices = NS.Records.Counts()
        eq(drops, 1)
        eq(prices, 0)
        local rec = db.records.drops[1]
        eq(rec.kind, "drop")
        eq(rec.v, 1)
        eq(rec.id, id)
        eq(rec.items[1].q, 2)
        eq(rec.machine, NS.Records.MachineId())
    end)

    test("records: a bonus drop keeps both items in the same record", function()
        local NS, db = H.readyNS()
        truthy(NS.Records.AddDrop(herbDrop({ items = { { id = 2447, q = 3 }, { id = 2453, q = 1 } } })))
        eq(#db.records.drops, 1)
        eq(#db.records.drops[1].items, 2)
    end)

    test("records: a mob that drops only money is accepted; an empty drop is not", function()
        local NS = H.readyNS()
        truthy(NS.Records.AddDrop({ category = "mob", src = { type = "Creature", id = 299 }, items = {}, money = 35 }))
        local ok, reason = NS.Records.AddDrop({ category = "mob", src = { type = "Creature", id = 299 }, items = {} })
        falsy(ok)
        truthy(string.find(reason, "no items", 1, true))
    end)

    test("records: bad drops are rejected, logged and never stored", function()
        local NS, db = H.readyNS()
        local cases = {
            { "unknown category", herbDrop({ category = "treasure" }) },
            { "zero quantity", herbDrop({ items = { { id = 2447, q = 0 } } }) },
            { "fractional quantity", herbDrop({ items = { { id = 2447, q = 1.5 } } }) },
            { "bad item id", herbDrop({ items = { { id = -5, q = 1 } } }) },
            { "bad source type", herbDrop({ src = { type = "Banana" } }) },
            { "negative money", herbDrop({ money = -1 }) },
            { "x without y", herbDrop({ loc = { mapID = 1429, x = 0.5 } }) },
            { "x out of range", herbDrop({ loc = { mapID = 1429, x = 1.5, y = 0.5 } }) },
            { "no source", herbDrop({ src = false }) },
        }
        for _, case in ipairs(cases) do
            local ok = NS.Records.AddDrop(case[2])
            falsy(ok, case[1] .. " should be rejected")
        end
        eq(#db.records.drops, 0)
        eq(#db.log, #cases, "each rejection is logged at warn level")
    end)

    test("records: an unreadable source id and missing position are allowed", function()
        local NS = H.readyNS()
        local fields = herbDrop({ src = { type = "Unknown" } })
        fields.loc = nil
        truthy(NS.Records.AddDrop(fields))
    end)

    test("records: price observations validate and store", function()
        local NS, db = H.readyNS()
        local ok, id = NS.Records.AddPrice({ item = 2447, minPrice = 49, qty = 6976, median = 55, listings = 23 })
        truthy(ok, tostring(id))
        eq(#db.records.prices, 1)
        eq(db.records.prices[1].minPrice, 49)
        eq(db.records.prices[1].faction, "Neutral", "faction falls back to Neutral outside the game")
    end)

    test("records: bad prices are rejected", function()
        local NS, db = H.readyNS()
        falsy(NS.Records.AddPrice({ item = 2447, minPrice = -1, qty = 5 }))
        falsy(NS.Records.AddPrice({ item = 2447, minPrice = 49.5, qty = 5 }))
        falsy(NS.Records.AddPrice({ item = 0, minPrice = 49, qty = 5 }))
        falsy(NS.Records.AddPrice({ item = 2447, minPrice = 49 }))
        eq(#db.records.prices, 0)
    end)

    test("records: identity comes from the game when its functions exist", function()
        local NS = H.readyNS()
        UnitName = function() return "Rolla" end
        GetRealmName = function() return "TestRealm" end
        UnitFactionGroup = function() return "Horde" end
        local who = NS.Records.Identity()
        UnitName, GetRealmName, UnitFactionGroup = nil, nil, nil
        eq(who.char, "Rolla")
        eq(who.realm, "TestRealm")
        eq(who.faction, "Horde")
    end)

    test("records: two machines never produce the same id, so merging is a plain union", function()
        local seen, clashes = {}, 0
        for _ = 1, 2 do
            local NS = H.readyNS()
            for _ = 1, 100 do
                local id = NS.Records.NewId()
                if seen[id] then clashes = clashes + 1 end
                seen[id] = true
            end
        end
        eq(clashes, 0)
    end)

    test("records: an empty realm name from the game still gives a valid identity (Forever returns one)", function()
        local NS, db = H.readyNS()
        local saved = { GetRealmName = GetRealmName, GetNormalizedRealmName = GetNormalizedRealmName }
        local ok, err = pcall(function()
            GetRealmName = function() return "" end
            GetNormalizedRealmName = nil
            truthy(NS.Records.AddDrop(herbDrop()), "drop saved with an empty realm name")
            eq(NS.Records.Drops()[1].realm, NS.C.UNKNOWN_NAME)
            -- the normalized name is the better fallback when the game has it
            GetNormalizedRealmName = function() return "Forever-1" end
            truthy(NS.Records.AddDrop(herbDrop()))
            eq(NS.Records.Drops()[2].realm, "Forever-1")
            eq(#db.records.drops, 2)
        end)
        GetRealmName, GetNormalizedRealmName = saved.GetRealmName, saved.GetNormalizedRealmName
        if not ok then error(err, 0) end
    end)

    test("records: coin picked up on a later visit is added to the same drop", function()
        local NS, db = H.readyNS()
        local _, id = NS.Records.AddDrop(herbDrop({ category = "mob", src = { type = "Creature", id = 2252 }, loc = nil }))
        truthy(NS.Records.AddMoneyToDrop(id, 60))
        eq(NS.Records.Drops()[1].money, 60)
        truthy(NS.Records.AddMoneyToDrop(id, 5))
        eq(NS.Records.Drops()[1].money, 65)
        eq(#db.records.drops, 1, "still one record")
        local ok = NS.Records.AddMoneyToDrop(id, 0); falsy(ok, "zero coin is refused")
        ok = NS.Records.AddMoneyToDrop(id, -3); falsy(ok, "negative coin is refused")
        ok = NS.Records.AddMoneyToDrop(id, 1.5); falsy(ok, "fractions of copper are refused")
        ok = NS.Records.AddMoneyToDrop("no-such-id", 10); falsy(ok, "unknown id is refused")
    end)
end
