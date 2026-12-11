local addonName, addon = ...
local scanner, ui, sniper, session
local auctionOpen = false
local events = CreateFrame("Frame")
local eventNames = {
    "ADDON_LOADED",
    "PLAYER_LOGOUT",
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "COMMODITY_SEARCH_RESULTS_UPDATED",
    "COMMODITY_SEARCH_RESULTS_ADDED",
    "ITEM_SEARCH_RESULTS_UPDATED",
    "ITEM_SEARCH_RESULTS_ADDED",
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "AUCTION_HOUSE_PURCHASE_COMPLETED",
}

for _, event in ipairs(eventNames) do events:RegisterEvent(event) end

events:SetScript("OnEvent", function(_, event, argument)
    if event == "ADDON_LOADED" then
        if argument ~= addonName then
            return
        end
        ForeverDEDB = addon.model.initialize(ForeverDEDB)
        scanner = addon.Scanner.new(ForeverDEDB)
        session = addon.Session.new(ForeverDEDB)
        sniper = addon.Sniper.new(scanner, session)
        ui = addon.UI.new(scanner, ForeverDEDB, addonName, sniper, session)
        ui.frame:Hide()
        ui:render()
        events:UnregisterEvent("ADDON_LOADED")
        C_Timer.NewTicker(addon.config.tickInterval, function()
            if addon.foreverForge.busy() then
                if select(2, scanner:getStatus()) then
                    scanner:stop("ForeverForge busy — scan stopped")
                end
            else
                if not sniper.running then scanner:tick() end
            end
            local ok, err = pcall(sniper.tick, sniper)
            if not ok then sniper:stop("Search error: " .. tostring(err)) end
            ui:render()
        end)
        return
    end
    if not scanner then
        return
    end
    if event == "PLAYER_LOGOUT" then
        sniper:stop("Logged out")
        return
    elseif event == "AUCTION_HOUSE_SHOW" then
        auctionOpen = true
        scanner:setAuctionOpen(true)
        ui.frame:Show()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        auctionOpen = false
        scanner:setAuctionOpen(false)
        sniper:stop("AH closed")
        ui.frame:Hide()
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        sniper:confirm(argument)
    else
        local kind = event:find("COMMODITY", 1, true) and "commodity" or "item"
        if not addon.foreverForge.busy() then
            if sniper.running and not sniper.refreshing then
                local ok, err = pcall(sniper.receive, sniper, event, argument)
                if not ok then sniper:stop("Result error: " .. tostring(err)) end
            elseif not event:find("BROWSE_RESULTS", 1, true) then
                scanner:receive(kind, argument)
            end
        end
    end
    ui:render()
end)

SLASH_FOREVERDE1 = "/fde"
SlashCmdList.FOREVERDE = function(message)
    if not scanner then
        return
    end
    local command = message:match("^%s*(%S+)")
    if not auctionOpen and command ~= "debug" and command ~= "stop" then
        return
    end
    if command == "start" then
        ui.frame:Show()
        if not sniper.running then scanner:start() end
    elseif command == "stop" then
        if sniper.running then sniper:stop() else scanner:stop() end
    elseif command == "debug" then
        ui:log()
    elseif ui.frame:IsShown() then
        ui.frame:Hide()
    else
        ui.frame:Show()
    end
    ui:render()
end
