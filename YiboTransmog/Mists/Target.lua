local _, Addon = ...

local Target = {
    id = "Mists",
    wrongClientText = "BOOT.WRONG_CLIENT_MISTS",
    -- Manifest Interface (must equal `## Interface` of YiboTransmog_Mists.toc).
    -- Per Docs/多版本目标与发行标识规范.md §2.1 the Interface number is a
    -- compatibility declaration, not the runtime identity; the runtime gate is
    -- WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC (see Target:IsClient).
    interface = 50504,
    savedVariable = "YiboTransmogMistsDB",
    -- Old tooltip architecture (no structured tooltip API found by the
    -- probe): OnTooltipSetItem on the named tooltips. The data processor is
    -- installed only if a later client exposes it.
    itemHooks = { dataProcessor = true, scriptHooks = true,
        iconEvents = { "AUCTION_ITEM_LIST_UPDATE", "EJ_LOOT_DATA_RECIEVED" },
        iconRoots = { "AuctionFrame", "TradeSkillFrame" } },
    explicitSourceState = true,
    characterUsableFlag = true,
    capabilities = {
        totals = false,                 -- native counts use the current class
        uncollectedList = true,
        sets = true,
        setVariants = true,
        illusions = "unverified",
        achievements = false,
        sourceDrops = "unverified",
        unlockOnLoot = false,
        conditionalCollect = true,
        ownArmorOnly = true,
        questChoicesAllUnlock = false,
        anyArmorCollectable = false,
    },
}
Addon.Target = Target

function Target:IsClient()
    return type(WOW_PROJECT_MISTS_CLASSIC) == "number" and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC
end

-- Runtime product ID recorded in the save scope (nil when unreadable).
function Target:GetProjectID()
    return type(WOW_PROJECT_ID) == "number" and WOW_PROJECT_ID or nil
end

-- Chat output used by Namespace:Print; also works before Core is ready.
function Target:Output(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(text) end
end

function Target:Has(capability)
    return self.capabilities[capability] == true
end

-- "present" / "absent" / "unverified" / "unknown" (not declared).
function Target:GetCapabilityState(capability)
    local value = self.capabilities[capability]
    if value == true then return "present" elseif value == false then return "absent"
    elseif value == "unverified" then return "unverified" end
    return "unknown"
end

function Target:GetCapabilities()
    local copy = {}
    for key, value in pairs(self.capabilities) do copy[key] = value end
    return copy
end
