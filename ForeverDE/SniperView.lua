local _, addon = ...
local View = {}
View.__index = View
addon.SniperView = View

function View.new(parent, sniper, session, widgets, palette)
    local self = setmetatable({frame = parent, sniper = sniper, session = session}, View)
    local text, button = widgets.text, widgets.button
    self.status, self.progress = widgets.statusPanel(parent, 0, 36)
    self.status:SetHeight(25)
    self.status:SetWordWrap(true)
    self.start = button(parent, "Start", 14, -45, 70, function() self.budgetInput:ClearFocus(); self.intervalInput:ClearFocus(); sniper:start() end, nil, "start")
    self.stop = button(parent, "Stop", 90, -45, 70, function() sniper:stop() end, nil, "stop")
    local function refresh()
        local ok, err = pcall(sniper.refresh, sniper)
        if not ok then sniper:stop("Search error: " .. tostring(err)) end
    end
    self.refresh = button(parent, "Refresh", 166, -45, 80, refresh)
    self.refresh:EnableMouseWheel(true)
    self.refresh:SetScript("OnMouseWheel", refresh)
    self.review = button(parent, "Review purchase", 166, -45, 156, function()
        if self.openSession then self.openSession() end
    end, nil, "selected")
    self.review:Hide()
    self.skip = button(parent, "Skip", 328, -45, 70, function() sniper:skip() end)
    text(parent, 14, -78, 180, "SESSION BUDGET (GOLD)", 10, palette.muted)
    text(parent, 214, -78, 180, "PRICE REFRESH (MIN)", 10, palette.muted)
    local function setting(x, field, limit)
        local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
        input:SetSize(82, 23)
        input:SetPoint("TOPLEFT", x, -94)
        input:SetNumeric(true)
        input:SetMaxLetters(5)
        input:SetAutoFocus(false)
        input:SetText(tostring(sniper.scanner.db[field]))
        input:SetScript("OnEditFocusLost", function(control)
            local value = tonumber(control:GetText())
            if value and value >= 1 and value <= limit and not sniper.running then
                sniper.scanner.db[field] = math.floor(value)
            end
            control:SetText(tostring(sniper.scanner.db[field]))
        end)
        input:SetScript("OnEnterPressed", function(control) control:ClearFocus() end)
        input:SetScript("OnEscapePressed", function(control) control:ClearFocus() end)
        return input
    end
    self.budgetInput = setting(14, "sessionBudget", 10000)
    self.intervalInput = setting(214, "refreshMinutes", 30)
    text(parent, 14, -123, 380, "Settings apply to the next session.", 10, palette.muted)
    text(parent, 14, -143, 380, "NEXT OPPORTUNITY", 10, palette.muted)
    self.item = text(parent, 14, -162, 380, "", 13, palette.gold)
    self.item:SetHeight(36)
    self.item:SetWordWrap(true)
    self.details = text(parent, 14, -205, 380, "", 11, palette.muted)
    self.details:SetHeight(48)
    self.details:SetWordWrap(true)
    self.buy = button(parent, "Buy displayed item", 14, -265, 384, function()
        local ok, err = pcall(sniper.buy, sniper)
        if not ok then
            if session.db.nativePending then
                sniper.status = "Purchase uncertain — review in Session"
            else
                sniper:stop("Purchase error: " .. tostring(err))
            end
        end
    end, nil, "start")
    self.budget = text(parent, 14, -301, 380, "", 11, palette.price)
    self.diagnostics = text(parent, 14, -326, 380, "", 10, palette.muted)
    self.diagnostics:SetHeight(40)
    self.diagnostics:SetWordWrap(true)
    text(parent, 14, -374, 380, "Scroll over Refresh to scan. 56–60 armor: unverified.", 10, palette.muted)
    return self
end

function View:render()
    local sniper, entry = self.sniper, self.sniper.candidate
    local wait = self.session:pendingReviewWait()
    if wait == nil then
        self.status:SetText(sniper.status)
    elseif wait > 0 then
        self.status:SetText(string.format("Waiting for purchase confirmation — review in %ds", wait))
    else
        self.status:SetText(sniper.running and "Session paused — review purchase to resume" or "Review outstanding purchase before starting")
    end
    if sniper.refreshing then
        local _, _, done, count = sniper.scanner:getStatus()
        self.progress:SetValue(count > 0 and done / count or 0)
        self.progress:Show()
    else
        self.progress:Hide()
    end
    self.review:SetShown(wait ~= nil)
    self.refresh:SetShown(wait == nil)
    self.start:SetEnabled(not sniper.running and wait == nil)
    self.stop:SetEnabled(sniper.running == true)
    self.skip:SetEnabled(entry ~= nil and not sniper.refreshing and wait == nil)
    self.refresh:SetEnabled(sniper.running == true and not sniper.refreshing and not sniper.request and not entry and not self.session.db.nativePending)
    for _, control in ipairs({self.start, self.stop, self.skip, self.refresh}) do control:SetAlpha(control:IsEnabled() and 1 or 0.45) end
    if sniper.running then
        self.budgetInput:Disable()
        self.intervalInput:Disable()
    else
        self.budgetInput:Enable()
        self.intervalInput:Enable()
    end
    self.diagnostics:SetText(not sniper.refreshing and sniper.diagnostics or "Prices refresh automatically. Stop other AH scanners.")
    self.item:SetText(entry and entry.name or "No opportunity ready")
    local money = addon.model.money
    self.details:SetText(entry and string.format("%s · Required level %d\nBuyout: %s   Expected return: %s\nExpected profit: %s", entry.group, entry.level, money(entry.cost), money(entry.revenue), money(entry.revenue - entry.cost)) or (wait ~= nil and (sniper.running and "Review the purchase to continue the same session." or "Review the purchase before starting a new session.") or sniper.refreshing and "Updating all six reagents before searching again." or sniper.running and "Waiting for a profitable listing." or "Press Start to scan and begin a session."))
    local countdown = sniper.running and wait == nil and not sniper.refreshing and math.max(0, math.ceil((sniper.refreshAt or GetTime()) - GetTime()))
    self.budget:SetText("Remaining: " .. money(self.session:available()) .. (countdown and string.format("  |  Refresh %d:%02d", math.floor(countdown / 60), countdown % 60) or ""))
    self.buy:SetEnabled(entry ~= nil and sniper.running == true and not sniper.refreshing and GetTime() < sniper.refreshAt and not self.session.db.nativePending)
    self.buy:SetAlpha(self.buy:IsEnabled() and 1 or 0.45)
end
