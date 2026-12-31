local Addon, Core = _G.YiboReputation, _G.YiboCore
local Rewards = {}
Addon.MountRewards = Rewards
local SERVICE, MOUNTS = "reputation.threshold", "mounts.reputation"

local function read(request)
    if type(request) ~= "table" or request.factionID ~= 72 or request.standing ~= "EXALTED" then return end
    local id = Core.Characters:GetCurrentID()
    if not id or request.characterID ~= id or Addon.Store:RowState(id, 72) ~= "observed" then return end
    local snapshot = Addon.Store.db.characters[id]
    local row = snapshot and snapshot.factions[72]
    local display = Addon.ReputationDisplay
    if not row or row.isAccountWide ~= false or not row.observedAt or not display:OrdinaryRank(row) then return end
    local remaining = display:GetExaltedRemaining(row)
    if remaining == 0 and row.reaction ~= 8 then return end
    return { value = row.value, remaining = remaining, observedAt = row.observedAt }
end

function Rewards:Initialize()
    local contracts = Core.Contracts
    if self.contracts or not (Core:HasCapability("business-services", 1) and Core:HasCapability("events", 1)
        and contracts and contracts.Register and contracts.Resolve and contracts.Call and contracts.NotifyChanged
        and Core.Events and Core.Events.Register) then return end
    self.contracts = contracts
    self.ref = contracts:Register(Addon.NAME, { kind = "service", name = SERVICE, providerID = Addon.NAME .. ":threshold",
        version = { major = 1, minor = 0 }, methods = { Read = read } })
    for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
        Core.Events:Register(event, self, function(_, descriptor)
            if descriptor.name == MOUNTS and descriptor.version.major == 1 then Core.AccountView:NotifyPageChanged(Addon.PAGE_ID) end
        end)
    end
end

function Rewards:NotifyChanged()
    if self.ref then self.contracts:NotifyChanged(Addon.NAME, self.ref, { factionID = 72 }) end
end

-- Only consume unused space at the end of a leaf's faction-name column.
-- Character hit targets, group toggles and the watch star keep their actions.
function Rewards:Bind(row, node, width, preview)
    if row.reward then row.reward:Hide() end
    if not self.contracts or preview or node.kind ~= "faction" or node.factionID ~= 72 or #node.children > 0 then return 0 end
    local service = self.contracts:Resolve(MOUNTS, { major = 1 })
    if not service then return 0 end
    local reward = self.contracts:Call(Addon.NAME, service, "Lookup", { factionID = node.factionID })
    local states = { collected = "OWNED", uncollected = "MISSING", unknown = "UNKNOWN" }
    if type(reward) ~= "table" or not states[reward.state] or type(reward.name) ~= "string"
        or type(reward.mountID) ~= "number" or reward.standing ~= "EXALTED" then return 0 end
    local button = row.reward or Core.UITheme:CreateButton(row, 58, Addon:T("REWARD.MOUNT"), "secondary")
    row.reward = button
    button:SetHeight(20)
    button:ClearAllPoints()
    button:SetPoint("LEFT", row, "LEFT", width - 62, 0)
    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(reward.name .. "  #" .. reward.mountID)
        GameTooltip:AddLine(Addon:T("REWARD." .. states[reward.state]), 1, 1, 1)
        GameTooltip:AddLine(Addon.Display:Standing(8), 1, 1, 1)
        if not reward.verified then GameTooltip:AddLine(Addon:T("REWARD.PENDING"), 1, 0.8, 0.5) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip:IsOwned(button) then GameTooltip:Hide() end end)
    button:SetScript("OnClick", function()
        self.contracts:Call(Addon.NAME, service, "Open", { factionID = node.factionID, mountID = reward.mountID })
    end)
    button:Show()
    return 64
end
