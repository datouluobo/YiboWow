local _, Addon = ...

local Target = {
    id = "Retail",
    interfaces = { 120107, 120200 },
    savedVariable = "YiboTransmogRetailDB",
    -- Retail tooltips are data driven: one Item post-call covers every frame.
    itemHooks = { dataProcessor = true,
        iconEvents = { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "EJ_LOOT_DATA_RECIEVED", "BANK_TAB_SETTINGS_UPDATED" },
        iconRoots = { "AuctionHouseFrame", "ProfessionsFrame", "ProfessionsCustomerOrdersFrame",
            "ItemUpgradeFrame", "WeeklyRewardsFrame", "ItemInteractionFrame" } },
    wrongClientText = "BOOT.WRONG_CLIENT_RETAIL",
    explicitSourceState = true,
    characterUsableFlag = true,
    requireAccountUsage = true,
}
Addon.Target = Target

function Target:IsClient()
    return type(WOW_PROJECT_MAINLINE) == "number" and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
end

function Target:GetProjectID()
    return type(WOW_PROJECT_ID) == "number" and WOW_PROJECT_ID or nil
end

function Target:GetCapabilityState(capability)
    return capability == "conditionalCollect" and "present" or "unknown"
end

function Target:Output(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(text) end
end
