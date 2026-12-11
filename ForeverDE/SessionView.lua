local _, addon = ...
local View = {}
View.__index = View
addon.SessionView = View

function View.new(parent, session, sniper, widgets, palette)
    local self = setmetatable({frame = parent, session = session, sniper = sniper, index = 1}, View)
    local text, button = widgets.text, widgets.button
    local money = addon.model.money
    self.palette = palette
    text(parent, 14, -9, 380, "BUYING SESSIONS", 10, palette.gold)
    text(parent, 14, -27, 380, "Sessions start and end automatically with Sniper.", 11, palette.muted)
    self.status = text(parent, 14, -70, 380, "", 10, palette.orange)
    self.status:SetHeight(48)
    self.status:SetWordWrap(true)
    self.merge = button(parent, "Merge with newer", 14, -43, 145, function()
        local ok, err = session:merge(self.index)
        if ok then self.index = self.index - 1 end
        self.notice = ok and "Sessions merged" or err
    end)
    self.resolve = button(parent, "Review purchase", 264, -43, 129, function()
        local pending = session.db.nativePending
        if not pending or session:pendingReviewWait() ~= 0 then return end
        StaticPopup_Show("FOREVERDE_RESOLVE_PENDING", pending.name or "Unknown item", money(pending.cost), pending)
    end, nil, "selected")
    StaticPopupDialogs["FOREVERDE_RESOLVE_PENDING"] = {
        text = "Purchase not confirmed by the server:\n%s — %s\n\nCheck your auction mail or inventory first.\nPurchased: record the cost and expected return.\nNot purchased: clear the request without recording a purchase.\nCancel if you are unsure. No new purchase will be made.",
        button1 = "Purchased", button2 = "Cancel", button3 = "Not purchased", timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(_, pending)
            if sniper:review(pending, true) then
                self.notice = sniper.running and "Purchase recorded. Sniper resumes automatically." or "Purchase recorded. Start Sniper for a new session."
            end
        end,
        OnAlt = function(_, pending)
            if sniper:review(pending, false) then
                self.notice = sniper.running and "Request cleared. Sniper resumes automatically." or "Request cleared. Start Sniper for a new session."
            end
        end,
    }
    self.summary = text(parent, 14, -121, 380, "", 12, palette.price)
    self.summary:SetHeight(108)
    self.summary:SetWordWrap(true)
    self.heading = text(parent, 14, -236, 230, "", 10, palette.muted)
    button(parent, "Older", 263, -230, 62, function() self.index = math.min(#session.db.nativeSessions, self.index + 1); self.index = math.max(1, self.index) end)
    button(parent, "Newer", 331, -230, 62, function() self.index = math.max(1, self.index - 1) end)
    self.rows = {}
    for i = 1, 5 do
        self.rows[i] = text(parent, 14, -260 - (i - 1) * 29, 380, "", 10, palette.muted)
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
    local wait = self.session:pendingReviewWait()
    self.resolve:SetShown(pending ~= nil)
    self.resolve:SetEnabled(wait == 0)
    self.resolve:SetAlpha(self.resolve:IsEnabled() and 1 or 0.45)
    local money = addon.model.money
    if pending then
        self.notice = nil
        self.status:SetTextColor(unpack(self.palette.orange))
        local instruction = wait > 0 and string.format("Waiting for server (%ds). Buying is paused.", wait) or "Check mail or inventory, then Review purchase. No need to stop Sniper."
        self.status:SetText(string.format("%s — %s\n%s", pending.name or "Unknown item", money(pending.cost), instruction))
    else
        self.status:SetTextColor(unpack(self.palette.muted))
        self.status:SetText(self.notice or "No purchases awaiting review.")
    end
    if not current then self.summary:SetText("No session yet"); self.heading:SetText("") else
        local profit = current.revenue - current.spent
        local roi = current.spent > 0 and profit / current.spent * 100 or 0
        self.summary:SetText(string.format("%s · %d items\nSpent: %s / %s\nExpected return: %s\nExpected profit: %s (%.1f%% ROI)\nRemaining: %s", current.ended and "Ended" or (pending and self.index == 1 and "Paused for review" or "Active"), #current.purchases, money(current.spent), money(current.budget), money(current.revenue), money(profit), roi, money(math.max(0, current.budget - current.spent))))
        self.heading:SetText(string.format("%d/%d · %s · PURCHASES", self.index, #sessions, date("%d %b %H:%M", current.started)))
    end
    for i, label in ipairs(self.rows) do
        local entry = current and current.purchases[i]
        label:SetText(entry and (entry.name .. " · " .. money(entry.cost) .. "\nExpected profit: " .. money(entry.revenue - entry.cost)) or "")
    end
end
