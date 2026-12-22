local _, NS = ...

-- Mists tooltip adapter: reads GameTooltip unit/spell values and installs the
-- classic GameTooltip script/secure hooks that feed Common/Tooltip.lua.
local Hooks = {}
NS.TooltipHooks = Hooks

function Hooks:ReadUnit(tooltip)
    local _, unit = tooltip:GetUnit()
    return unit
end

function Hooks:ReadSpellID(tooltip)
    local _, _, spellID = tooltip:GetSpell()
    return spellID
end

function Hooks:UnitExists(unit)
    return (UnitExists and UnitExists(unit)) and true or false
end

function Hooks:IsAvailable()
    return GameTooltip and true or false
end

function Hooks:Install(tooltipModule)
    local tooltip = GameTooltip

    -- Aura setters establish helpful/harmful context; a generic spell callback
    -- cannot do so. Mount links and journal entries have their own hooks below.
    if type(tooltip.HasScript) == "function" and tooltip:HasScript("OnTooltipSetHyperlink") then
        tooltip:HookScript("OnTooltipSetHyperlink", function(owner, link)
            tooltipModule:ApplyHyperlink(owner, link)
        end)
    end
    if type(tooltip.SetHyperlink) == "function" then
        hooksecurefunc(tooltip, "SetHyperlink", function(owner, link)
            tooltipModule:ApplyHyperlink(owner, link)
        end)
    end
    if type(tooltip.SetMountBySpellID) == "function" then
        hooksecurefunc(tooltip, "SetMountBySpellID", function(owner, spellID)
            tooltipModule:ApplySpellID(owner, spellID, "SetMountBySpellID", "mount")
        end)
    end
    tooltip:HookScript("OnTooltipSetUnit", function(owner)
        tooltipModule:ApplyHoveredUnit(owner)
    end)

    NS.AuraTooltip:Initialize(tooltip, function(owner, unit, spellID, source)
        tooltipModule:Apply(owner, unit, spellID, source)
    end)
    local function ClearMarker(owner) tooltipModule:ClearMarker(owner) end
    tooltip:HookScript("OnTooltipCleared", ClearMarker)
    tooltip:HookScript("OnHide", ClearMarker)
    local itemRef = _G.ItemRefTooltip
    if itemRef and itemRef ~= tooltip then
        if type(itemRef.SetHyperlink) == "function" then
            hooksecurefunc(itemRef, "SetHyperlink", function(owner, link)
                tooltipModule:ApplyHyperlink(owner, link)
            end)
        end
        if type(itemRef.HookScript) == "function" then
            itemRef:HookScript("OnTooltipCleared", ClearMarker)
            itemRef:HookScript("OnHide", ClearMarker)
        end
    end
end
