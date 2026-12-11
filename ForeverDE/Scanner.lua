local _, addon = ...
local config, auction, model = addon.config, addon.auction, addon.model
local Scanner = {}
Scanner.__index = Scanner
addon.Scanner = Scanner

function Scanner.new(db)
    return setmetatable({ db = db, active = false, opened = false, single = false,
        pending = nil, nextAt = 0, index = 1, phase = {}, retries = {}, completed = {},
        messages = {}, status = "Open the Auction House" }, Scanner)
end

function Scanner:note(message)
    self.status = message
    table.insert(self.messages, 1, message)
    if #self.messages > 20 then table.remove(self.messages) end
end

function Scanner:stop(message)
    if self.pending then self.phase[self.pending.id] = nil end
    for id in pairs(self.retries) do self.phase[id] = nil end
    self.active, self.single, self.pending = false, false, nil
    self.retries = {}
    self:note(message or "Stopped")
end

function Scanner:start()
    if not self.opened then self:note("Open the Auction House first"); return end
    if self.active then return end
    self.active, self.single = true, false
    self.completed, self.index = {}, 1
    self:note("Starting scan")
end

function Scanner:retry(id)
    if not self.opened then self:note("Open the Auction House to retry"); return end
    if self.pending and self.pending.id == id then return end
    self.retries[id], self.phase[id], self.completed[id] = true, "queued", nil
    if not self.active then self.active, self.single = true, true end
    self:note("Retry queued")
end

function Scanner:doneCount()
    local count = 0
    for _, reagent in ipairs(config.reagents) do
        if self.completed[reagent.id] then count = count + 1 end
    end
    return count
end

function Scanner:finish(phase, price, message, delay)
    local request = self.pending
    if not request then return end
    if price then self.db.prices[request.id] = { price = price, at = time() } end
    self.phase[request.id], self.completed[request.id] = phase, true
    self.pending = nil
    self.nextAt = GetTime() + delay
    if self.single and not next(self.retries) then self.active, self.single = false, false end
    self:note(request.name .. ": " .. message)
end

function Scanner:receive(kind, argument)
    if not self.pending then return end
    local id = type(argument) == "table" and argument.itemID or argument
    if id ~= self.pending.id then return end
    local ok, price, count, full = pcall(auction.results, kind, argument)
    if not ok then
        self:finish("failed", nil, "Result error: " .. tostring(price), config.timeoutBackoff)
        return
    end
    if full then
        local message = (price and model.money(price) or "No buyouts") .. " (" .. count .. " results)"
        self:finish(price and "ready" or "empty", price, message, config.queryInterval)
    end
end

function Scanner:tick()
    if not self.active or not self.opened then return end
    local now = GetTime()
    if self.pending then
        if now - self.pending.sent > config.queryTimeout then
            self:finish("failed", nil, "Timeout", config.timeoutBackoff)
        end
        return
    end
    if now < self.nextAt then return end
    local ok, ready = pcall(auction.ready)
    if not ok then self:stop("Auction API error: " .. tostring(ready)); return end
    if not ready then return end
    local reagent
    for _, candidate in ipairs(config.reagents) do
        if self.retries[candidate.id] then reagent = candidate; break end
    end
    if reagent then
        self.retries[reagent.id] = nil
    elseif self.single then
        self.active, self.single = false, false
        return
    else
        if self.index == 1 and self:doneCount() == #config.reagents then self.completed = {} end
        reagent = config.reagents[self.index]
        self.index = self.index % #config.reagents + 1
    end
    self.phase[reagent.id] = "loading"
    self.pending = { id = reagent.id, name = reagent.name, sent = now }
    self:note("Query: " .. reagent.name)
    local sent, err = pcall(auction.query, reagent.id)
    if not sent then self:finish("failed", nil, "Query error: " .. tostring(err), config.timeoutBackoff) end
end
