local addon = {}
for _, name in ipairs({"Config", "Model", "Auction", "Scanner"}) do
    assert(loadfile("ForeverDE/" .. name .. ".lua"))("ForeverDE", addon)
end
local clock = 0
function GetTime() return clock end
function time() return 1000 + clock end
local model = addon.model
local db = model.initialize({buffer = 0, scale = 1})
local prices = {2900, 1800, 14000, 41400, 14400, 27100}
for index, reagent in ipairs(addon.config.reagents) do
    db.prices[reagent.id] = {price = prices[index], at = time()}
end
local expected = {
    (3*2900 + .23*2*.33*41400 + .02*14400)*.95,
    (1.5*1800 + .4*41400 + .05*27100)*.95,
    (3*1800 + .5*41400 + .05*27100)*.95,
    (1.5*14000 + .8*2900 + .05*14400)*.95,
    (1.5*41400 + .4*1800 + .05*27100)*.95,
    (1.875*41400 + .8*1800 + .05*27100)*.95,
}
for index, formula in ipairs(addon.config.formulas) do
    local value = model.threshold(formula, db, {}, time())
    assert(math.abs(value - expected[index]) < 0.00001)
    db.buffer = 20
    assert(math.abs(model.threshold(formula, db, {}, time()) - expected[index]*.8) < 0.00001)
    db.buffer = 0
end
assert(model.money(12345) == "1g 23s 45c")
assert(model.initialize({buffer = 100, scale = 0}).buffer == 50)
assert(model.initialize({scale = 0}).scale == .65)
assert(select(2, model.threshold(addon.config.formulas[1], db, {[11176] = "failed"}, time())) == "failed")
assert(select(2, model.threshold(addon.config.formulas[1], db, {}, time()+model.maxAge(db)+1)) == "stale")
assert(select(2, model.threshold(addon.config.formulas[1], model.initialize(), {}, time())) == "missing")
print("PASS: six formulas, margin, formatting, settings, failed/stale/missing prices")
local requests = {}
local ready = true
Enum = {AuctionHouseSortOrder = {Price = 0}}
C_AuctionHouse = {
    IsThrottledMessageSystemReady = function() return ready end,
    MakeItemKey = function(id) return {itemID = id} end,
    SendSearchQuery = function(key) table.insert(requests, key.itemID) end,
    GetNumCommoditySearchResults = function() return 2 end,
    GetCommoditySearchResultInfo = function(_, index) return {unitPrice = index == 1 and 200 or 100} end,
    HasFullCommoditySearchResults = function() return true end,
    GetNumItemSearchResults = function() return 2 end,
    GetItemSearchResultInfo = function(_, index) return {buyoutAmount = index == 1 and 500 or 300, quantity = index == 1 and 5 or 1} end,
    HasFullItemSearchResults = function() return true end,
}
assert(addon.auction.results("item", {itemID = 11176}) == 100)
local scanner = addon.Scanner.new(db)
scanner:start(); scanner:tick(); assert(#requests == 0)
scanner:setAuctionOpen(true); scanner:start(); ready = false; scanner:tick(); assert(#requests == 0)
ready = true; scanner:tick(); assert(requests[1] == 11176)
scanner:receive("commodity", 16204); assert(scanner.pending.id == 11176)
scanner:receive("commodity", 11176); assert(db.prices[11176].price == 100)
scanner:tick(); assert(#requests == 1)
clock = 3; scanner:tick(); assert(requests[2] == 16204)
clock = 19; scanner:tick(); assert(scanner.phase[16204] == "failed")
assert(db.prices[16204].price == 1800)
scanner:stop(); scanner:retry(16204); scanner:tick(); assert(#requests == 2)
clock = 24; scanner:tick(); assert(requests[3] == 16204)
scanner:receive("commodity", 16204); assert(scanner.mode == "idle" and scanner.phase[16204] == "ready")
scanner:start(); clock = 27; scanner:tick(); assert(scanner.pending)
scanner:stop(); assert(not scanner.pending and scanner.mode == "idle")
C_AuctionHouse.SendSearchQuery = function() error("mock failure") end
scanner:start(); clock = 30; scanner:tick(); assert(scanner.mode == "continuous" and scanner.phase[11176] == "failed")
print("PASS: mocked AH API, throttle, minimum unit price, unmatched events, timeout, retry, stop, recovery")

local function testPartialResults()
    C_AuctionHouse.SendSearchQuery = function() end
    C_AuctionHouse.HasFullCommoditySearchResults = function() return false end
    local price, _, full = addon.auction.results("commodity", 11176)
    assert(price == 100 and not full)
    local partialScanner = addon.Scanner.new(db)
    partialScanner:setAuctionOpen(true)
    partialScanner:retry(11176)
    partialScanner:tick()
    partialScanner:receive("commodity", 11176)
    assert(partialScanner:getReagentState(11176, time(), GetTime()).partial)
    assert(select(2, partialScanner:getThreshold(addon.config.formulas[1], time())) == "partial")
    assert(not select(2, partialScanner:getStatus()))
end

testPartialResults()
print("PASS: incomplete auction data remains explicitly provisional")

local function testForeverForgeIntegration()
    assert(loadfile("ForeverDE/ForeverForge.lua"))("ForeverDE", addon)
    local integration = addon.foreverForge
    local version = "2.16.2"
    C_AddOns = {GetAddOnMetadata = function() return version end}
    AuctionCategories = {{filters = {{classID = 4}}}, {filters = {{classID = 2}}}}
    local manual = {search = "Manual", on = true, maxPrice = 42}
    local targets = {manual}
    local notified = 0
    local forgotten = 0
    ForeverForgeAuction = {
        Sniper = {
            State = function() return {targets = targets} end,
            ForgetDef = function() forgotten = forgotten + 1 end,
            ActiveTile = function() return nil end,
        },
        SniperUI = {MAX_TARGETS = 20},
        PurchaseChain = function() return false end,
        Fire = function(_, event)
            assert(event == "SNIPER_CHANGED")
            notified = notified + 1
        end,
    }
    local fresh = model.initialize({buffer = 10})
    for index, reagent in ipairs(addon.config.reagents) do
        fresh.prices[reagent.id] = {price = prices[index], at = time()}
    end
    local scanner = addon.Scanner.new(fresh)
    assert(integration.detect())
    local managed, total, limit = integration.targetCounts()
    assert(managed == 0 and total == 1 and limit == 20)
    assert(integration.sync(scanner, 50, false) == 5)
    assert(#targets == 6 and targets[1] == manual and manual.maxPrice == 42)
    managed, total, limit = integration.targetCounts()
    assert(managed == 5 and total == 6 and limit == 20)
    assert(targets[2].catPath == "1" and targets[4].catPath == "2")
    assert(targets[2].qualities[8] and targets[2].minLevel == 46 and targets[2].maxLevel == 50)
    assert(targets[2].maxPrice == math.floor(expected[1] * .9))
    for i = 2, #targets do
        assert(targets[i].on == false and targets[i].spendCap == 500000 and targets[i].maxAvg == targets[i].maxPrice)
    end
    assert(integration.sync(scanner, 20, true) == 6 and #targets == 7 and forgotten == 5)
    assert(integration.sync(scanner, 20, false) == 5 and #targets == 6 and forgotten == 11)
    assert(not integration.sync(scanner, 0, false))
    ForeverForgeAuction.Sniper.running = true
    assert(not integration.sync(scanner, 50, false))
    ForeverForgeAuction.Sniper.running = false
    scanner:setAuctionOpen(true)
    scanner:start()
    assert(not integration.sync(scanner, 50, false))
    scanner:stop()
    fresh.prices[11176].partial = true
    assert(not integration.sync(scanner, 50, false))
    fresh.prices[11176].partial = false
    fresh.prices[11176].at = time() - model.maxAge(fresh) - 1
    assert(not integration.sync(scanner, 50, false))
    fresh.prices[11176].at = time()
    ForeverForgeAuction.SniperUI.MAX_TARGETS = 5
    assert(not integration.sync(scanner, 50, false) and #targets == 6)
    ForeverForgeAuction.SniperUI.MAX_TARGETS = 20
    targets[7] = targets[2]
    assert(not integration.sync(scanner, 50, false))
    targets[7] = nil
    version = "2.16.3"
    assert(not integration.detect() and not integration.sync(scanner, 50, false))
    ForeverForgeAuction = nil
    assert(not integration.detect() and not integration.busy())
    assert(notified == 3 and targets[1] == manual)
end

testForeverForgeIntegration()
print("PASS: optional integration, target mapping, disabled targets, resync, experimental opt-in, freshness, capacity, busy guards, version gating")

assert(loadfile("tests/native.lua"))()

for _, value in ipairs({0, 1, 23, 50, "17"}) do
    assert(model.parseBuffer(value) == tonumber(value))
end
for _, value in ipairs({-1, 51, 2.5, "", "abc", "1e309", 0/0}) do
    assert(model.parseBuffer(value) == nil)
end
print("PASS: buffer input validation")

local function testPurchaseReview()
    local addon = {}
    for _, name in ipairs({"Config", "Model", "Session", "Sniper", "SessionView"}) do
        assert(loadfile("ForeverDE/" .. name .. ".lua"))("ForeverDE", addon)
    end
    local now = 1000
    time = function() return now end
    date = os.date
    unpack = unpack or table.unpack
    local function control()
        return {
            SetHeight = function() end,
            SetWordWrap = function() end,
            SetTextColor = function() end,
            SetAlpha = function() end,
            SetText = function(self, value) self.value = value end,
            SetEnabled = function(self, enabled) self.enabled = enabled end,
            IsEnabled = function(self) return self.enabled end,
            SetShown = function(self, shown) self.shown = shown end,
        }
    end
    local widgets = {
        text = control,
        button = function(_, _, _, _, _, click)
            local result = control()
            result.click = click
            return result
        end,
    }
    local opened
    StaticPopupDialogs = {}
    StaticPopup_Show = function(_, name, cost, data)
        opened = {name = name, cost = cost, data = data}
    end
    local session = addon.Session.new({})
    assert(session:start(50))
    local sniper = addon.Sniper.new({}, session)
    sniper.running = true
    local active = session:current()
    local view = addon.SessionView.new({}, session, sniper, widgets, {orange = {1, 0.5, 0}, muted = {0.5, 0.5, 0.5}})
    local popup = StaticPopupDialogs.FOREVERDE_RESOLVE_PENDING
    view:render()
    assert(not view.resolve.shown and session:pendingReviewWait() == nil)
    local pending = {id = 10, name = "Test Sword", cost = 10000, revenue = 15000, requestedAt = now}
    assert(session:reserve(pending))
    view:render()
    assert(view.resolve.shown and not view.resolve.enabled and session:pendingReviewWait() == 30)
    assert(view.status.value:find("Test Sword", 1, true))
    view.resolve.click()
    assert(not opened)
    now = now + 30
    view:render()
    assert(view.resolve.enabled and session:pendingReviewWait() == 0)
    view.resolve.click()
    assert(opened.name == "Test Sword" and opened.data == pending)
    popup.OnAccept(nil, opened.data)
    popup.OnAccept(nil, opened.data)
    view:render()
    assert(session:current().spent == 10000 and #session:current().purchases == 1 and not view.resolve.shown)
    local second = {id = 11, name = "Test Armor", cost = 20000, revenue = 30000, requestedAt = now - 30}
    assert(session:reserve(second))
    popup.OnAlt(nil, pending)
    assert(session.db.nativePending == second)
    view:render()
    view.resolve.click()
    popup.OnAlt(nil, opened.data)
    view:render()
    assert(not session.db.nativePending and session:current().spent == 10000 and not view.resolve.shown)
    assert(view.status.value:find("Request cleared", 1, true))
    assert(sniper.running and session:current() == active and not active.ended and active.budget == 500000)
    local third = {id = 12, name = "Test Helm", cost = 10000, revenue = 15000, requestedAt = now - 30}
    assert(session:reserve(third))
    view:render()
    view.resolve.click()
    assert(session:confirm(12))
    popup.OnAccept(nil, opened.data)
    popup.OnAlt(nil, opened.data)
    view:render()
    assert(session:current().spent == 20000 and #session:current().purchases == 2 and not view.resolve.shown)
end

testPurchaseReview()
print("PASS: pending review countdown, popup details, manual record/clear, duplicate and late callback protection")
