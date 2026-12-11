local _, addon = ...
local Session = {}
Session.__index = Session
addon.Session = Session

function Session.new(db)
    db.nativeSessions = type(db.nativeSessions) == "table" and db.nativeSessions or {}
    if db.nativeSessions[1] and not db.nativeSessions[1].ended then
        db.nativeSessions[1].ended = time()
    end
    return setmetatable({db = db}, Session)
end

function Session:current()
    return self.db.nativeSessions[1]
end

function Session:start(gold)
    if self.db.nativePending then return false, "Purchase awaiting confirmation" end
    if not gold or gold < 1 or gold > 10000 or gold ~= math.floor(gold) then
        return false, "Enter a budget of 1–10000 gold"
    end
    self:finish()
    table.insert(self.db.nativeSessions, 1, {budget = gold * 10000, started = time(), spent = 0, revenue = 0, purchases = {}})
    while #self.db.nativeSessions > 20 do table.remove(self.db.nativeSessions) end
    return true
end

function Session:finish()
    local current = self:current()
    if current and not current.ended then current.ended = time() end
    return true
end

function Session:merge(index)
    local sessions = self.db.nativeSessions
    local newer, older = sessions[index - 1], sessions[index]
    if self.db.nativePending or not newer or not older or not newer.ended or not older.ended then
        return false, "Select an ended session with an ended newer session"
    end
    newer.started = math.min(newer.started, older.started)
    newer.ended = math.max(newer.ended, older.ended)
    newer.budget = newer.budget + older.budget
    newer.spent = newer.spent + older.spent
    newer.revenue = newer.revenue + older.revenue
    for _, entry in ipairs(older.purchases) do table.insert(newer.purchases, entry) end
    table.sort(newer.purchases, function(a, b) return a.at > b.at end)
    table.remove(sessions, index)
    return true
end

function Session:pendingReviewWait()
    local pending = self.db.nativePending
    if not pending then return nil end
    return math.max(0, math.ceil(30 - (time() - (pending.requestedAt or 0))))
end

function Session:available()
    local current = self:current()
    if not current or current.ended then return 0 end
    local pending = self.db.nativePending
    return math.max(0, current.budget - current.spent - (pending and pending.cost or 0))
end

function Session:remaining()
    if self.db.nativePending then return 0 end
    return self:available()
end

function Session:reserve(entry)
    if entry.cost > self:remaining() then return false end
    self.db.nativePending = entry
    return true
end

function Session:confirm(id)
    local entry = self.db.nativePending
    local current = self:current()
    if not entry or entry.id ~= id or not current then return false end
    current.spent = current.spent + entry.cost
    current.revenue = current.revenue + entry.revenue
    entry.at = time()
    table.insert(current.purchases, 1, entry)
    self.db.nativePending = nil
    return true
end
