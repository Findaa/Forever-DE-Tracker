local _, addon = ...
local auction = {}
addon.auction = auction

function auction.ready()
    return C_AuctionHouse.IsThrottledMessageSystemReady()
end

function auction.query(id)
    local key = C_AuctionHouse.MakeItemKey(id)
    C_AuctionHouse.SendSearchQuery(key, {
        { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false },
    }, false, 0, 0)
end

function auction.results(kind, argument)
    local low, count, full
    if kind == "commodity" then
        local id = argument
        count = C_AuctionHouse.GetNumCommoditySearchResults(id)
        for index = 1, count do
            local result = C_AuctionHouse.GetCommoditySearchResultInfo(id, index)
            if result and result.unitPrice and result.unitPrice > 0 then
                low = math.min(low or result.unitPrice, result.unitPrice)
            end
        end
        full = low ~= nil or C_AuctionHouse.HasFullCommoditySearchResults(id)
    else
        count = C_AuctionHouse.GetNumItemSearchResults(argument)
        for index = 1, count do
            local result = C_AuctionHouse.GetItemSearchResultInfo(argument, index)
            if result and result.buyoutAmount and result.buyoutAmount > 0 then
                local unit = result.buyoutAmount / math.max(1, result.quantity or 1)
                low = math.min(low or unit, unit)
            end
        end
        full = low ~= nil or C_AuctionHouse.HasFullItemSearchResults(argument)
    end
    return low, count, full
end
