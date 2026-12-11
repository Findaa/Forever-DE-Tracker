local _, addon = ...
local Sniper = {}
Sniper.__index = Sniper
addon.Sniper = Sniper
local model, config = addon.model, addon.config

local function keyIdentity(key)
    return table.concat({key.itemID or 0, key.itemLevel or 0, key.itemSuffix or 0, key.battlePetSpeciesID or 0}, ":")
end

local function sameKey(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for _, field in ipairs({"itemID", "itemLevel", "itemSuffix", "battlePetSpeciesID"}) do
        if (a[field] or 0) ~= (b[field] or 0) then return false end
    end
    return true
end

function Sniper.new(scanner, session)
    return setmetatable({scanner = scanner, session = session, status = "Press Start to begin a buying session", nextAt = 0, keys = {}, index = 1}, Sniper)
end

function Sniper:stop(message)
    if self.refreshing then self.scanner:stop() end
    self.refreshing = false
    if self.running then self.session:finish() end
    self.running, self.request, self.candidate = false, nil, nil
    self.keys, self.index, self.moreBrowse = {}, 1, false
    self.nextAt = math.max(self.nextAt, GetTime() + config.sniperQueryInterval)
    self.status = message or "Stopped"
end

function Sniper:start()
    if self.running then return end
    if not self.scanner.opened then self.status = "Open the Auction House"; return end
    if addon.foreverForge.busy() then self.status = "Stop ForeverForge first"; return end
    if select(2, self.scanner:getStatus()) then self.status = "Stop Market scanning first"; return end
    local ok, err = self.session:start(self.scanner.db.sessionBudget)
    if not ok then self.status = err; return end
    self.running, self.keys, self.index = true, {}, 1
    local oldest = 0
    for _, reagent in ipairs(config.reagents) do
        local price, age = model.price(self.scanner.db, reagent.id, time())
        if not price or self.scanner.db.prices[reagent.id].partial or self.scanner.phase[reagent.id] == "failed" or self.scanner.phase[reagent.id] == "empty" then
            oldest = math.huge
        else
            oldest = math.max(oldest, age)
        end
    end
    self.refreshAt = GetTime() + math.max(0, self.scanner.db.refreshMinutes * 60 - oldest)
    self.diagnostics = nil
    self.metadata = {}
    self.status = "Searching equipment"
end

function Sniper:limits()
    local limits, highest = {}, 0
    for _, formula in ipairs(config.formulas) do
        local cap, state = self.scanner:getThreshold(formula, time())
        if cap and state == "ready" then
            limits[formula.group .. formula.level] = {
                cap = math.floor(cap),
                revenue = math.floor(cap / (1 - self.scanner.db.buffer / 100)),
            }
            highest = math.max(highest, cap)
        end
    end
    return limits, highest
end

function Sniper:valuation(link, limits)
    if type(link) ~= "string" and type(link) ~= "number" then return nil, "metadata" end
    self.metadata = self.metadata or {}
    local item = self.metadata[link]
    if not item then
        local get = C_Item and C_Item.GetItemInfo or GetItemInfo
        local name, _, quality, _, level, _, _, stack, equip, _, _, class = get(link)
        if not name or not quality or not level or not class or not stack then
            if type(link) == "number" and C_Item and C_Item.RequestLoadItemDataByID then
                pcall(C_Item.RequestLoadItemDataByID, link)
            end
            return nil, "metadata"
        end
        if quality ~= 2 then return nil, "rarity" end
        if level < 46 or level > 60 then return nil, "level" end
        local group = class == 2 and "Weapons" or class == 4 and "Armor"
        if not group or stack ~= 1 or not equip or equip == "" or equip == "INVTYPE_NON_EQUIP" or equip == "INVTYPE_BAG" or equip == "INVTYPE_TABARD" or equip == "INVTYPE_BODY" or equip == "INVTYPE_RELIC" then
            return nil, "type"
        end
        local band = level <= 50 and "46–50" or level <= 55 and "51–55" or "56–60"
        item = {name = name, level = level, group = group, band = band}
        self.metadata[link] = item
    end
    limits = limits or self:limits()
    local limit = limits[item.group .. item.band]
    if not limit then return nil, "prices" end
    return limit, item
end

function Sniper:entry(key, row, limits)
    if not row or not row.auctionID or type(row.buyoutAmount) ~= "number" or row.buyoutAmount <= 0 then return nil, "listing" end
    if row.containsOwnerItem or row.containsAccountItem then return nil, "owned" end
    if row.itemKey and not sameKey(key, row.itemKey) then return nil, "type" end
    local link = row.itemLink
    if not link and C_AuctionHouse.GetItemKeySampleLink then
        link = C_AuctionHouse.GetItemKeySampleLink(key)
    end
    local limit, item = self:valuation(link, limits)
    if not limit then return nil, item end
    if row.buyoutAmount > limit.cap then return nil, "price" end
    if row.buyoutAmount > self.session:remaining() or row.buyoutAmount > GetMoney() then return nil, "budget" end
    return {id = row.auctionID, key = key, link = link, name = item.name, level = item.level, group = item.group, cost = row.buyoutAmount, revenue = limit.revenue, seen = GetTime()}
end

function Sniper:refresh()
    if not self.running or self.refreshing or self.request or self.candidate or self.session.db.nativePending then return end
    self:tick()
end

function Sniper:tick()
    if not self.running then return end
    if not self.scanner.opened then
        self:stop("AH closed")
        return
    end
    if self.session.db.nativePending then
        self.status = "Session paused — awaiting purchase confirmation"
        return
    end
    if addon.foreverForge.busy() or (not self.refreshing and select(2, self.scanner:getStatus())) then
        self:stop("Another scanner active")
        return
    end
    if self.session:remaining() <= 0 then self:stop("Budget exhausted"); return end
    local now = GetTime()
    if self.refreshing then
        local status, active, done, count = self.scanner:getStatus()
        if active then
            self.scanner:tick()
            self.status = string.format("Refreshing prices %d/%d — %s", done, count, status)
            return
        end
        self.refreshing = false
        self.refreshAt = now + self.scanner.db.refreshMinutes * 60
        self.nextAt = math.max(self.nextAt, self.scanner.nextAt)
        self.status = "Prices refreshed — resuming search"
    end
    if now >= self.refreshAt and not self.request then
        self.candidate, self.keys, self.index, self.moreBrowse = nil, {}, 1, false
        if now < self.nextAt then return end
        self.refreshing = true
        self.scanner:start(true)
        self.status = "Refreshing market prices (0/6)"
        return
    end
    if self.candidate then
        if now - self.candidate.seen <= 15 then return end
        self.candidate = nil
    end
    if self.request then
        if now - self.request.at > config.queryTimeout then
            self.request = nil
            self.nextAt = now + config.timeoutBackoff
            self.status = "Search timed out; retrying"
        end
        return
    end
    if now < self.nextAt or not addon.auction.ready() then return end
    local _, highest = self:limits()
    if highest <= 0 then
        self.status = "No usable prices — waiting for next refresh"
        return
    end
    self.nextAt = now + config.sniperQueryInterval
    local ah = C_AuctionHouse
    if self.moreBrowse and not self.keys[self.index] then
        self.moreBrowse = false
        self.request = {kind = "browse", at = now}
        self.status = "Loading next equipment page"
        ah.RequestMoreBrowseResults()
        return
    end
    local key = self.keys[self.index]
    local sorts = {{sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false}, {sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false}}
    if key then
        self.index = self.index + 1
        self.request = {kind = "item", key = key, at = now}
        self.status = "Checking equipment " .. (self.index - 1) .. "/" .. #self.keys
        if type(ah.HasSearchResults) == "function" and ah.HasSearchResults(key) and type(ah.RefreshItemSearchResults) == "function" then
            ah.RefreshItemSearchResults(key)
        else
            ah.SendSearchQuery(key, sorts, true, 46, 60)
        end
    else
        self.keys, self.index, self.seenKeys = {}, 1, {}
        self.browsePages = 0
        self.request = {kind = "browse", at = now}
        self.status = "Searching uncommon equipment"
        ah.SendBrowseQuery({searchString = "", sorts = sorts, minLevel = 46, maxLevel = 60, filters = {Enum.AuctionHouseFilter.UncommonQuality or ((Enum.AuctionHouseFilter.PoorQuality or 6) + 2)}, itemClassFilters = {{classID = 2}, {classID = 4}}})
    end
end

function Sniper:receive(event, arg)
    local request = self.request
    if not self.running or self.refreshing or not request then return end
    local ah = C_AuctionHouse
    local started = GetTime()
    local profile = debugprofilestop or function() return GetTime() * 1000 end
    local processingStarted = profile()
    local limits, highest = self:limits()
    if request.kind == "browse" and event:find("BROWSE_RESULTS", 1, true) then
        local rows = ah.GetBrowseResults() or {}
        local unknown, rejected = 0, 0
        local ranked = {}
        self.seenKeys = self.seenKeys or {}
        for _, row in ipairs(rows) do
            local key = row.itemKey
            if key and type(row.minPrice) == "number" and row.minPrice > 0 and row.minPrice <= highest and row.minPrice <= self.session:remaining() and row.minPrice <= GetMoney() then
                local link = ah.GetItemKeySampleLink and ah.GetItemKeySampleLink(key)
                local limit, reason = self:valuation(link or key.itemID, limits)
                local eligible = limit and row.minPrice <= limit.cap
                if not limit and reason == "metadata" then
                    unknown = unknown + 1
                    eligible = true
                end
                local identity = keyIdentity(key)
                if eligible and not self.seenKeys[identity] then
                    self.seenKeys[identity] = true
                    ranked[#ranked + 1] = {key = key, score = limit and limit.revenue - row.minPrice or -row.minPrice}
                elseif not eligible then
                    rejected = rejected + 1
                end
            else
                rejected = rejected + 1
            end
        end
        table.sort(ranked, function(a, b) return a.score > b.score end)
        for _, item in ipairs(ranked) do self.keys[#self.keys + 1] = item.key end
        self.browsePages = (self.browsePages or 0) + 1
        self.moreBrowse = self.browsePages < 10 and type(ah.HasFullBrowseResults) == "function" and type(ah.RequestMoreBrowseResults) == "function" and not ah.HasFullBrowseResults()
        self.diagnostics = string.format("Browse: %d rows | %d queued | %d uncached | %d rejected", #rows, #self.keys, unknown, rejected)
        self.status = self.diagnostics
    elseif request.kind == "item" and event:find("ITEM_SEARCH_RESULTS", 1, true) and sameKey(request.key, arg) then
        local best, counts = nil, {}
        local total = ah.GetNumItemSearchResults(arg) or 0
        for i = 1, total do
            local entry, reason = self:entry(arg, ah.GetItemSearchResultInfo(arg, i), limits)
            if entry then
                counts.eligible = (counts.eligible or 0) + 1
                if not best or entry.revenue - entry.cost > best.revenue - best.cost then best = entry end
            else
                counts[reason] = (counts[reason] or 0) + 1
            end
        end
        self.candidate = best
        self.status = best and "Opportunity ready — confirm purchase" or string.format("Checked %d listings — none eligible", total)
        self.diagnostics = string.format("%d eligible | %d over cap | %d budget | %d no prices\n%d metadata | %d level/rarity/type | %d owned | %d invalid", counts.eligible or 0, counts.price or 0, counts.budget or 0, counts.prices or 0, counts.metadata or 0, (counts.level or 0) + (counts.rarity or 0) + (counts.type or 0), counts.owned or 0, counts.listing or 0)
    else
        return
    end
    self.diagnostics = self.diagnostics .. string.format("\nQuery %.0fms | filter %.0fms", (started - request.at) * 1000, profile() - processingStarted)
    self.request = nil
end

function Sniper:skip()
    self.candidate = nil
    self.status = "Skipped"
end

function Sniper:buy()
    local target = self.candidate
    if not self.running or self.refreshing or GetTime() >= self.refreshAt or not target or not self.scanner.opened or addon.foreverForge.busy() or select(2, self.scanner:getStatus()) or self.session.db.nativePending then return end
    if GetTime() - target.seen > 15 then self:skip(); return end
    if not addon.auction.ready() then self.status = "AH throttled — try again"; return end
    local fresh
    self.metadata[target.link] = nil
    local limits = self:limits()
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(target.key) do
        local row = C_AuctionHouse.GetItemSearchResultInfo(target.key, i)
        if row and row.auctionID == target.id then fresh = self:entry(target.key, row, limits); break end
    end
    if not fresh or fresh.cost ~= target.cost or fresh.link ~= target.link or fresh.revenue ~= target.revenue then self:skip(); self.status = "Listing changed or no longer profitable"; return end
    fresh.requestedAt = time()
    if not self.session:reserve(fresh) then return end
    self.candidate = nil
    local ok, err = pcall(C_AuctionHouse.PlaceBid, fresh.id, fresh.cost)
    self.status = ok and "Waiting for server confirmation" or "Purchase uncertain: " .. tostring(err)
end

function Sniper:confirm(id)
    if self.session:confirm(id) then
        self.status = "Purchase confirmed"
        self.nextAt = math.max(self.nextAt, GetTime() + config.sniperQueryInterval)
    end
end

function Sniper:review(pending, purchased)
    if not pending or self.session.db.nativePending ~= pending or self.session:pendingReviewWait() ~= 0 then
        return false
    end
    if purchased then
        if not self.session:confirm(pending.id) then return false end
    else
        self.session.db.nativePending = nil
    end
    self.nextAt = math.max(self.nextAt, GetTime() + config.sniperQueryInterval)
    self.status = self.running and "Purchase reviewed — resuming session" or "Purchase reviewed — session ended"
    return true
end
