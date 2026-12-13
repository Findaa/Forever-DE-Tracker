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
    self.start = button(parent, "Start", 12, -45, 190, function() self.budgetInput:ClearFocus(); self.intervalInput:ClearFocus(); sniper:start() end, nil, "start", 34, 13)
    self.stop = button(parent, "Stop", 208, -45, 190, function() sniper:stop() end, nil, "stop", 34, 13)
    local function refresh()
        local ok, err = pcall(sniper.refresh, sniper)
        if not ok then sniper:recover(err) end
    end
    self.refresh = button(parent, "Refresh", 12, -85, 190, refresh)
    self.review = button(parent, "Review purchases", 12, -85, 190, function()
        if self.openSession then self.openSession() end
    end, nil, "selected")
    self.review:Hide()
    self.skip = button(parent, "Skip", 208, -85, 190, function() sniper:skip() end)
    local function section(title)
        local header = button(parent, title, 12, 0, 386, function() end)
        local body = CreateFrame("Frame", nil, parent)
        body:SetWidth(410)
        return {header = header, body = body, title = title, expanded = true}
    end
    self.limits = section("SESSION LIMITS")
    self.filters = section("EQUIPMENT FILTERS")
    local limits, filters = self.limits.body, self.filters.body
    text(limits, 14, -6, 180, "SESSION BUDGET (GOLD)", 10, palette.muted)
    text(limits, 214, -6, 180, "PRICE REFRESH (MIN)", 10, palette.muted)
    local function setting(x, field, limit)
        local input = CreateFrame("EditBox", nil, limits, "InputBoxTemplate")
        input:SetSize(82, 23)
        input:SetPoint("TOPLEFT", x, -23)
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
    text(limits, 14, -52, 380, "Budget and refresh apply to the next session.", 10, palette.muted)
    local bands = {"46–50", "51–55", "56–60"}
    for column, band in ipairs(bands) do
        text(filters, 100 + (column - 1) * 99, -7, 92, band, 10, palette.muted, "CENTER")
    end
    for row, group in ipairs({"Armor", "Weapons"}) do
        local y = -24 - (row - 1) * 25
        widgets.panel(filters, 12, y, 386, 23, row == 1 and {0.13, 0.18, 0.23} or {0.20, 0.17, 0.12})
        text(filters, 20, y - 6, 80, group:upper(), 10, palette.muted)
        for column, band in ipairs(bands) do
            local category, level = group, band
            local x = 100 + (column - 1) * 99
            local check = CreateFrame("CheckButton", nil, filters, "BackdropTemplate")
            check:SetSize(22, 22)
            check:SetPoint("TOPLEFT", filters, "TOPLEFT", x + 35, y - 1)
            check:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
            check:SetBackdropColor(0.10, 0.12, 0.15, 1)
            check:SetBackdropBorderColor(0.37, 0.42, 0.48, 1)
            check:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
            check:SetHighlightTexture("Interface\\Buttons\\WHITE8X8", "ADD")
            local highlight = check:GetHighlightTexture()
            highlight:SetVertexColor(0.20, 0.23, 0.27, 0.25)
            check:SetChecked(sniper:tierEnabled(category, level))
            check:SetScript("OnClick", function(control)
                local enabled = not not control:GetChecked()
                if enabled ~= sniper:tierEnabled(category, level) and sniper:setTier(category, level, enabled) and sniper.running then
                    self.filterNoticeUntil = GetTime() + 5
                end
                self:render()
            end)
        end
    end
    local opportunity = CreateFrame("Frame", nil, parent)
    opportunity:SetWidth(410)
    self.opportunity = opportunity
    text(opportunity, 14, 0, 380, "NEXT OPPORTUNITY", 10, palette.muted)
    self.item = text(opportunity, 14, -19, 380, "", 13, palette.gold)
    self.item:SetHeight(30)
    self.item:SetWordWrap(true)
    self.details = text(opportunity, 14, -53, 380, "", 11, palette.muted)
    self.details:SetHeight(42)
    self.details:SetWordWrap(true)
    local function buy()
        if not self.buy:IsEnabled() or not sniper.candidate then return end
        local ok, err = pcall(sniper.buy, sniper)
        if not ok then
            sniper:recover(err)
        end
    end
    self.buy = button(opportunity, "Buy displayed item", 14, -101, 384, buy, nil, "start", 32, 13)
    self.onMouseWheel = function(_, delta)
        if delta ~= 0 and parent:IsVisible() then buy() end
    end
    local function bindWheel(frame)
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", self.onMouseWheel)
        for _, child in ipairs({frame:GetChildren()}) do
            bindWheel(child)
        end
    end
    bindWheel(parent)
    self.budget = text(opportunity, 14, -141, 380, "", 11, palette.price)
    self.funds = text(opportunity, 14, -155, 380, "", 10, palette.muted)
    self.diagnostics = text(opportunity, 14, -170, 380, "", 10, palette.muted)
    self.diagnostics:SetHeight(40)
    self.diagnostics:SetWordWrap(true)
    self.pending = text(opportunity, 14, -216, 380, "", 10, palette.orange)
    text(opportunity, 14, -232, 380, "Scroll anywhere in Sniper to buy a found item. 56–60 armor: unverified.", 10, palette.muted)
    for _, section in ipairs({self.limits, self.filters}) do
        section.header:SetScript("OnClick", function()
            if self.budgetInput:HasFocus() then self.budgetInput:ClearFocus() end
            if self.intervalInput:HasFocus() then self.intervalInput:ClearFocus() end
            section.expanded = not section.expanded
            self:layout()
            self:render()
        end)
    end
    self:layout()
    return self
end

function View:layout()
    local y = -117
    for _, section in ipairs({self.limits, self.filters}) do
        section.header:ClearAllPoints()
        section.header:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 12, y)
        section.header:SetFDECaption((section.expanded and "-  " or "+  ") .. section.title)
        y = y - 25
        local height = section == self.limits and 71 or 78
        section.body:ClearAllPoints()
        section.body:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, y)
        section.body:SetHeight(height)
        section.body:SetShown(section.expanded)
        if section.expanded then y = y - height end
        y = y - 5
    end
    self.opportunity:ClearAllPoints()
    self.opportunity:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, y - 4)
    self.opportunity:SetHeight(250)
    self.height = 79 - y + 254
    if self.onResize then self.onResize(self.height) end
end

function View:render()
    local sniper, entry = self.sniper, self.sniper.candidate
    local enabled = 0
    for _, formula in ipairs(addon.config.formulas) do
        if sniper:tierEnabled(formula.group, formula.level) then enabled = enabled + 1 end
    end
    local db = sniper.scanner.db
    self.limits.header:SetFDECaption(self.limits.expanded and "-  SESSION LIMITS" or string.format("+  SESSION LIMITS  |  %dg / %dm", db.sessionBudget, db.refreshMinutes))
    self.filters.title = string.format("EQUIPMENT FILTERS  |  %d/6", enabled)
    if not sniper.running or (self.filterNoticeUntil and GetTime() >= self.filterNoticeUntil) then
        self.filterNoticeUntil = nil
    end
    local notice = self.filterNoticeUntil and "  |  Changes applied" or ""
    self.filters.header:SetFDECaption((self.filters.expanded and "-  " or "+  ") .. self.filters.title .. notice)
    self.status:SetText(sniper.status)
    if sniper.refreshing then
        local _, _, done, count = sniper.scanner:getStatus()
        self.progress:SetValue(count > 0 and done / count or 0)
        self.progress:Show()
    else
        self.progress:Hide()
    end
    self.start:SetEnabled(not sniper.running)
    if not sniper:hasEnabledTier() and not sniper.running then
        self.status:SetText("Select at least one equipment tier")
    end
    self.stop:SetEnabled(sniper.running == true)
    self.skip:SetEnabled(entry ~= nil and not sniper.refreshing)
    self.refresh:SetEnabled(sniper.running == true and not sniper.refreshing and not sniper.request and not entry)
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
    self.details:SetText(entry and string.format("%s · Required level %d\nBuyout: %s   Expected return: %s\nExpected profit: %s", entry.group, entry.level, money(entry.cost), money(entry.revenue), money(entry.revenue - entry.cost)) or (sniper.refreshing and "Updating all six reagents before searching again." or sniper.running and "Waiting for a profitable listing." or "Press Start to scan and begin a session."))
    local countdown = sniper.running and not sniper.refreshing and math.max(0, math.ceil((sniper.refreshAt or GetTime()) - GetTime()))
    local current = self.session:current()
    local pending = current and #current.pending or 0
    self.budget:SetText("Budget left: " .. money(self.session:available()) .. (countdown and string.format("  |  Refresh %d:%02d", math.floor(countdown / 60), countdown % 60) or ""))
    self.funds:SetText("Bag gold: " .. money(GetMoney()))
    local review = not sniper.running and pending > 0
    self.review:SetShown(review)
    self.refresh:SetShown(not review)
    self.pending:SetText(pending > 0 and (review and string.format("%d unconfirmed — click Review purchases", pending) or string.format("%d unconfirmed — review after stopping", pending)) or "")
    self.buy:SetEnabled(entry ~= nil and sniper.running == true and not sniper.refreshing and GetTime() < sniper.refreshAt and entry.cost <= GetMoney() and entry.cost <= self.session:remaining())
    self.buy:SetAlpha(self.buy:IsEnabled() and 1 or 0.45)
end
