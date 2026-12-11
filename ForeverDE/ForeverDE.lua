local addonName, addon = ...
local scanner, ui
local events = CreateFrame("Frame")
local eventNames = {
    "ADDON_LOADED",
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "COMMODITY_SEARCH_RESULTS_UPDATED",
    "COMMODITY_SEARCH_RESULTS_ADDED",
    "ITEM_SEARCH_RESULTS_UPDATED",
    "ITEM_SEARCH_RESULTS_ADDED",
}

for _, event in ipairs(eventNames) do events:RegisterEvent(event) end

events:SetScript("OnEvent", function(_, event, argument)
    if event == "ADDON_LOADED" then
        if argument ~= addonName then
            return
        end
        ForeverDEDB = addon.model.initialize(ForeverDEDB)
        scanner = addon.Scanner.new(ForeverDEDB)
        ui = addon.UI.new(scanner, ForeverDEDB, addonName)
        ui:render()
        events:UnregisterEvent("ADDON_LOADED")
        C_Timer.NewTicker(addon.config.tickInterval, function()
            scanner:tick()
            ui:render()
        end)
        return
    end
    if not scanner then
        return
    end
    if event == "AUCTION_HOUSE_SHOW" then
        scanner:setAuctionOpen(true)
        ui.frame:Show()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        scanner:setAuctionOpen(false)
    else
        local kind = event:find("COMMODITY", 1, true) and "commodity" or "item"
        scanner:receive(kind, argument)
    end
    ui:render()
end)

SLASH_FOREVERDE1 = "/fde"
SlashCmdList.FOREVERDE = function(message)
    if not scanner then
        return
    end
    local command = message:match("^%s*(%S+)")
    if command == "start" then
        ui.frame:Show()
        scanner:start()
    elseif command == "stop" then
        scanner:stop()
    elseif command == "debug" then
        ui:log()
    elseif ui.frame:IsShown() then
        ui.frame:Hide()
    else
        ui.frame:Show()
    end
    ui:render()
end
