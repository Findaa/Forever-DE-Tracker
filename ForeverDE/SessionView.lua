local _, addon = ...
local View = {}
View.__index = View
addon.SessionView = View

function View.new(parent, session, sniper, widgets, palette)
    local self = setmetatable({frame = parent, session = session, index = 1, page = 1}, View)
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
        if ok then self.index = self.index - 1; self.page = 1 end
        self.notice = ok and "Sessions merged" or err
    end)
    self.resolve = button(parent, "Review next", 264, -43, 129, function()
        local current = session.db.nativeSessions[self.index]
        local entry = current and current.ended and current.pending[1]
        if entry then
            StaticPopup_Show("FOREVERDE_RESOLVE_PENDING", entry.name or "Unknown item", money(entry.cost), {session = current, entry = entry})
        end
    end, nil, "selected")
    StaticPopupDialogs["FOREVERDE_RESOLVE_PENDING"] = {
        text = "Purchase not confirmed by the server:\n%s — %s\n\nCheck your auction mail or inventory first.\nPurchased: record cost and expected return.\nNot purchased: remove from review.\nCancel if unsure.",
        button1 = "Purchased", button2 = "Cancel", button3 = "Not purchased", timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(_, data)
            if session:review(data.session, data.entry, true) then self.notice = "Purchase recorded" end
        end,
        OnAlt = function(_, data)
            if session:review(data.session, data.entry, false) then self.notice = "Request cleared" end
        end,
    }
    self.summary = text(parent, 14, -121, 380, "", 12, palette.price)
    self.summary:SetHeight(108)
    self.summary:SetWordWrap(true)
    self.heading = text(parent, 14, -236, 230, "", 10, palette.muted)
    button(parent, "Older", 263, -230, 62, function() self.index = math.max(1, math.min(#session.db.nativeSessions, self.index + 1)); self.page = 1 end)
    button(parent, "Newer", 331, -230, 62, function() self.index = math.max(1, self.index - 1); self.page = 1 end)
    self.rows = {}
    for i = 1, 5 do
        self.rows[i] = text(parent, 14, -260 - (i - 1) * 29, 380, "", 10, palette.muted)
        self.rows[i]:SetHeight(27)
        self.rows[i]:SetWordWrap(true)
    end
    self.pageLabel = text(parent, 14, -411, 180, "", 10, palette.muted)
    self.previous = button(parent, "<", 263, -405, 62, function() self.page = math.max(1, self.page - 1) end)
    self.next = button(parent, ">", 331, -405, 62, function() self.page = self.page + 1 end)
    return self
end

function View:render()
    local sessions = self.session.db.nativeSessions
    if self.latest ~= sessions[1] then
        self.latest = sessions[1]
        self.index, self.page = 1, 1
    end
    self.index = math.max(1, math.min(self.index, #sessions))
    local current = sessions[self.index]
    local newer = sessions[self.index - 1]
    local count = current and #current.pending or 0
    local review = current and current.ended and count > 0
    self.merge:SetEnabled(not not (current and current.ended and newer and newer.ended and count == 0 and #newer.pending == 0))
    self.merge:SetAlpha(self.merge:IsEnabled() and 1 or 0.45)
    self.resolve:SetShown(not not review)
    self.resolve:SetEnabled(not not review)
    local money = addon.model.money
    self.status:SetTextColor(unpack(count > 0 and self.palette.orange or self.palette.muted))
    self.status:SetText(count > 0 and string.format("%d unconfirmed · %s reserved\n%s", count, money(self.session:reserved(current)), review and "Check mail or inventory, then Review next." or "Scanning continues. Review after stopping.") or self.notice or "No purchases awaiting review.")
    if not current then
        self.summary:SetText("No session yet")
        self.heading:SetText("")
    else
        local profit = current.revenue - current.spent
        local roi = current.spent > 0 and profit / current.spent * 100 or 0
        self.summary:SetText(string.format("%s · %d confirmed items\nSpent: %s / %s\nExpected return: %s\nExpected profit: %s (%.1f%% ROI)\nRemaining: %s", current.ended and "Ended" or "Active", #current.purchases, money(current.spent), money(current.budget), money(current.revenue), money(profit), roi, money(math.max(0, current.budget - current.spent - self.session:reserved(current)))))
        self.heading:SetText(string.format("%d/%d · %s · %s", self.index, #sessions, date("%d %b %H:%M", current.started), count > 0 and "REVIEW" or "PURCHASES"))
    end
    local entries = current and (count > 0 and current.pending or current.purchases) or {}
    local pages = math.max(1, math.ceil(#entries / 5))
    self.page = math.min(self.page, pages)
    self.pageLabel:SetText(string.format("%d / %d pages", self.page, pages))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    for i, label in ipairs(self.rows) do
        local entry = entries[(self.page - 1) * 5 + i]
        label:SetText(entry and ((entry.name or "Unknown item") .. " · " .. money(entry.cost) .. "\n" .. (count > 0 and "Unconfirmed · " .. date("%H:%M:%S", entry.requestedAt or current.started) or "Expected profit: " .. money(entry.revenue - entry.cost))) or "")
    end
end
