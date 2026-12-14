-- tests/test_format.lua
return function(T, H)
    local test, eq = T.test, T.eq
    local F = H.newNS().Format

    test("format: money splits into gold, silver and copper and skips zero parts", function()
        eq(F.Money(0), "0c")
        eq(F.Money(5), "5c")
        eq(F.Money(120), "1s 20c")
        eq(F.Money(10000), "1g")
        eq(F.Money(12345), "1g 23s 45c")
        eq(F.Money(nil), "0c")
        eq(F.Money(-3), "0c")
    end)

    test("format: a drop line shows category, source, items and money", function()
        local line = F.DropLine({
            category = "herb", src = { type = "GameObject", id = 1618, name = "Peacebloom" },
            items = { { id = 2447, q = 3 }, { id = 2453, q = 1 } }, money = 0,
        }, function(id) if id == 2447 then return "Peacebloom" end end)
        eq(line, "herb | Peacebloom (1618) | Peacebloom x3, item 2453 x1")
        eq(F.DropLine({ category = "mob", src = { type = "Creature" }, items = {}, money = 150 }),
            "mob | Creature | no items | 1s 50c")
    end)
end
