local _, NS = ...
local Guide, Core = NS.Guide, _G.YiboCore
local SERVICE, THRESHOLD = "mounts.reputation", "reputation.threshold"

local function sample(row)
    if not row or row.id ~= 6 then return end
    for _, source in ipairs(row.paths) do
        local rep = source.requirements and source.requirements.reputation
        if source.type == "reputation_vendor" and rep and rep.factionID == 72 and rep.standing == "EXALTED" then return rep end
    end
end

function Guide:Standing(row)
    local rep = sample(row)
    if not rep or not self.contracts then return end
    local service = self.contracts:Resolve(THRESHOLD, { major = 1 })
    local id = Core.Characters:GetCurrentID()
    if not service or not id then return end
    local result = self.contracts:Call(NS.NAME, service, "Read", {
        characterID = id, factionID = rep.factionID, standing = rep.standing,
    })
    if type(result) == "table" and type(result.value) == "number" and type(result.observedAt) == "number"
        and type(result.remaining) == "number" and result.remaining >= 0 then
        return string.format(NS:L("GUIDE_STANDING"), result.value, result.remaining)
    end
end

function Guide:Open(id)
    if InCombatLockdown and InCombatLockdown() then return false end
    if Core.Entry.GetEntryAvailability and not Core.Entry:GetEntryAvailability(NS.NAME) then return false end
    self.snapshot = nil
    local snapshot = self:Snapshot()
    local row, previous = snapshot.byID[id], self.focus
    self.tab, self.detail, self.focus, self.locate, self.drilled = "book", nil, nil, nil, false
    if not row then self:Reset() else
        local found = false
        for _, match in ipairs(NS.CatalogStats:Filter(snapshot, self.filter)) do
            if match == row then found = true; break end
        end
        if not found then
            local saved = { filter = self.filter, offset = self.offsets.book, focus = previous }
            self:Reset()
            self.saved = saved
        end
        self.locate = id
    end
    return Core.AccountView:Toggle(self.id) ~= false
end

local function lookup(request)
    if type(request) ~= "table" or request.factionID ~= 72 then return end
    local row = Guide:Snapshot().byID[6]
    local rep = sample(row)
    if not rep then return end
    return { mountID = row.id, name = row.name, standing = rep.standing, state = row.state,
        verified = row.record.status == "verified" }
end

local function open(request)
    local match = lookup(request)
    if match and request.mountID == match.mountID then return Guide:Open(match.mountID) end
end

-- Never use a list index, the last tooltip, or a localized name as selection.
local function selection(journal)
    local id = journal.selectedMountID
    if issecretvalue and issecretvalue(id) or type(id) ~= "number" then return end
    local row = Guide:Snapshot().byID[id]
    if not row or not row.spell or NS.CollectionState:GetJournalSpellID(id) ~= row.spell then return end
    return id
end

function Guide:AttachJournal()
    local journal = _G.MountJournal
    if self.journalButton or not journal or not journal.GetParent or not journal.HookScript
        or InCombatLockdown and InCombatLockdown() then return end
    local button = Core.UITheme:CreateButton(journal, 134, NS:L("SETTINGS_TITLE"))
    -- Outside the native surface. No native anchors or tooltip hooks change.
    button:SetPoint("TOPLEFT", journal, "TOPRIGHT", 6, -44)
    button:SetScript("OnClick", function() self:Open(NS:SafeCall(selection, journal)) end)
    button:HookScript("OnEnter", function()
        local id = NS:SafeCall(selection, journal)
        local row = id and self:Snapshot().byID[id]
        if not GameTooltip or not row then return end
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(row.name)
        local settings = NS:GetSettings().collectionStatus
        if row.state == "collected" and settings.showCollected or row.state == "uncollected" and settings.showUncollected
            or row.state == "unknown" and (settings.showCollected or settings.showUncollected) then
            GameTooltip:AddLine(self:Label("states", row.state), 1, 1, 1, true)
        end
        if settings.showSource then
            for _, line in ipairs(row.tip) do GameTooltip:AddLine(line, 1, 1, 1, true) end
            local standing = self:Standing(row)
            if standing then GameTooltip:AddLine(standing, 1, 1, 1, true) end
        end
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end end)
    self.journalButton = button
end

function Guide:InitializeLinks()
    if self.listener then return end
    NS.CollectionState:Initialize()
    self.listener = CreateFrame("Frame")
    local function attach(frame)
        pcall(self.AttachJournal, self)
        if self.journalButton then frame:UnregisterEvent("ADDON_LOADED"); frame:UnregisterEvent("PLAYER_REGEN_ENABLED") end
    end
    self.listener:RegisterEvent("ADDON_LOADED")
    self.listener:RegisterEvent("PLAYER_REGEN_ENABLED")
    self.listener:SetScript("OnEvent", attach)
    attach(self.listener)
    local contracts = Core.Contracts
    if not (Core:HasCapability("business-services", 1) and Core:HasCapability("events", 1)
        and Core:HasCapability("characters", 1) and Core.Characters and Core.Characters.GetCurrentID
        and contracts and contracts.Register and contracts.Resolve and contracts.Call and contracts.NotifyChanged
        and Core.Events and Core.Events.Register) then return end
    self.contracts = contracts
    self.ref = contracts:Register(NS.NAME, { kind = "service", name = SERVICE, providerID = NS.NAME .. ":reputation",
        version = { major = 1, minor = 0 }, methods = { Lookup = lookup, Open = open } })
    for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
        Core.Events:Register(event, self, function(_, descriptor)
            if descriptor.name == THRESHOLD and descriptor.version.major == 1 and self.visible then
                Core.AccountView:NotifyPageChanged(self.id)
            end
        end)
    end
end
