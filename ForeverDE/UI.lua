local _, addon = ...
local config, model = addon.config, addon.model
local UI = {}
UI.__index = UI
addon.UI = UI

local palette = {
    gold = {0.90, 0.74, 0.40},
    muted = {0.57, 0.60, 0.64},
    green = {0.51, 0.81, 0.60},
    red = {1, 0.35, 0.35},
    orange = {1, 0.55, 0.3},
    price = {0.94, 0.83, 0.57},
}
local buttonStyles = {
    normal = {background = {0.14, 0.16, 0.19}, border = {0.25, 0.28, 0.32}, text = {0.71, 0.73, 0.79}},
    start = {background = {0.14, 0.22, 0.18}, border = {0.24, 0.39, 0.30}, text = {0.51, 0.81, 0.60}},
    stop = {background = {0.22, 0.15, 0.16}, border = {0.40, 0.26, 0.28}, text = {0.91, 0.59, 0.59}},
    selected = {background = {0.26, 0.22, 0.13}, border = {0.56, 0.44, 0.25}, text = palette.gold},
}
local white = "Interface\\Buttons\\WHITE8X8"

local function text(parent, x, y, width, value, size, color, alignment)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetFont(STANDARD_TEXT_FONT, size)
    label:SetText(value)
    label:SetTextColor(unpack(color))
    label:SetJustifyH(alignment or "LEFT")
    return label
end

local function panel(parent, x, y, width, height, color)
    local texture = parent:CreateTexture(nil, "BACKGROUND")
    texture:SetPoint("TOPLEFT", x, y)
    texture:SetSize(width, height)
    texture:SetColorTexture(color[1], color[2], color[3], 1)
end

local function button(parent, caption, x, y, width, callback, iconTexture, style, height, fontSize)
    local control = CreateFrame("Button", nil, parent, "BackdropTemplate")
    control:SetSize(width, height or 22)
    control:SetPoint("TOPLEFT", x, y)
    control:SetBackdrop({bgFile = white, edgeFile = white, edgeSize = 1})
    local label = control:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if fontSize then label:SetFont(STANDARD_TEXT_FONT, fontSize) end
    local icon
    if iconTexture then
        icon = control:CreateTexture(nil, "ARTWORK")
        icon:SetSize(12, 12)
        icon:SetPoint("CENTER", control, "CENTER", -7, 0)
        icon:SetTexture(iconTexture)
        icon:SetVertexColor(unpack(palette.gold))
        label:SetPoint("CENTER", control, "CENTER", 7, 0)
    else
        label:SetPoint("CENTER")
    end
    label:SetText(caption)
    local current = buttonStyles[style or "normal"]
    local function paint(hover)
        local r, g, b = unpack(current.background)
        local lift = hover and 0.055 or 0
        control:SetBackdropColor(r + lift, g + lift, b + lift, 1)
        local br, bg, bb = unpack(current.border)
        control:SetBackdropBorderColor(br, bg, bb, 1)
        label:SetTextColor(unpack(current.text))
        if icon then icon:SetVertexColor(unpack(current.text)) end
    end
    function control:SetFDECaption(value)
        label:SetText(value)
    end
    function control:SetFDEStyle(name)
        current = buttonStyles[name]
        paint(false)
    end
    paint(false)
    control:SetScript("OnEnter", function() paint(true) end)
    control:SetScript("OnLeave", function() paint(false) end)
    control:SetScript("OnClick", callback)
    return control
end

local function bar(parent, x, y, width)
    local control = CreateFrame("StatusBar", nil, parent)
    control:SetPoint("TOPLEFT", x, y)
    control:SetSize(width, 4)
    control:SetStatusBarTexture(white)
    control:SetStatusBarColor(0.73, 0.57, 0.29)
    control:SetMinMaxValues(0, 1)
    local background = control:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.22, 0.24, 0.28, 1)
    control:Hide()
    return control
end

local function statusPanel(parent, y, height)
    panel(parent, 12, y, 386, height, buttonStyles.start.background)
    local label = text(parent, 19, y - 6, 372, "", 10, palette.green)
    return label, bar(parent, 12, y - height - 1, 386)
end

function UI.new(scanner, db, addonName, sniper, session)
    local self = setmetatable({scanner = scanner, sniper = sniper, db = db, rows = {}, values = {}}, UI)
    local frame = CreateFrame("Frame", "ForeverDEPanel", UIParent, "BackdropTemplate")
    self.frame = frame
    frame:SetSize(410, 365)
    frame:SetPoint("CENTER", UIParent, "CENTER", 250, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(window) window:StartMoving() end)
    frame:SetScript("OnDragStop", function(window)
        window:StopMovingOrSizing()
        local point, _, relativePoint, x, y = window:GetPoint()
        db.position = {point, relativePoint, x, y}
    end)
    frame:SetBackdrop({bgFile = white, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
        insets = {left = 3, right = 3, top = 3, bottom = 3}})
    frame:SetBackdropColor(0.09, 0.10, 0.12, 0.99)
    frame:SetBackdropBorderColor(0.44, 0.37, 0.25, 1)
    frame:SetScale(db.scale)
    if type(db.position) == "table" and type(db.position[1]) == "string" and type(db.position[2]) == "string"
        and type(db.position[3]) == "number" and type(db.position[4]) == "number" then
        frame:ClearAllPoints()
        frame:SetPoint(db.position[1], UIParent, db.position[2], db.position[3], db.position[4])
    end
    text(frame, 13, -11, 330, "Forever DE", 18, palette.gold)
    text(frame, 14, -32, 320, "DISENCHANTING MARKET INTELLIGENCE", 9, palette.muted)
    button(frame, "X", 374, -10, 23, function() frame:Hide() end)
    local market = CreateFrame("Frame", nil, frame)
    market:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -30)
    market:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
    self.market = market
    self.status, self.progress = statusPanel(market, -49, 22)
    self.marketStart = button(market, "Start", 14, -78, 163, function()
        if not sniper.running then scanner:start() end
        self:render()
    end, nil, "start", 28, 12)
    self.marketStop = button(market, "Stop", 183, -78, 163, function()
        if not sniper.running then scanner:stop() end
        self:render()
    end, nil, "stop", 28, 12)
    button(market, "Log", 354, -78, 44, function() self:log() end, nil, nil, 28)
    text(market, 14, -111, 220, "ENCHANTING MATERIALS", 10, palette.muted)
    text(market, 256, -111, 90, "UNIT BUYOUT", 10, palette.muted, "RIGHT")
    text(market, 350, -111, 44, "AGE", 10, palette.muted, "RIGHT")
    for index, reagent in ipairs(config.reagents) do
        local id = reagent.id
        local y = -124 - (index - 1) * 18
        local shade = (index % 2) * 0.025
        panel(market, 12, y, 386, 17, {0.12 + shade, 0.135 + shade, 0.16 + shade})
        local icon = market:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 16, y - 2)
        icon:SetSize(14, 14)
        local color = index < 3 and {0.86, 0.87, 0.90} or index < 5 and {0.48, 0.82, 0.55} or {0.46, 0.67, 0.96}
        text(market, 38, y - 2, 212, reagent.name, 11, color)
        local row = {
            icon = icon,
            price = text(market, 244, y - 2, 102, "", 11, palette.price, "RIGHT"),
            age = text(market, 350, y - 2, 44, "", 10, palette.muted, "RIGHT"),
            loading = bar(market, 275, y - 13, 70),
        }
        row.retry = button(market, "!", 377, y - 1, 18, function() if not sniper.running then scanner:retry(id) end; self:render() end)
        row.retry:SetHeight(16)
        row.retry:SetBackdrop(nil)
        local dot = row.retry:CreateTexture(nil, "ARTWORK")
        dot:SetAllPoints()
        dot:SetTexture("Interface\\COMMON\\Indicator-Red")
        row.retry:SetScript("OnEnter", function(control)
            GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
            GameTooltip:SetText("Retry " .. reagent.name)
            GameTooltip:Show()
        end)
        row.retry:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.retry:Hide()
        self.rows[id] = row
    end
    text(market, 14, -233, 375, "MAXIMUM BUYOUT  /  REQUIRED LEVEL", 10, palette.muted)
    panel(market, 12, -249, 190, 75, {0.13, 0.18, 0.23})
    panel(market, 208, -249, 190, 75, {0.20, 0.17, 0.12})
    text(market, 20, -255, 175, "ARMOR", 11, {0.67, 0.76, 0.88})
    text(market, 216, -255, 175, "WEAPONS", 11, palette.gold)
    local groupX = { Armor = 20, Weapons = 216 }
    local groupRows = { Armor = 0, Weapons = 0 }
    for index, formula in ipairs(config.formulas) do
        local x = groupX[formula.group]
        local y = -271 - groupRows[formula.group] * 17
        groupRows[formula.group] = groupRows[formula.group] + 1
        text(market, x, y, 54, formula.level, 11, {0.73, 0.76, 0.81})
        self.values[index] = text(market, x + 55, y, 115, "", 12, palette.green, "RIGHT")
    end
    text(market, 14, -333, 45, "Buffer:", 11, {0.86, 0.87, 0.9})
    local input = CreateFrame("EditBox", nil, market, "InputBoxTemplate")
    input:SetSize(38, 22)
    input:SetPoint("TOPLEFT", 63, -328)
    input:SetAutoFocus(false)
    input:SetJustifyH("CENTER")
    input:SetText(tostring(db.buffer))
    self.margin = input
    text(market, 104, -333, 14, "%", 11, palette.muted)
    local function setBuffer(value)
        local valid = model.parseBuffer(value)
        if valid ~= nil and valid ~= db.buffer then
            db.buffer = valid
            if sniper.candidate then sniper:skip() end
        end
        input:SetText(tostring(db.buffer))
        self:render()
    end
    local function buffer(delta)
        input:ClearFocus()
        setBuffer(model.clamp(db.buffer + delta, 0, 50))
    end
    input:SetScript("OnEditFocusLost", function(control) setBuffer(control:GetText()) end)
    input:SetScript("OnEnterPressed", function(control) control:ClearFocus() end)
    input:SetScript("OnEscapePressed", function(control)
        control:SetText(tostring(db.buffer))
        control:ClearFocus()
    end)
    input:EnableMouseWheel(true)
    input:SetScript("OnMouseWheel", function(_, delta) buffer(delta > 0 and 1 or -1) end)
    local function scale(delta)
        db.scale = model.clamp(db.scale + delta, 0.65, 1.5)
        frame:SetScale(db.scale)
        self:render()
    end
    button(market, "-", 122, -328, 24, function() buffer(-5) end)
    button(market, "+", 150, -328, 24, function() buffer(5) end)
    self.zoom = text(market, 235, -333, 81, "", 11, palette.muted, "RIGHT")
    local zoomIcon = "Interface\\Common\\UI-Searchbox-Icon"
    button(market, "-", 322, -328, 35, function() scale(-0.1) end, zoomIcon)
    button(market, "+", 363, -328, 35, function() scale(0.1) end, zoomIcon)
    local version = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local footer = "v" .. (version and version(addonName, "Version") or "?") .. string.format("  |  %g%% AH fee", config.auctionFee * 100)
    for _, formula in ipairs(config.formulas) do
        if formula.provisional then
            footer = footer .. "  |  " .. formula.level .. " " .. formula.group:lower() .. ": unverified"
        end
    end
    text(market, 14, -354, 380, footer, 9, palette.muted)
    local widgets = {text = text, button = button, statusPanel = statusPanel, panel = panel}
    local tabs = {}
    local function page(offset)
        local view = CreateFrame("Frame", nil, frame)
        view:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -offset)
        view:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
        return view
    end
    self.nativeView = addon.SniperView.new(page(79), sniper, session, widgets, palette)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", self.nativeView.onMouseWheel)
    self.sessionView = addon.SessionView.new(page(79), session, sniper, widgets, palette)
    local pages = {
        {name = "Market", frame = market, height = 403},
        {name = "Sniper", frame = self.nativeView.frame, height = self.nativeView.height},
        {name = "Session", frame = self.sessionView.frame, height = 520},
    }
    self.nativeView.onResize = function(height)
        pages[2].height = height
        if self.nativeView.frame:IsShown() then frame:SetHeight(height) end
    end
    if addon.foreverForge.detect() then
        local export = page(30)
        self.exportView = addon.ExportView.new(export, scanner, db, widgets, palette, sniper)
        table.insert(pages, {name = "Export", frame = export, height = 432})
    end
    local function selectTab(selected)
        if input:HasFocus() then input:ClearFocus() end
        for index, entry in ipairs(pages) do
            if index == selected then entry.frame:Show() else entry.frame:Hide() end
            tabs[index]:SetFDEStyle(index == selected and "selected" or "normal")
        end
        frame:SetHeight(pages[selected].height)
        self:render()
    end
    for index, entry in ipairs(pages) do
        local selected = index
        tabs[index] = button(frame, entry.name, 14 + (index - 1) * 97, -48, 91, function() selectTab(selected) end)
    end
    self.nativeView.openSession = function()
        self.sessionView.index, self.sessionView.page = 1, 1
        selectTab(3)
    end
    selectTab(1)
    return self
end

function UI:log()
    local messages = self.scanner:getMessages()
    for index = #messages, 1, -1 do
        print("Forever DE: " .. messages[index])
    end
end

function UI:renderRow(reagent, now, clock)
    local scanner = self.scanner
    local id = reagent.id
    local row = self.rows[id]
    local state = scanner:getReagentState(id, now, clock)
    local price, age = state.price, state.age
    local phase, failed, loading = state.phase, state.failed, state.loading
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
    row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    row.loading:Hide()
    row.retry:Hide()
    row.age:SetText(age and ((state.partial and "~" or "") .. age .. "s") or "")
    row.age:SetTextColor(unpack(age and age > model.maxAge(self.db) and palette.orange or palette.muted))
    if failed then
        row.price:SetText(price and model.money(price) or (phase == "empty" and "No buyouts" or "Failed"))
        row.price:SetTextColor(unpack(palette.red))
        row.age:SetText("")
        row.retry:Show()
        row.retry:SetEnabled(not self.sniper.running)
    elseif price then
        row.price:SetText(model.money(price))
        row.price:SetTextColor(unpack((age > model.maxAge(self.db) or state.partial) and palette.orange or palette.price))
    else
        row.price:SetText(loading and "Loading" or "Not scanned")
        row.price:SetTextColor(unpack(palette.muted))
    end
    if loading and not failed then
        row.loading:Show()
        row.loading:SetValue(state.progress
            or (0.1 + 0.15 * (1 + math.sin(clock * 5))))
    end
end

function UI:render()
    if not self.frame:IsShown() then
        return
    end
    for _, view in ipairs({self.nativeView, self.sessionView, self.exportView}) do
        if view.frame:IsShown() then view:render(); return end
    end
    local scanner = self.scanner
    local now, clock = time(), GetTime()
    local status, active, done, count = scanner:getStatus()
    self.progress:SetValue(done / count)
    if active then self.progress:Show() else self.progress:Hide() end
    self.marketStart:SetEnabled(not self.sniper.running)
    self.marketStop:SetEnabled(not self.sniper.running)
    self.marketStart:SetAlpha(self.sniper.running and 0.45 or 1)
    self.marketStop:SetAlpha(self.sniper.running and 0.45 or 1)
    self.status:SetText(active and (done .. "/" .. count .. "  |  " .. status) or self.sniper.running and "Sniper active — automatic price refresh enabled" or status)
    if not self.margin:HasFocus() then
        self.margin:SetText(tostring(self.db.buffer))
    end
    self.zoom:SetText(string.format("Zoom: %d%%", math.floor(self.db.scale * 100 + 0.5)))
    for _, reagent in ipairs(config.reagents) do self:renderRow(reagent, now, clock) end
    for index, formula in ipairs(config.formulas) do
        local value, state = scanner:getThreshold(formula, now)
        local caption = state == "failed" and "Retry reagent" or state == "stale" and "Stale"
            or active and ("Loading" .. string.rep(".", math.floor(clock * 2) % 4)) or "Not scanned"
        self.values[index]:SetText(value and ((state == "partial" and "~" or "") .. model.money(value)) or caption)
        self.values[index]:SetTextColor(unpack(value and (state == "partial" and palette.orange or palette.green) or palette.muted))
    end
end
