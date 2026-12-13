local _, addon = ...
local config = addon.config
local model = {}
addon.model = model

function model.clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function model.parseBuffer(value)
    local number = tonumber(value)
    if not number or number ~= number or number < 0 or number > 50 or number % 1 ~= 0 then
        return nil
    end
    return number
end

function model.initialize(saved)
    local db = type(saved) == "table" and saved or {}
    db.prices = type(db.prices) == "table" and db.prices or {}
    db.buffer = model.parseBuffer(math.floor(model.clamp(tonumber(db.buffer) or 0, 0, 50))) or 0
    db.scale = model.clamp(tonumber(db.scale) or 1, 0.65, 1.5)
    db.sessionBudget = math.floor(model.clamp(tonumber(db.sessionBudget) or 50, 1, 10000))
    db.refreshMinutes = math.floor(model.clamp(tonumber(db.refreshMinutes) or 2, 1, 30))
    db.sniperTiers = type(db.sniperTiers) == "table" and db.sniperTiers or {}
    for _, formula in ipairs(config.formulas) do
        local key = formula.group .. formula.level
        db.sniperTiers[key] = db.sniperTiers[key] ~= false
    end
    return db
end

function model.money(value)
    value = math.floor(value)
    return string.format("%dg %02ds %02dc", math.floor(value / 10000), math.floor(value / 100) % 100, value % 100)
end

function model.price(db, id, now)
    local entry = db.prices[id]
    if type(entry) ~= "table" or type(entry.price) ~= "number" or entry.price <= 0 or type(entry.at) ~= "number" then
        return nil
    end
    return entry.price, math.max(0, now - entry.at)
end

function model.maxAge(db)
    return math.max(config.maxAge, db.refreshMinutes * 60 + config.queryInterval * (#config.reagents - 1) + config.queryTimeout)
end

function model.threshold(formula, db, phases, now)
    local total = 0
    local missing, stale, failed, partial = false, false, false, false
    for id, quantity in pairs(formula.yields) do
        local price, age = model.price(db, id, now)
        local phase = phases[id]
        if phase == "failed" or phase == "empty" then
            failed = true
        elseif not price then
            missing = true
        elseif age > model.maxAge(db) then
            stale = true
        else
            total = total + price * quantity
            partial = partial or db.prices[id].partial == true
        end
    end
    if failed then
        return nil, "failed"
    end
    if stale then
        return nil, "stale"
    end
    if missing then
        return nil, "missing"
    end
    return total * (1 - config.auctionFee) * (1 - db.buffer / 100), partial and "partial" or "ready"
end
