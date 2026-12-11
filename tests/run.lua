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
assert(select(2, model.threshold(addon.config.formulas[1], db, {}, time()+91)) == "stale")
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
