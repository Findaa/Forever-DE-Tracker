local _, addon = ...
local Session = {}
Session.__index = Session
addon.Session = Session

function Session.new(db)
    db.nativeSessions = type(db.nativeSessions) == "table" and db.nativeSessions or {}
    for _, session in ipairs(db.nativeSessions) do
        session.pending = session.pending or {}
        session.ended = session.ended or time()
    end
    if db.nativePending then
        local current = db.nativeSessions[1]
        if not current then
            current = {started = time(), ended = time(), budget = db.nativePending.cost, spent = 0, revenue = 0, purchases = {}, pending = {}}
            table.insert(db.nativeSessions, 1, current)
        end
        table.insert(current.pending, db.nativePending)
        db.nativePending = nil
    end
    return setmetatable({db = db}, Session)
end

function Session:current()
    return self.db.nativeSessions[1]
end

function Session:start(gold)
    if not gold or gold < 1 or gold > 10000 or gold ~= math.floor(gold) then
        return false, "Enter a budget of 1–10000 gold"
    end
    self:finish()
    table.insert(self.db.nativeSessions, 1, {budget = gold * 10000, started = time(), spent = 0, revenue = 0, purchases = {}, pending = {}})
    for i = #self.db.nativeSessions, 21, -1 do
        if #self.db.nativeSessions[i].pending == 0 then table.remove(self.db.nativeSessions, i) end
    end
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
    if not newer or not older or not newer.ended or not older.ended or #newer.pending > 0 or #older.pending > 0 then
        return false, "Review both ended sessions before merging"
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

function Session:reserved(session)
    local total = 0
    for _, entry in ipairs(session.pending) do total = total + entry.cost end
    return total
end

function Session:available()
    local current = self:current()
    if not current or current.ended then return 0 end
    return math.max(0, current.budget - current.spent - self:reserved(current))
end

function Session:remaining()
    return self:available()
end

function Session:hasAuction(id)
    for _, session in ipairs(self.db.nativeSessions) do
        for _, entry in ipairs(session.pending) do if entry.id == id then return true end end
        for _, entry in ipairs(session.purchases) do if entry.id == id then return true end end
    end
    return false
end

function Session:reserve(entry)
    if entry.cost > self:remaining() or self:hasAuction(entry.id) then return false end
    table.insert(self:current().pending, entry)
    return true
end

function Session:settle(session, entry, purchased)
    for i, pending in ipairs(session.pending) do
        if pending == entry then
            table.remove(session.pending, i)
            if purchased then
                session.spent = session.spent + entry.cost
                session.revenue = session.revenue + entry.revenue
                entry.at = entry.requestedAt or time()
                table.insert(session.purchases, 1, entry)
            end
            return true
        end
    end
    return false
end

function Session:confirm(id)
    if type(id) ~= "number" then return false end
    for _, session in ipairs(self.db.nativeSessions) do
        for _, entry in ipairs(session.pending) do
            if entry.id == id then return self:settle(session, entry, true) end
        end
    end
    return false
end

function Session:review(session, entry, purchased)
    if not session or not session.ended then return false end
    return self:settle(session, entry, purchased)
end
