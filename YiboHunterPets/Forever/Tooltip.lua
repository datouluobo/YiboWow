local _, Addon = ...
local T = Addon.Text

-- Wild beast Tooltip: one coloured line per rank the beast teaches, then the
-- current attack interval. Five independent settings; non-hunters get nothing.

local function Color(color) return color[1], color[2], color[3] end

-- Returns { text, color } lines for a target observation (also used by tests).
function Addon.TooltipLines(observation)
    if not (observation and Addon.IsHunter()) then return {} end
    local settings = Addon.db.settings.tooltip
    local colors = Addon.core.UITheme.Colors
    local record = Addon.CurrentRecord(false)
    local lines = {}
    if observation.beast or observation.teaches then
        for _, id in ipairs(observation.teaches or {}) do
            local state = Addon.HunterState(record, id)
            local key = state == "known" and "learned" or state == "unlearned" and "unlearned" or "unconfirmed"
            if settings[key] then
                local label = Addon.RankLabel(id)
                local textKey = key == "learned" and "tipLearned" or key == "unlearned" and "tipUnlearned" or "tipUnconfirmed"
                local text, color = T(textKey, label), key == "learned" and colors.muted
                    or key == "unlearned" and colors.success or colors.text
                if settings.tracking and record and record.tracked[id] then
                    text, color = T("tipTracked", text), colors.accent
                end
                lines[#lines + 1] = { text = text, color = color }
            end
        end
    end
    if settings.attack and observation.attackInterval and (observation.beast or observation.teaches or observation.isBeast) then
        lines[#lines + 1] = { text = T("attack", observation.attackInterval), color = colors.text }
    end
    return lines
end

function Addon.RegisterUnitTooltip()
    if Addon.tooltipRegistered then return end
    local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if not unitType or not TooltipDataProcessor or not TooltipDataProcessor.AddTooltipPostCall then return end
    Addon.tooltipRegistered = true
    TooltipDataProcessor.AddTooltipPostCall(unitType, function(tooltip)
        if tooltip ~= GameTooltip or not Addon.IsHunter() then return end
        local _, unit = tooltip:GetUnit()
        local observation = unit and Addon.ReadTarget(unit)
        if not observation then return end
        if observation.beast and observation.name then Addon.ObserveBeastName(observation.npcID, observation.name) end
        for _, line in ipairs(Addon.TooltipLines(observation)) do
            tooltip:AddLine(line.text, Color(line.color))
        end
    end)
end
