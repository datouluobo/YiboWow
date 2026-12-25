local _, Addon = ...

-- Loaded first by YiboTransmog_Forever.toc. Declares the Forever target identity,
-- its save name and the capability table (多版本幻化规则与分层设计.md §6).
-- Shared code reads this table only; it never checks product IDs itself.
-- Values: true = present, false = absent, "unverified" = not yet confirmed
-- (treated as absent until a probe confirms it).
-- DungeonsForever 2.2.80 binds both cards and list buttons under a
-- ScrollFrame. Follow its content explicitly, including anonymous rows.
local function VisitLoot(frame, update, retry)
    if (frame.IsForbidden and frame:IsForbidden()) or not frame:IsVisible() then return end
    if frame.icon and (frame.__it or frame.GetObjectType and frame:GetObjectType() == "Button") then
        local id = type(frame.__it) == "table" and tonumber(frame.__it[1]) or nil
        update(frame, id, retry)
        if id then return end
    end
    local content = frame.GetScrollChild and frame:GetScrollChild()
    if content then VisitLoot(content, update, retry) end
    if frame.GetChildren and (not frame.GetNumChildren or frame:GetNumChildren() > 0) then
        for _, child in ipairs({ frame:GetChildren() }) do
            if child ~= content then VisitLoot(child, update, retry) end
        end
    end
end

local Target = {
    id = "Forever",
    wrongClientText = "BOOT.WRONG_CLIENT",
    -- Manifest Interface (must equal `## Interface` of YiboTransmog_Forever.toc).
    -- Per Docs/多版本目标与发行标识规范.md §2.1 the Interface number is a
    -- compatibility declaration, not the runtime identity; the runtime gate is
    -- WOW_PROJECT_ID == WOW_PROJECT_CAMELOT (see Target:IsClient).
    interface = 16001,
    savedVariable = "YiboTransmogForeverDB",
    -- Item hint hooks (Common/ItemHooks.lua): the data processor where the
    -- client has it, plus OnTooltipSetItem on the named tooltips; Hints
    -- dedupes per tooltip render.
    itemHooks = { dataProcessor = true, scriptHooks = true,
        iconEvents = { "AUCTION_ITEM_LIST_UPDATE", "EJ_LOOT_DATA_RECIEVED" },
        iconRoots = { "AuctionFrame", "TradeSkillFrame", "DungeonsForever_MainFrame" },
        dynamicRoot = "DungeonsForever_MainFrame",
        visitRows = VisitLoot,
        rowItem = function(row)
            if not row.icon or type(row.__it) ~= "table" then return end
            local id = tonumber(row.__it[1])
            if not id or id <= 0 then return end
            local info = C_Item and C_Item.GetItemInfo or GetItemInfo
            if info then
                local ok, _, link = pcall(info, id)
                if ok and type(link) == "string" and link:find("item:", 1, true) then return link end
            end
            return id
        end },
    capabilities = {
        totals = false,                 -- native totals inflated (T0), never shown
        uncollectedList = false,        -- native UI hides uncollected
        sets = false,                   -- one hidden set only (T0)
        setVariants = false,
        illusions = "unverified",
        achievements = false,
        sourceDrops = "unverified",     -- T5 deferred
        unlockOnLoot = true,            -- grey/white loot unlocks immediately (T2)
        conditionalCollect = "unverified",
        ownArmorOnly = false,
        questChoicesAllUnlock = true,   -- T3
        anyArmorCollectable = true,     -- official + T3/T6
    },
}
Addon.Target = Target

function Target:IsClient()
    return type(WOW_PROJECT_CAMELOT) == "number" and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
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
