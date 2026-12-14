-- tests/test_price.lua
return function(T, H)
    local test, eq, truthy, falsy = T.test, T.eq, T.truthy, T.falsy
    local NS = H.newNS()
    local P = NS.PriceCapture
    local F = NS.Format

    test("price: a listing set gives lowest price, total quantity, median and listing count", function()
        local s = P.Summarize({
            { price = 500, qty = 10 }, { price = 300, qty = 5 }, { price = 900, qty = 20 }, { price = 400, qty = 15 },
        })
        eq(s.minPrice, 300); eq(s.qty, 50); eq(s.listings, 4)
        eq(s.median, 500, "half of the 50 items cost 500 or less")
    end)

    test("price: bad rows are ignored and an empty set gives nothing", function()
        local s = P.Summarize({ { price = 0, qty = 5 }, { price = 200, qty = 0 }, { price = -4, qty = 1 }, { price = 1.5, qty = 2 },
            { price = 250, qty = 3 }, "junk" })
        eq(s.minPrice, 250); eq(s.qty, 3); eq(s.listings, 1)
        eq(P.Summarize({}), nil)
        eq(P.Summarize(nil), nil)
    end)

    test("price: a browse row becomes price fields and rejects rows without a usable price", function()
        local f = P.BrowseRow({ itemKey = { itemID = 2447 }, minPrice = 120, totalQuantity = 340 })
        eq(f.item, 2447); eq(f.minPrice, 120); eq(f.qty, 340)
        eq(select(1, P.BrowseRow({ itemKey = { itemID = 2447 }, minPrice = 0, totalQuantity = 3 })), nil)
        eq(select(1, P.BrowseRow({ itemKey = {}, minPrice = 5, totalQuantity = 3 })), nil)
        eq(select(1, P.BrowseRow(nil)), nil)
    end)

    test("price: the same item is taken once per interval per kind of look", function()
        local seen = {}
        local gap = NS.C.PRICE.MIN_INTERVAL_SECONDS
        truthy(P.TakeSlot(seen, 2447, "b", 1000))
        falsy(P.TakeSlot(seen, 2447, "b", 1000 + gap - 1))
        truthy(P.TakeSlot(seen, 2447, "s", 1010), "a detailed search is its own slot")
        truthy(P.TakeSlot(seen, 2447, "b", 1000 + gap))
        truthy(P.TakeSlot(seen, 2450, "b", 1001), "another item is independent")
    end)

    local function price(item, t, minPrice)
        return { item = item, t = t, minPrice = minPrice, qty = 10 }
    end

    test("price: latest observation and count for an item", function()
        local prices = { price(1, 100, 50), price(2, 110, 70), price(1, 200, 60) }
        local last, count = P.Latest(prices, 1)
        eq(last.minPrice, 60); eq(count, 2)
        eq(select(1, P.Latest(prices, 9)), nil)
    end)

    test("price: a query matches by id, by link or by part of a name, newest seen first", function()
        local prices = { price(2447, 100, 50), price(2450, 150, 70), price(2447, 300, 60) }
        local names = { [2447] = "Peacebloom", [2450] = "Swiftthistle" }
        local nameOf = function(id) return names[id] end
        eq(P.Match(prices, "2447", nameOf)[1], 2447)
        eq(P.Match(prices, "|cffffffff|Hitem:2450::|h[Swiftthistle]|h|r", nameOf)[1], 2450)
        eq(P.Match(prices, "peace", nameOf)[1], 2447)
        local both = P.Match(prices, "e", nameOf)
        eq(#both, 2); eq(both[1], 2447, "seen most recently comes first")
        eq(#P.Match(prices, "nothing", nameOf), 0)
        eq(#P.Match(prices, "", nameOf), 0)
    end)

    test("format: ago text", function()
        eq(F.Ago(5), "just now")
        eq(F.Ago(90), "1 min ago")
        eq(F.Ago(3 * 3600 + 120), "3 h ago")
        eq(F.Ago(2 * 86400 + 100), "2 d ago")
        eq(F.Ago(-5), "just now")
    end)

    test("format: a price line names the item, price, quantity and age", function()
        local line = F.PriceLine("Peacebloom", { minPrice = 120, qty = 340, median = 150, t = 1000 }, 3, 1000 + 600)
        eq(line, "Peacebloom: 1s 20c lowest, 340 listed, median 1s 50c, 10 min ago (3 seen)")
        eq(F.PriceLine(nil, { minPrice = 5, qty = 1, t = 10 }, 1, 20), "item ?: 5c lowest, 1 listed, just now (1 seen)")
    end)
end
