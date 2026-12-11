local _, addon = ...

addon.config = {
    auctionFee = 0.05,
    maxAge = 90,
    queryInterval = 3,
    queryTimeout = 15,
    timeoutBackoff = 5,
    tickInterval = 0.25,
    sniperQueryInterval = 0.75,
    reagents = {
        { id = 11176, name = "Dream Dust" },
        { id = 16204, name = "Illusion Dust" },
        { id = 16202, name = "Lesser Eternal Essence" },
        { id = 16203, name = "Greater Eternal Essence" },
        { id = 14343, name = "Small Brilliant Shard" },
        { id = 14344, name = "Large Brilliant Shard" },
    },
    formulas = {
        { group = "Armor", level = "46–50", yields = { [11176] = 3, [16203] = 0.23 * 2 * 0.33, [14343] = 0.02 } },
        { group = "Armor", level = "51–55", yields = { [16204] = 1.5, [16203] = 0.4, [14344] = 0.05 } },
        { group = "Armor", level = "56–60", provisional = true, yields = { [16204] = 3, [16203] = 0.5, [14344] = 0.05 } },
        { group = "Weapons", level = "46–50", yields = { [16202] = 1.5, [11176] = 0.8, [14343] = 0.05 } },
        { group = "Weapons", level = "51–55", yields = { [16203] = 1.5, [16204] = 0.4, [14344] = 0.05 } },
        { group = "Weapons", level = "56–60", yields = { [16203] = 1.875, [16204] = 0.8, [14344] = 0.05 } },
    },
}
