local _, addon = ...
local View = {}
View.__index = View
addon.ExportView = View

function View.new(parent, scanner, db, widgets, palette, nativeSniper)
    local self = setmetatable({}, View)
    self.frame = parent
    self.scanner = scanner
    self.db = db
    self.palette = palette
    local text, button = widgets.text, widgets.button
    text(parent, 14, -49, 380, "FOREVERFORGE SNIPE FILL", 10, palette.gold)
    text(parent, 14, -68, 380, "Preview only. Stop both scanners, then create targets.", 10, palette.muted)
    self.rows = {}
    for index, formula in ipairs(addon.config.formulas) do
        local y = -94 - (index - 1) * 24
        text(parent, 18, y, 210, formula.group .. " " .. formula.level, 11, palette.muted)
        self.rows[index] = text(parent, 226, y, 165, "", 11, palette.price, "RIGHT")
    end
    text(parent, 18, -244, 205, "Budget per target (gold)", 11, palette.muted)
    local budget = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    budget:SetSize(85, 23)
    budget:SetPoint("TOPLEFT", 270, -238)
    budget:SetAutoFocus(false)
    budget:SetNumeric(true)
    budget:SetMaxLetters(5)
    budget:SetText(tostring(tonumber(db.sniperBudget) or 50))
    budget:SetScript("OnEnterPressed", function(control) control:ClearFocus() end)
    budget:SetScript("OnEscapePressed", function(control) control:ClearFocus() end)
    local experimental = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    experimental:SetSize(24, 24)
    experimental:SetPoint("TOPLEFT", 13, -265)
    experimental:SetChecked(db.sniperExperimental == true)
    text(parent, 42, -271, 350, "Include experimental 56–60 armor", 11, palette.orange)
    self.experimental = experimental
    self.budget = budget
    self.total = text(parent, 207, -300, 184, "", 10, palette.muted, "RIGHT")
    self.counts = text(parent, 14, -322, 380, "", 10, palette.muted)
    self.status = text(parent, 14, -341, 380, "No rules are created until you click the button. Existing manual rules are preserved.", 10, palette.muted)
    self.status:SetHeight(35)
    self.status:SetWordWrap(true)
    button(parent, "Create / update targets", 14, -294, 180, function()
        if nativeSniper and (nativeSniper.running or db.nativePending) then
            self.status:SetText("Stop native Sniper and resolve pending purchases first")
            self.status:SetTextColor(unpack(palette.red))
            return
        end
        local value = tonumber(budget:GetText())
        local count, message = addon.foreverForge.sync(scanner, value, experimental:GetChecked())
        if count then
            db.sniperBudget = value
            db.sniperExperimental = experimental:GetChecked() and true or false
        end
        self.status:SetText(message)
        self.status:SetTextColor(unpack(count and palette.green or palette.red))
    end, nil, "selected")
    text(parent, 14, -380, 380, "Find saved rules in ForeverForge Auction > Sniper > Targets.", 10, palette.muted)
    return self
end

function View:render()
    local count = 0
    for _, formula in ipairs(addon.config.formulas) do
        if not formula.provisional or self.experimental:GetChecked() then
            count = count + 1
        end
    end
    local managed, total, limit = addon.foreverForge.targetCounts()
    self.counts:SetText(managed and string.format("Selected: %d | Saved by Forever DE: %d | Slots: %d/%d", count, managed, total, limit) or "Cannot read ForeverForge target list")
    local budget = tonumber(self.budget:GetText()) or 0
    self.total:SetText(string.format("Total caps: %g gold", count * budget))
    for index, formula in ipairs(addon.config.formulas) do
        local value, state = self.scanner:getThreshold(formula, time())
        local enabled = not formula.provisional or self.experimental:GetChecked()
        local ready = enabled and state == "ready" and value
        local labels = {missing = "Scan reagents first", stale = "Refresh prices", failed = "Retry reagent", partial = "Incomplete prices"}
        self.rows[index]:SetText(not enabled and "Excluded" or ready and addon.model.money(value) or labels[state] or state)
        self.rows[index]:SetTextColor(unpack(not enabled and self.palette.muted or ready and self.palette.price or self.palette.orange))
    end
end
