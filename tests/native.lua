local addon = {}
local root = "ForeverDE/"
for _, file in ipairs({"Config", "Model", "Auction", "Scanner", "Session", "Sniper"}) do assert(loadfile(root .. file .. ".lua"))("ForeverDE", addon) end
local clock = 100
GetTime = function() return clock end
time = function() return 1000 end
GetMoney = function() return 1000000 end
local db = addon.model.initialize({})
for _, r in ipairs(addon.config.reagents) do db.prices[r.id] = {price = 10000, at = time()} end
local scanner = addon.Scanner.new(db)
scanner:setAuctionOpen(true)
ForeverForgeAuction = nil
assert(loadfile(root .. "ForeverForge.lua"))("ForeverDE", addon)
assert(not addon.foreverForge.detect() and not addon.foreverForge.busy())
local session = addon.Session.new(db)
local sniper = addon.Sniper.new(scanner, session)
local key = {itemID = 123}
local row = {auctionID = 1, quantity = 1, containsOwnerItem = false, buyoutAmount = 10000, itemLink = "item:123"}
GetItemInfo = function() return "Test Sword", "item:123", 2, 55, 53, "Weapon", "Sword", 1, "INVTYPE_WEAPON", 1, 0, 2 end
Enum = {AuctionHouseSortOrder = {Price = 0, Name = 1}, AuctionHouseFilter = {UncommonQuality = 8}}
local bids, browse, searches = 0, 0, 0
C_AuctionHouse = {
    IsThrottledMessageSystemReady = function() return true end,
    SendBrowseQuery = function() browse = browse + 1 end,
    GetBrowseResults = function() return {{itemKey = key, minPrice = 10000}} end,
    GetItemKeySampleLink = function() return "item:123" end,
    SendSearchQuery = function() searches = searches + 1 end,
    GetNumItemSearchResults = function() return 1 end,
    GetItemSearchResultInfo = function() return row end,
    PlaceBid = function(id, cost) assert(id == 1 and cost == 10000); bids = bids + 1 end,
}
sniper:start(); sniper:tick(); assert(browse == 1 and bids == 0)
sniper:receive("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED"); clock = clock + 4; sniper:tick(); assert(searches == 1)
sniper:receive("ITEM_SEARCH_RESULTS_UPDATED", key); assert(sniper.candidate and bids == 0)
sniper:tick(); assert(bids == 0)
row.buyoutAmount = 11000; sniper:buy(); assert(bids == 0 and not sniper.candidate)
row.buyoutAmount = 10000; sniper.candidate = sniper:entry(key, row); sniper:buy(); sniper:buy(); assert(bids == 1 and session:current().spent == 0)
assert(not session:confirm(2)); sniper:confirm(1); sniper:confirm(1); assert(session:current().spent == 10000 and #session:current().purchases == 1)
assert(session:remaining() == 490000)
row.containsOwnerItem = true; assert(not sniper:entry(key, row)); row.containsOwnerItem = false
for _, r in ipairs(addon.config.reagents) do db.prices[r.id].at = 0 end
assert(not sniper:entry(key, row))
print("Mock native browse, detail search, changed price, manual purchase, duplicate prevention, confirmation, budget, ownership and staleness: PASS")

local function testBrowseFallbackAndRefresh()
    for _, reagent in ipairs(addon.config.reagents) do db.prices[reagent.id].at = time() end
    local originalGet = GetItemInfo
    GetItemInfo = function(item)
        if item == 123 then return nil end
        return originalGet(item)
    end
    C_AuctionHouse.GetItemKeySampleLink = nil
    local loadRequests = 0
    C_Item = {RequestLoadItemDataByID = function(id) assert(id == 123); loadRequests = loadRequests + 1 end}
    sniper:stop()
    sniper:start()
    clock = clock + 4
    sniper:tick()
    sniper:receive("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    assert(#sniper.keys == 1 and loadRequests == 1)
    local refreshed = 0
    C_AuctionHouse.HasSearchResults = function() return true end
    C_AuctionHouse.RefreshItemSearchResults = function(k) assert(k == key); refreshed = refreshed + 1 end
    clock = clock + 4
    sniper:tick()
    assert(refreshed == 1)
    sniper:receive("ITEM_SEARCH_RESULTS_UPDATED", key)
    assert(sniper.candidate and bids == 1)
    sniper:stop()
    GetItemInfo = originalGet
    C_Item = nil
end

testBrowseFallbackAndRefresh()

local function testBrowsePagination()
    local page = 1
    C_AuctionHouse.GetBrowseResults = function()
        return page == 1 and {} or {{itemKey = key, minPrice = 10000}}
    end
    C_AuctionHouse.HasFullBrowseResults = function() return page == 2 end
    C_AuctionHouse.RequestMoreBrowseResults = function() page = 2 end
    sniper:start()
    clock = clock + 4
    sniper:tick()
    sniper:receive("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    assert(sniper.moreBrowse)
    clock = clock + 4
    sniper:tick()
    assert(page == 2)
    sniper:receive("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
    assert(#sniper.keys == 1 and not sniper.moreBrowse)
    sniper:stop()
end

testBrowsePagination()
print("PASS: uncached item metadata, cached search refresh and browse pagination")

local function testAutomaticSessionAndRefresh()
    local startClock = clock
    time = function() return 1000 + clock - startClock end
    local fresh = addon.model.initialize({sessionBudget = 25})
    assert(fresh.refreshMinutes == 2)
    local market = addon.Scanner.new(fresh)
    market:setAuctionOpen(true)
    local history = addon.Session.new(fresh)
    local native = addon.Sniper.new(market, history)
    local queries = 0
    addon.auction.query = function() queries = queries + 1 end
    addon.auction.results = function() return 10000, 1, true end
    C_AuctionHouse.GetBrowseResults = function() return {} end
    native:start()
    local active = history:current()
    assert(active and active.budget == 250000 and not active.ended)
    native:tick()
    assert(native.refreshing and market.mode == "once")
    for _, reagent in ipairs(addon.config.reagents) do
        clock = clock + 4
        native:tick()
        assert(market.pending.id == reagent.id)
        market:receive("commodity", reagent.id)
    end
    assert(queries == 6 and market.mode == "idle")
    native:tick()
    assert(not native.refreshing and native.running and history:current() == active)
    local due = native.refreshAt
    assert(due == clock + 120)
    clock = due
    native:tick()
    assert(native.refreshing and not native.candidate and history:current() == active)
    native:stop()
    assert(active.ended and market.mode == "idle" and not native.running)
    native:start()
    assert(history:current() ~= active and #fresh.nativeSessions == 2)
    native:stop()
    assert(history:merge(2) and #fresh.nativeSessions == 1 and history:current().budget == 500000)
    native:start()
    local pendingSession = history:current()
    assert(history:reserve({id = 777, name = "Test", cost = 10000, revenue = 20000}))
    native:stop()
    assert(pendingSession.ended and not history:merge(2))
    native:start()
    assert(not native.running)
    native:confirm(777)
    assert(pendingSession.spent == 10000 and pendingSession.revenue == 20000)
    assert(history:merge(2) and history:current().spent == 10000 and #history:current().purchases == 1)
end

testAutomaticSessionAndRefresh()
print("PASS: automatic sessions, scheduled single-cycle refresh, stop during refresh, pending confirmation and session merging")

local function testFastGroupedEquipment()
    local db = addon.model.initialize({})
    for _, reagent in ipairs(addon.config.reagents) do db.prices[reagent.id] = {price = 10000, at = time()} end
    local market = addon.Scanner.new(db)
    market:setAuctionOpen(true)
    local history = addon.Session.new(db)
    local native = addon.Sniper.new(market, history)
    local ready, queries = true, 0
    C_AuctionHouse.IsThrottledMessageSystemReady = function() return ready end
    C_AuctionHouse.SendBrowseQuery = function() queries = queries + 1 end
    C_AuctionHouse.GetBrowseResults = function() return {{itemKey = key, minPrice = 10000}} end
    C_AuctionHouse.HasFullBrowseResults = function() return true end
    C_AuctionHouse.HasSearchResults = function() return false end
    C_AuctionHouse.SendSearchQuery = function() queries = queries + 1 end
    C_AuctionHouse.GetItemKeySampleLink = function() return "item:123" end
    C_AuctionHouse.GetNumItemSearchResults = function() return 1 end
    C_AuctionHouse.GetItemSearchResultInfo = function() return row end
    row.quantity = 7
    row.itemLink = nil
    native:start()
    native:refresh()
    assert(queries == 1)
    native:refresh()
    assert(queries == 1)
    native:receive("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    native:refresh()
    assert(queries == 1)
    clock = clock + 1
    ready = false
    native:refresh()
    assert(queries == 1)
    ready = true
    native:refresh()
    assert(queries == 2)
    native:receive("ITEM_SEARCH_RESULTS_UPDATED", key)
    assert(native.candidate and native.candidate.cost == 10000 and native.candidate.link == "item:123")
    assert(native.diagnostics:find("1 eligible", 1, true))
    native:refresh()
    assert(queries == 2)
    native:buy()
    assert(bids == 2 and history:current().spent == 0)
    native:confirm(1)
    assert(history:current().spent == 10000)
    GetItemInfo = function() return "Test Armor", "item:124", 2, 60, 58, "Armor", "Cloth", 1, "INVTYPE_CHEST", 1, 0, 4 end
    local armor = {auctionID = 2, buyoutAmount = 10000, itemLink = "item:124", quantity = 4}
    assert(native:entry({itemID = 124}, armor))
    GetItemInfo = function() return "Stackable", "item:125", 2, 60, 58, "Armor", "Cloth", 20, "INVTYPE_CHEST", 1, 0, 4 end
    local entry, reason = native:entry({itemID = 125}, {auctionID = 3, buyoutAmount = 10000, itemLink = "item:125", quantity = 4})
    assert(not entry and reason == "type")
    native:stop()
end

testFastGroupedEquipment()
print("PASS: grouped equipment, missing link fallback, refresh throttle, manual purchase, experimental armor and stackable rejection")

local function testReviewResumesSession()
    local db = addon.model.initialize({sessionBudget = 25, refreshMinutes = 3, buffer = 12})
    for _, reagent in ipairs(addon.config.reagents) do db.prices[reagent.id] = {price = 10000, at = time()} end
    local market = addon.Scanner.new(db)
    market:setAuctionOpen(true)
    local history = addon.Session.new(db)
    local native = addon.Sniper.new(market, history)
    native:start()
    local active = history:current()
    local refreshAt = native.refreshAt
    local queries = 0
    C_AuctionHouse.SendBrowseQuery = function() queries = queries + 1 end
    local pending = {id = 810, name = "Test", cost = 10000, revenue = 20000, requestedAt = time()}
    assert(history:reserve(pending))
    assert(history:remaining() == 0 and history:available() == 240000)
    assert(not native:review(pending, true))
    local busy = addon.foreverForge.busy
    addon.foreverForge.busy = function() return true end
    native:tick()
    assert(native.running and not active.ended and queries == 0)
    addon.foreverForge.busy = busy
    clock = clock + 31
    native:tick()
    assert(queries == 0 and native.running and history:current() == active)
    assert(native:review(pending, true) and not native:review(pending, true))
    assert(active.spent == 10000 and history:available() == 240000)
    assert(native.running and not active.ended and native.refreshAt == refreshAt)
    assert(db.sessionBudget == 25 and db.refreshMinutes == 3 and db.buffer == 12)
    local second = {id = 811, cost = 20000, revenue = 30000, requestedAt = time() - 31}
    assert(history:reserve(second) and history:available() == 220000)
    assert(native:review(second, false))
    assert(active.spent == 10000 and history:available() == 240000)
    clock = clock + 1
    native:tick()
    assert(queries == 1 and native.running and history:current() == active)
    local third = {id = 812, cost = 10000, revenue = 20000, requestedAt = time() - 31}
    assert(history:reserve(third))
    native:stop()
    assert(native:review(third, false) and not native.running and active.ended)
end

testReviewResumesSession()
print("PASS: review preserves session, settings and budget; automatic resume and explicit stop")
