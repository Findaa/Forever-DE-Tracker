local _, addon = ...
local View = {}
View.__index = View
addon.SessionView = View

function View.new(parent, session, sniper, widgets, palette)
    local self = setmetatable({frame = parent, session = session, index = 1}, View)
    local text, button = widgets.text, widgets.button
    text(parent, 14, -9, 380, "BUYING SESSIONS", 10, palette.gold)
    text(parent, 14, -27, 380, "Sessions start and end automatically with Sniper.", 11, palette.muted)
    self.status = text(parent, 14, -70, 380, "", 10, palette.orange)
    self.merge = button(parent, "Merge with newer", 14, -43, 145, function()
        local ok, err = session:merge(self.index)
        if ok then self.index = self.index - 1 end
        self.status:SetText(ok and "Sessions merged" or err)
    end)
    self.resolve = button(parent, "Resolve", 284, -43, 109, function()
        local pending = session.db.nativePending
        if not pending or time() - (pending.requestedAt or 0) < 30 then
            self.status:SetText("Wait 30 seconds for a purchase response")
            return
        end
        StaticPopup_Show("FOREVERDE_RESOLVE_PENDING", nil, nil, pending.id)
    end)
    StaticPopupDialogs["FOREVERDE_RESOLVE_PENDING"] = {
        text = "Check your mail and AH first. Did the pending purchase actually occur?",
        button1 = "Not purchased", button2 = "Cancel", button3 = "Purchased", timeout = 0, whileDead = true, hideOnEscape = true,
        OnAlt = function(_, id)
            if session:confirm(id) then
                self.status:SetText("Purchase manually confirmed by player")
            end
        end,
        OnAccept = function(_, id)
            if session.db.nativePending and session.db.nativePending.id == id then
                session.db.nativePending = nil
                self.status:SetText("Unconfirmed purchase cleared by player")
            end
        end,
    }
    self.summary = text(parent, 14, -90, 380, "", 12, palette.price)
    self.summary:SetHeight(108)
    self.summary:SetWordWrap(true)
    self.heading = text(parent, 14, -205, 230, "", 10, palette.muted)
    button(parent, "Older", 263, -199, 62, function() self.index = math.min(#session.db.nativeSessions, self.index + 1); self.index = math.max(1, self.index) end)
    button(parent, "Newer", 331, -199, 62, function() self.index = math.max(1, self.index - 1) end)
    self.rows = {}
    for i = 1, 5 do
        self.rows[i] = text(parent, 14, -229 - (i - 1) * 29, 380, "", 10, palette.muted)
        self.rows[i]:SetHeight(27)
        self.rows[i]:SetWordWrap(true)
    end
    return self
end

function View:render()
    local sessions = self.session.db.nativeSessions
    if self.latest ~= sessions[1] then
        self.latest = sessions[1]
        self.index = 1
    end
    self.index = math.max(1, math.min(self.index, #sessions))
    local current = sessions[self.index]
    local newer = sessions[self.index - 1]
    self.merge:SetEnabled(not self.session.db.nativePending and current ~= nil and current.ended ~= nil and newer ~= nil and newer.ended ~= nil)
    self.merge:SetAlpha(self.merge:IsEnabled() and 1 or 0.45)
    local pending = self.session.db.nativePending
    self.resolve:SetEnabled(pending ~= nil and time() - (pending.requestedAt or 0) >= 30)
    self.resolve:SetAlpha(self.resolve:IsEnabled() and 1 or 0.45)
    local money = addon.model.money
    if not current then self.summary:SetText("No session yet"); self.heading:SetText("") else
        local profit = current.revenue - current.spent
        local roi = current.spent > 0 and profit / current.spent * 100 or 0
        self.summary:SetText(string.format("%s · %d items\nSpent: %s / %s\nExpected return: %s\nExpected profit: %s (%.1f%% ROI)\nRemaining: %s", current.ended and "Ended" or "Active", #current.purchases, money(current.spent), money(current.budget), money(current.revenue), money(profit), roi, money(math.max(0, current.budget - current.spent))))
        self.heading:SetText(string.format("%d/%d · %s · PURCHASES", self.index, #sessions, date("%d %b %H:%M", current.started)))
    end
    for i, label in ipairs(self.rows) do
        local entry = current and current.purchases[i]
        label:SetText(entry and (entry.name .. " · " .. money(entry.cost) .. "\nExpected profit: " .. money(entry.revenue - entry.cost)) or "")
    end
    if self.session.db.nativePending then self.status:SetText("Unconfirmed purchase: new purchases blocked") end
end
