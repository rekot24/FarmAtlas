-- features/PriceRecorder.lua
-- Saves auction house prices as price records (milestone 3). Passive only: it listens to what the
-- auction house shows while YOU browse and search; it never sends a query of its own (CLAUDE.md:
-- no unattended or automated AH scanning, ever). Core/PriceCapture.lua does the maths; this file
-- only reads the game's results and hands plain tables over.
--   browse list row  -> lowest price + quantity            (kind "b")
--   commodity search -> lowest, quantity, median, listings (kind "s")
--   item search      -> the same, from buyout prices       (kind "s")
-- features.recordPrices is checked on every event.
local _, NS = ...
local C, S, L, R, P = NS.C, NS.Settings, NS.Log, NS.Records, NS.PriceCapture

local Rec = {}
NS.PriceRecorder = Rec

local seen = {}   -- rate limit: item + kind of look -> when it was last saved

local function enabled() return S.Get("features.recordPrices") end

local function save(fields, kind)
    if not P.TakeSlot(seen, fields.item, kind, GetTime()) then return false end
    local ok, reason = R.AddPrice(fields)
    if not ok then L.warn("price", "price not saved for item %s: %s", tostring(fields.item), tostring(reason)) end
    return ok
end

local function saveBrowseRows(rows, label)
    if type(rows) ~= "table" then return end
    local saved = 0
    for _, row in ipairs(rows) do
        local fields = P.BrowseRow(row)
        if fields and save(fields, C.PRICE.KIND_BROWSE) then saved = saved + 1 end
    end
    if saved > 0 then L.info("price", "%s: saved %d price(s) from %d row(s)", label, saved, #rows) end
end

local function saveSummary(item, listings, label)
    local summary = P.Summarize(listings)
    if not summary then
        L.debug("price", "%s: no usable listings for item %s", label, tostring(item))
        return
    end
    if save({ item = item, minPrice = summary.minPrice, qty = summary.qty, median = summary.median,
              listings = summary.listings }, C.PRICE.KIND_SEARCH) then
        L.info("price", "%s: item %d lowest %d copper, %d listed", label, item, summary.minPrice, summary.qty)
    end
end

-- Event handlers -------------------------------------------------------------------------------

local function onBrowseUpdated()
    if not enabled() then return end
    if C_AuctionHouse and C_AuctionHouse.GetBrowseResults then
        saveBrowseRows(C_AuctionHouse.GetBrowseResults(), "browse")
    end
end

local function onBrowseAdded(added)
    if not enabled() then return end
    saveBrowseRows(added, "browse (more rows)")
end

local function onCommodityResults(itemID)
    if not enabled() or not (C_AuctionHouse and itemID) then return end
    local count = math.min(C_AuctionHouse.GetNumCommoditySearchResults(itemID) or 0, C.PRICE.MAX_LISTINGS_READ)
    local listings = {}
    for i = 1, count do
        local info = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        if info then listings[#listings + 1] = { price = info.unitPrice, qty = info.quantity } end
    end
    saveSummary(itemID, listings, "commodity search")
end

local function onItemResults(itemKey)
    if not enabled() or not (C_AuctionHouse and type(itemKey) == "table" and itemKey.itemID) then return end
    local count = math.min(C_AuctionHouse.GetNumItemSearchResults(itemKey) or 0, C.PRICE.MAX_LISTINGS_READ)
    local listings = {}
    for i = 1, count do
        local info = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        local quantity = info and info.quantity or 1
        if info and info.buyoutAmount and quantity and quantity > 0 then
            listings[#listings + 1] = { price = math.floor(info.buyoutAmount / quantity), qty = quantity }
        end
    end
    saveSummary(itemKey.itemID, listings, "item search")
end

--- Event name -> handler. Main.lua registers each name and calls the handler through its guard.
Rec.Handlers = {
    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = onBrowseUpdated,
    AUCTION_HOUSE_BROWSE_RESULTS_ADDED = onBrowseAdded,
    COMMODITY_SEARCH_RESULTS_UPDATED = onCommodityResults,
    ITEM_SEARCH_RESULTS_UPDATED = onItemResults,
}
