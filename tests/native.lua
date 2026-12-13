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
    assert(not sniper.candidate and bids == 1)
    row.auctionID = 99
    assert(sniper:entry(key, row))
    row.auctionID = 1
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
    assert(native.running)
    native:stop()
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

local function testDeferredReview()
    local db = addon.model.initialize({sessionBudget = 25})
    for _, reagent in ipairs(addon.config.reagents) do db.prices[reagent.id] = {price = 10000, at = time()} end
    local market = addon.Scanner.new(db)
    market:setAuctionOpen(true)
    local history = addon.Session.new(db)
    local native = addon.Sniper.new(market, history)
    native:start()
    local active = history:current()
    local first = {id = 810, cost = 10000, revenue = 20000, requestedAt = time()}
    local second = {id = 811, cost = 20000, revenue = 30000, requestedAt = time()}
    assert(history:reserve(first) and history:reserve(second))
    assert(not history:reserve(first) and history:remaining() == 220000)
    assert(not history:review(active, first, true))
    local queries = 0
    C_AuctionHouse.SendBrowseQuery = function() queries = queries + 1 end
    clock = clock + 1
    native:tick()
    assert(queries == 1 and native.running and history:current() == active)
    native:stop()
    assert(active.ended and #active.pending == 2)
    native:start()
    assert(native.running and history:current() ~= active)
    native:confirm(811)
    native:confirm(811)
    assert(active.spent == 20000 and #active.pending == 1 and history:current().spent == 0)
    assert(history:review(active, first, false) and not history:review(active, first, true))
    assert(#active.pending == 0 and active.spent == 20000)
    local migrated = addon.Session.new({nativeSessions = {active}, nativePending = first})
    assert(#migrated:current().pending == 1 and not migrated.db.nativePending)
    assert(migrated:review(active, first, true) and active.spent == 30000)
end

testDeferredReview()
print("PASS: deferred review, reserved budget, continued scanning, cross-session confirmations and migration")

local function testTierFiltersAndLowGold()
    local db = addon.model.initialize({sessionBudget = 50})
    for _, reagent in ipairs(addon.config.reagents) do db.prices[reagent.id] = {price = 10000, at = time()} end
    local market = addon.Scanner.new(db)
    market:setAuctionOpen(true)
    local history = addon.Session.new(db)
    local native = addon.Sniper.new(market, history)
    local gold = 12000
    GetMoney = function() return gold end
    GetItemInfo = function(link)
        if link == "item:unknown" or link == 999 then error("Unknown item status") end
        if link == "item:bad" then return "Bad", nil, 2, 55, "unknown" end
        return "Test Sword", "item:123", 2, 55, 53, "Weapon", "Sword", 1, "INVTYPE_WEAPON", 1, 0, 2
    end
    local unknownKey = {itemID = 999}
    C_AuctionHouse.GetItemKeySampleLink = function(k)
        if k.itemID == 999 then error("Unknown item status") end
        return "item:123"
    end
    C_AuctionHouse.GetBrowseResults = function()
        return {
            false,
            {itemKey = {itemID = "invalid"}, minPrice = 1},
            {itemKey = unknownKey, minPrice = 10000},
            {itemKey = key, minPrice = 13000},
        }
    end
    C_AuctionHouse.HasFullBrowseResults = function() return true end
    C_AuctionHouse.SendBrowseQuery = function() end
    C_AuctionHouse.HasSearchResults = function() return false end
    C_AuctionHouse.SendSearchQuery = function() end
    C_AuctionHouse.GetNumItemSearchResults = function() return 5 end
    C_AuctionHouse.GetItemSearchResultInfo = function(k, i)
        if k.itemID == 999 or i == 1 then error("Unknown item status") end
        if i == 2 then return {auctionID = 401, buyoutAmount = 10000, itemLink = "item:unknown"} end
        if i == 3 then return {auctionID = 402, buyoutAmount = 10000, itemLink = "item:bad"} end
        if i == 4 then return {auctionID = 403, buyoutAmount = 13000, itemLink = "item:123"} end
        return {auctionID = 404, buyoutAmount = 10000, itemLink = "item:123"}
    end
    for _, formula in ipairs(addon.config.formulas) do
        assert(native:tierEnabled(formula.group, formula.level))
    end
    native:start()
    local active = history:current()
    local limits = native:limits()
    assert(limits["Weapons51–55"].cap > gold)
    native:tick()
    native:receive("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    assert(#native.keys == 2 and native.keys[1] == unknownKey and native.keys[2] == key)
    clock = clock + 1
    native:tick()
    native:receive("ITEM_SEARCH_RESULTS_UPDATED", unknownKey)
    assert(not native.candidate and native.running)
    clock = clock + 1
    native:tick()
    native:receive("ITEM_SEARCH_RESULTS_UPDATED", key)
    assert(native.running and not active.ended and history:current() == active)
    assert(native.candidate and native.candidate.id == 404 and native.candidate.cost < gold)
    assert(native.diagnostics:find("1 bag gold", 1, true) and native.diagnostics:find("3 metadata", 1, true))
    gold = 9000
    native:buy()
    assert(not native.candidate and #active.pending == 0)
    gold = 12000
    local entry = native:entry(key, {auctionID = 405, buyoutAmount = 10000, itemLink = "item:123"})
    assert(entry)
    native.candidate = entry
    assert(native:setTier("Weapons", "51–55", false))
    assert(not native.candidate and native.running and history:current() == active)
    local disabled, reason = native:entry(key, {auctionID = 405, buyoutAmount = 10000, itemLink = "item:123"})
    assert(not disabled and reason == "tier")
    assert(not addon.model.initialize(db).sniperTiers["Weapons51–55"])
    for _, formula in ipairs(addon.config.formulas) do native:setTier(formula.group, formula.level, false) end
    clock = clock + 1
    native:tick()
    assert(native.running and history:current() == active and not native.request)
    native:setTier("Weapons", "51–55", true)
    assert(native:entry(key, {auctionID = 405, buyoutAmount = 10000, itemLink = "item:123"}))
    local enabledLimits = native:limits()
    for _, formula in ipairs(addon.config.formulas) do
        local id = formula.group .. formula.level
        assert((enabledLimits[id] ~= nil) == (id == "Weapons51–55"))
    end
    native.keys, native.index = {key}, 1
    C_AuctionHouse.HasSearchResults = function() error("Unknown item status") end
    clock = clock + 1
    local ok, err = pcall(native.tick, native)
    assert(not ok)
    native:recover(err)
    assert(native.running and not active.ended and native.nextAt == clock + addon.config.timeoutBackoff)
    assert(native.diagnostics:find("Unknown item status", 1, true) and not native.request)
    C_AuctionHouse.HasSearchResults = function() return false end
    clock = native.nextAt
    native:tick()
    assert(native.running and native.request and native.request.kind == "browse")
    native:stop()
    for _, formula in ipairs(addon.config.formulas) do native:setTier(formula.group, formula.level, false) end
    native:start()
    assert(not native.running and #db.nativeSessions == 1)
    GetMoney = function() return 1000000 end
end

testTierFiltersAndLowGold()
print("PASS: unknown item status, malformed metadata, low bag gold with higher threshold, six persistent tier filters and session recovery")

local function testTierCheckboxes()
    assert(loadfile(root .. "SniperView.lua"))("ForeverDE", addon)
    local previousCreateFrame = CreateFrame
    local checks = {}
    local function noop() end
    local function control()
        return setmetatable({
            children = {},
            GetChildren = function(self) return (table.unpack or unpack)(self.children) end,
            IsVisible = function(self) return self.visible ~= false end,
            SetScript = function(self, event, callback) self[event] = callback end,
            CreateFontString = function() return control() end,
            GetHighlightTexture = function() return control() end,
            SetCheckedTexture = function(self, texture) self.checkedTexture = texture end,
            SetSize = function(self, width, height) self.width, self.height = width, height end,
            SetShown = function(self, shown) self.shown = shown end,
            SetFDECaption = function(self, caption) self.caption = caption end,
            SetChecked = function(self, checked) self.checked = checked end,
            GetChecked = function(self) return self.checked end,
            SetText = function(self, text) self.text = text end,
            GetText = function(self) return self.text end,
            SetEnabled = function(self, enabled) self.enabled = enabled end,
            IsEnabled = function(self) return self.enabled end,
        }, {__index = function() return noop end})
    end
    CreateFrame = function(kind, _, parent)
        local frame = control()
        if parent then parent.children[#parent.children + 1] = frame end
        if kind == "CheckButton" then checks[#checks + 1] = frame end
        return frame
    end
    local widgets = {
        text = control,
        button = function(parent, _, _, _, width, callback, _, _, height)
            local frame = CreateFrame("Button", nil, parent)
            frame:SetScript("OnClick", callback)
            frame:SetSize(width, height or 22)
            return frame
        end,
        panel = noop,
        statusPanel = function() return control(), control() end,
    }
    local db = addon.model.initialize({})
    local market = addon.Scanner.new(db)
    local session = addon.Session.new(db)
    local native = addon.Sniper.new(market, session)
    local view = addon.SniperView.new(control(), native, session, widgets, {green = {1, 1, 1}, muted = {1, 1, 1}})
    local expandedHeight = view.height
    view.filters.header.OnClick()
    assert(not view.filters.body.shown and view.height == expandedHeight - 78)
    view.limits.header.OnClick()
    assert(not view.limits.body.shown and view.height == expandedHeight - 149)
    view.filters.header.OnClick()
    view.limits.header.OnClick()
    assert(view.height == expandedHeight)
    assert(#checks == 6)
    for _, check in ipairs(checks) do
        assert(check.checked and check.checkedTexture and check.width == 22 and check.height == 22)
    end
    assert(view.start.width == view.stop.width and view.start.height > view.refresh.height)
    assert(view.buy.height > view.skip.height)
    for index, check in ipairs(checks) do
        check.checked = false
        check.OnClick(check)
        local formula = addon.config.formulas[index]
        assert(not native:tierEnabled(formula.group, formula.level))
    end
    assert(view.status.text == "Select at least one equipment tier")
    checks[5].checked = true
    checks[5].OnClick(checks[5])
    assert(native:tierEnabled("Weapons", "51–55"))
    assert(not native:tierEnabled("Armor", "51–55"))
    assert(addon.model.initialize(db).sniperTiers["Weapons51–55"])
    assert(not view.filters.header.caption:find("Changes applied", 1, true))
    native.running = true
    checks[1].checked = true
    checks[1].OnClick(checks[1])
    assert(view.filters.header.caption:find("Changes applied", 1, true))
    clock = clock + 4
    view:render()
    assert(view.filters.header.caption:find("Changes applied", 1, true))
    checks[1].checked = false
    checks[1].OnClick(checks[1])
    clock = clock + 4
    view:render()
    assert(view.filters.header.caption:find("Changes applied", 1, true))
    clock = clock + 1
    view:render()
    assert(not view.filters.header.caption:find("Changes applied", 1, true))
    native.running = false
    view:render()
    local purchases = 0
    native.buy = function(self)
        purchases = purchases + 1
        self.candidate = nil
    end
    view.buy:SetEnabled(true)
    native.candidate = {}
    view.buy.OnMouseWheel(view.buy, 1)
    assert(purchases == 1)
    view.buy.OnMouseWheel(view.buy, -1)
    assert(purchases == 1)
    native.candidate = {}
    view.buy.OnMouseWheel(view.buy, -1)
    assert(purchases == 2)
    native.candidate = {}
    view.buy.OnClick(view.buy)
    assert(purchases == 3)
    native.candidate = {}
    view.buy:SetEnabled(false)
    view.buy.OnMouseWheel(view.buy, 1)
    assert(purchases == 3)
    view.buy:SetEnabled(true)
    view.buy.OnMouseWheel(view.buy, 0)
    assert(purchases == 3)
    native.candidate = {}
    view.frame.OnMouseWheel(view.frame, 1)
    assert(purchases == 4)
    native.candidate = {}
    view.refresh.OnMouseWheel(view.refresh, -1)
    assert(purchases == 5)
    native.candidate = {}
    checks[1].OnMouseWheel(checks[1], 1)
    assert(purchases == 6)
    native.candidate = {}
    view.frame.visible = false
    view.frame.OnMouseWheel(view.frame, 1)
    assert(purchases == 6)
    CreateFrame = previousCreateFrame
end

testTierCheckboxes()
print("PASS: six Sniper checkbox controls, correct tier mapping and saved selection")
