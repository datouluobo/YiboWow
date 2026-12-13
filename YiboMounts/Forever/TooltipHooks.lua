local _, NS = ...

-- Forever tooltip adapter: reads tooltip unit/spell values and installs
-- modern TooltipDataProcessor post-calls plus the guarded tooltip hooks that
-- feed Common/Tooltip.lua. GameTooltip for units/auras; GameTooltip and
-- ItemRefTooltip for spell/mount/link data. Every enum, method and returned
-- value is checked (secret values are treated as unreadable).
local Hooks = {}
NS.TooltipHooks = Hooks

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function Call(object, method, ...)
    if type(object) ~= "table" or type(object[method]) ~= "function" then return false end
    return pcall(object[method], object, ...)
end

function Hooks:ReadUnit(tooltip)
    local ok, _, unit = Call(tooltip, "GetUnit")
    if not ok or IsSecret(unit) or type(unit) ~= "string" then return nil end
    return unit
end

function Hooks:ReadSpellID(tooltip)
    local ok, _, spellID = Call(tooltip, "GetSpell")
    if not ok or IsSecret(spellID) or type(spellID) ~= "number" then return nil end
    return spellID
end

function Hooks:UnitExists(unit)
    if type(UnitExists) ~= "function" or IsSecret(unit) then return false end
    local ok, exists = pcall(UnitExists, unit)
    return ok and not IsSecret(exists) and exists and true or false
end

function Hooks:IsAvailable()
    return GameTooltip and true or false
end

-- The native Mount Journal already shows collection state. Its tooltip data
-- post-calls run before the SetMountBySpellID secure hook can mark the
-- tooltip, so the owner chain decides journal context here.
local function IsJournalOwner(tooltip)
    local ok, owner = Call(tooltip, "GetOwner")
    if not ok then return false end
    local journals = { _G.MountJournal, _G.CollectionsJournal }
    for _ = 1, 20 do
        if type(owner) ~= "table" or IsSecret(owner) then return false end
        for _, journal in ipairs(journals) do
            if journal and owner == journal then return true end
        end
        local parentOK, parent = Call(owner, "GetParent")
        if not parentOK then return false end
        owner = parent
    end
    return false
end

local function DataID(data)
    if type(data) ~= "table" or IsSecret(data) then return nil end
    local ok, id = pcall(function() return data.id end)
    if not ok or IsSecret(id) or type(id) ~= "number" then return nil end
    return id
end

-- A Mount tooltip's id may be a journal mount ID or a spell ID (unverified on
-- Forever). Resolve through the journal first; accept a direct spell ID only
-- when the journal knows it.
local function MountSpellID(id)
    local state = NS.CollectionState
    local spellID = state:GetJournalSpellID(id)
    if type(spellID) == "number" then return spellID end
    if type(state.IsJournalSpell) == "function" and state:IsJournalSpell(id) then return id end
    return nil
end

-- Spell and mount post-calls also serve ItemRefTooltip: clicking a mount chat
-- link (a spell: link on Forever, observed 2026-12-13) opens ItemRefTooltip,
-- not GameTooltip. Unit and aura data stay GameTooltip-only.
local function LinkTooltips()
    local list = { GameTooltip }
    local itemRef = _G.ItemRefTooltip
    if type(itemRef) == "table" and itemRef ~= GameTooltip then list[#list + 1] = itemRef end
    return list
end

local function IsAccepted(tooltip, accepted)
    for _, candidate in ipairs(accepted) do
        if tooltip == candidate then return true end
    end
    return false
end

local function AddPostCall(typeName, accepted, callback)
    local types = Enum and Enum.TooltipDataType
    local dataType = type(types) == "table" and types[typeName] or nil
    if dataType == nil or type(TooltipDataProcessor) ~= "table"
        or type(TooltipDataProcessor.AddTooltipPostCall) ~= "function" then
        return false
    end
    local ok = pcall(TooltipDataProcessor.AddTooltipPostCall, dataType, function(tooltip, data)
        if not IsAccepted(tooltip, accepted) then return end
        callback(tooltip, data)
    end)
    return ok
end

-- Link hooks and marker clearing for one tooltip frame. Every tooltip that
-- receives our lines must clear its per-tooltip signatures on clear/hide.
local function InstallLinkHooks(tooltip, tooltipModule)
    if type(tooltip.HasScript) == "function" and tooltip:HasScript("OnTooltipSetHyperlink") then
        tooltip:HookScript("OnTooltipSetHyperlink", function(owner, link)
            if IsSecret(link) then return end
            tooltipModule:ApplyHyperlink(owner, link)
        end)
    end
    if type(hooksecurefunc) == "function" then
        if type(tooltip.SetHyperlink) == "function" then
            hooksecurefunc(tooltip, "SetHyperlink", function(owner, link)
                if IsSecret(link) then return end
                tooltipModule:ApplyHyperlink(owner, link)
            end)
        end
        if type(tooltip.SetMountBySpellID) == "function" then
            hooksecurefunc(tooltip, "SetMountBySpellID", function(owner, spellID)
                if IsSecret(spellID) then return end
                tooltipModule:ApplySpellID(owner, spellID, "SetMountBySpellID", "mount")
            end)
        end
    end
end

local function InstallClearMarkers(tooltip, tooltipModule)
    local function ClearMarker(owner) tooltipModule:ClearMarker(owner) end
    if type(tooltip.HasScript) == "function" then
        if tooltip:HasScript("OnTooltipCleared") then tooltip:HookScript("OnTooltipCleared", ClearMarker) end
        if tooltip:HasScript("OnHide") then tooltip:HookScript("OnHide", ClearMarker) end
    elseif type(tooltip.HookScript) == "function" then
        tooltip:HookScript("OnTooltipCleared", ClearMarker)
        tooltip:HookScript("OnHide", ClearMarker)
    end
end

-- Called once (Common/Tooltip.lua guards Initialize with tooltip.initialized).
function Hooks:Install(tooltipModule)
    local tooltip = GameTooltip
    local linkTooltips = LinkTooltips()

    local function ApplySpell(owner, spellID, source, identity)
        if type(spellID) ~= "number" then return end
        if IsJournalOwner(owner) then
            tooltipModule:ApplySpellID(owner, spellID, "SetMountBySpellID", "mount")
        else
            tooltipModule:ApplySpellID(owner, spellID, source, identity)
        end
    end

    -- Hovered units: scan helpful auras of the hovered unit.
    local unitHooked = AddPostCall("Unit", { tooltip }, function(owner)
        tooltipModule:ApplyHoveredUnit(owner)
    end)
    if not unitHooked and type(tooltip.HasScript) == "function" and tooltip:HasScript("OnTooltipSetUnit") then
        tooltip:HookScript("OnTooltipSetUnit", function(owner) tooltipModule:ApplyHoveredUnit(owner) end)
    end

    -- Spell and mount tooltips (links, spellbook). Non-mount spells stay
    -- silent because CollectionState only answers for journal spells.
    AddPostCall("Spell", linkTooltips, function(owner, data)
        ApplySpell(owner, DataID(data), "OnTooltipSetSpell", "spell")
    end)
    AddPostCall("Mount", linkTooltips, function(owner, data)
        local id = DataID(data)
        ApplySpell(owner, id and MountSpellID(id), "OnTooltipSetMount", "mount")
    end)

    for _, linkTooltip in ipairs(linkTooltips) do InstallLinkHooks(linkTooltip, tooltipModule) end

    NS.AuraTooltip:Initialize(tooltip, function(owner, unit, spellID, source)
        tooltipModule:Apply(owner, unit, spellID, source)
    end)
    for _, linkTooltip in ipairs(linkTooltips) do InstallClearMarkers(linkTooltip, tooltipModule) end
end
