local _, addon = ...
local config, model = addon.config, addon.model
local UI = {}
UI.__index = UI
addon.UI = UI

local palette = {
    gold = {0.91, 0.76, 0.43},
    muted = {0.57, 0.61, 0.68},
    green = {0.48, 0.86, 0.61},
    red = {1, 0.35, 0.35},
    orange = {1, 0.55, 0.3},
    price = {0.94, 0.83, 0.57},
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

local function button(parent, caption, x, y, width, callback)
    local control = CreateFrame("Button", nil, parent, "BackdropTemplate")
    control:SetSize(width, 22)
    control:SetPoint("TOPLEFT", x, y)
    control:SetBackdrop({bgFile = white, edgeFile = white, edgeSize = 1})
    control:SetBackdropColor(0.13, 0.15, 0.19, 1)
    control:SetBackdropBorderColor(0.36, 0.32, 0.25, 1)
    local label = control:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("CENTER")
    label:SetText(caption)
    label:SetTextColor(unpack(palette.gold))
    control:SetScript("OnEnter", function(self) self:SetBackdropColor(0.25, 0.22, 0.16, 1) end)
    control:SetScript("OnLeave", function(self) self:SetBackdropColor(0.13, 0.15, 0.19, 1) end)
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

function UI.new(scanner, db, addonName)
    local self = setmetatable({scanner = scanner, db = db, rows = {}, values = {}}, UI)
    local frame = CreateFrame("Frame", "ForeverDEPanel", UIParent, "BackdropTemplate")
    self.frame = frame
    frame:SetSize(410, 358)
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
    frame:SetBackdropColor(0.055, 0.063, 0.078, 0.99)
    frame:SetBackdropBorderColor(0.65, 0.49, 0.24, 1)
    frame:SetScale(db.scale)
    if type(db.position) == "table" and type(db.position[1]) == "string" and type(db.position[2]) == "string"
        and type(db.position[3]) == "number" and type(db.position[4]) == "number" then
        frame:ClearAllPoints()
        frame:SetPoint(db.position[1], UIParent, db.position[2], db.position[3], db.position[4])
    end
    text(frame, 13, -11, 330, "Forever DE", 18, palette.gold)
    text(frame, 14, -32, 320, "DISENCHANTING MARKET INTELLIGENCE", 9, palette.muted)
    button(frame, "X", 374, -10, 23, function() frame:Hide() end)
    panel(frame, 12, -49, 386, 22, {0.10, 0.17, 0.14})
    self.status = text(frame, 19, -55, 372, "", 10, palette.green)
    self.progress = bar(frame, 12, -72, 386)
    text(frame, 14, -79, 220, "ENCHANTING MATERIALS", 10, palette.muted)
    text(frame, 256, -79, 90, "UNIT BUYOUT", 10, palette.muted, "RIGHT")
    text(frame, 350, -79, 44, "AGE", 10, palette.muted, "RIGHT")
    for index, reagent in ipairs(config.reagents) do
        local id = reagent.id
        local y = -94 - (index - 1) * 21
        local shade = (index % 2) * 0.025
        panel(frame, 12, y, 386, 20, {0.09 + shade, 0.10 + shade, 0.13 + shade})
        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 16, y - 2)
        icon:SetSize(16, 16)
        local color = index < 3 and {0.86, 0.87, 0.90} or index < 5 and {0.48, 0.82, 0.55} or {0.46, 0.67, 0.96}
        text(frame, 38, y - 4, 212, reagent.name, 11, color)
        local row = {
            icon = icon,
            price = text(frame, 244, y - 4, 102, "", 11, palette.price, "RIGHT"),
            age = text(frame, 350, y - 4, 44, "", 10, palette.muted, "RIGHT"),
            loading = bar(frame, 275, y - 15, 70),
        }
        row.retry = button(frame, "!", 377, y - 1, 18, function() scanner:retry(id); self:render() end)
        row.retry:SetHeight(18)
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
    text(frame, 14, -225, 375, "MAXIMUM BUYOUT  /  REQUIRED LEVEL", 10, palette.muted)
    panel(frame, 12, -241, 190, 75, {0.10, 0.13, 0.17})
    panel(frame, 208, -241, 190, 75, {0.16, 0.13, 0.09})
    text(frame, 20, -247, 175, "ARMOR", 11, {0.67, 0.76, 0.88})
    text(frame, 216, -247, 175, "WEAPONS", 11, palette.gold)
    local groupX = { Armor = 20, Weapons = 216 }
    local groupRows = { Armor = 0, Weapons = 0 }
    for index, formula in ipairs(config.formulas) do
        local x = groupX[formula.group]
        local y = -263 - groupRows[formula.group] * 17
        groupRows[formula.group] = groupRows[formula.group] + 1
        text(frame, x, y, 54, formula.level, 11, {0.73, 0.76, 0.81})
        self.values[index] = text(frame, x + 55, y, 115, "", 12, palette.green, "RIGHT")
    end
    self.margin = text(frame, 14, -325, 106, "", 11, {0.86, 0.87, 0.9})
    local function buffer(delta)
        db.buffer = model.clamp(db.buffer + delta, 0, 50)
        self:render()
    end
    local function scale(delta)
        db.scale = model.clamp(db.scale + delta, 0.65, 1.5)
        frame:SetScale(db.scale)
    end
    button(frame, "-", 112, -320, 24, function() buffer(-5) end)
    button(frame, "+", 140, -320, 24, function() buffer(5) end)
    button(frame, "Start", 174, -320, 58, function() scanner:start(); self:render() end)
    button(frame, "Stop", 236, -320, 50, function() scanner:stop(); self:render() end)
    button(frame, "Log", 290, -320, 44, function() self:log() end)
    button(frame, "A-", 338, -320, 28, function() scale(-0.1) end)
    button(frame, "A+", 370, -320, 28, function() scale(0.1) end)
    local version = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local footer = "v" .. (version and version(addonName, "Version") or "?") .. string.format("  |  %g%% AH fee", config.auctionFee * 100)
    for _, formula in ipairs(config.formulas) do
        if formula.provisional then
            footer = footer .. "  |  " .. formula.level .. " " .. formula.group:lower() .. ": unverified"
        end
    end
    text(frame, 14, -346, 380, footer, 9, palette.muted)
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
    row.age:SetTextColor(unpack(age and age > config.maxAge and palette.orange or palette.muted))
    if failed then
        row.price:SetText(price and model.money(price) or (phase == "empty" and "No buyouts" or "Failed"))
        row.price:SetTextColor(unpack(palette.red))
        row.age:SetText("")
        row.retry:Show()
    elseif price then
        row.price:SetText(model.money(price))
        row.price:SetTextColor(unpack((age > config.maxAge or state.partial) and palette.orange or palette.price))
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
    local scanner = self.scanner
    local now, clock = time(), GetTime()
    local status, active, done, count = scanner:getStatus()
    self.progress:SetValue(done / count)
    if active then self.progress:Show() else self.progress:Hide() end
    self.status:SetText(active and (done .. "/" .. count .. "  |  " .. status) or status)
    self.margin:SetText("Buffer: " .. self.db.buffer .. "%")
    for _, reagent in ipairs(config.reagents) do self:renderRow(reagent, now, clock) end
    for index, formula in ipairs(config.formulas) do
        local value, state = scanner:getThreshold(formula, now)
        local caption = state == "failed" and "Retry reagent" or state == "stale" and "Stale"
            or active and ("Loading" .. string.rep(".", math.floor(clock * 2) % 4)) or "Not scanned"
        self.values[index]:SetText(value and ((state == "partial" and "~" or "") .. model.money(value)) or caption)
        self.values[index]:SetTextColor(unpack(value and (state == "partial" and palette.orange or palette.green) or palette.muted))
    end
end
