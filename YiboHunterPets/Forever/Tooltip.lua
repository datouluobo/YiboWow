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
    local tip = GameTooltip
    if not tip then return end
    local last
    local function reset() last = nil end
    local function render(tooltip, data)
        if tooltip ~= tip or not Addon.IsHunter() then return end
        if tooltip.IsForbidden and tooltip:IsForbidden() then return end
        local _, unit = tooltip:GetUnit()
        local guid = type(data) == "table" and data.guid
        if issecretvalue and (issecretvalue(guid) or issecretvalue(unit)) then return end
        local observation = Addon.ReadTarget(unit or "mouseover")
        if guid and (not observation or observation.guid ~= guid) then
            observation = Addon.ReadTarget("mouseover")
            if not observation or observation.guid ~= guid then return end
        end
        if not observation or observation.guid == last then return end
        if observation.beast and observation.name then Addon.ObserveBeastName(observation.npcID, observation.name) end
        for _, line in ipairs(Addon.TooltipLines(observation)) do
            tooltip:AddLine(line.text, Color(line.color))
            last = observation.guid
        end
    end
    local function hook(event, fn)
        if tip.HookScript and (not tip.HasScript or tip:HasScript(event)) then
            return pcall(tip.HookScript, tip, event, fn)
        end
    end
    local clears = hook("OnTooltipCleared", reset)
    hook("OnHide", reset)
    local modern = unitType and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    local registered = modern and pcall(modern, unitType, function(owner, data)
        if not clears then reset() end
        render(owner, data)
    end)
    local classic = (clears or not registered) and hook("OnTooltipSetUnit", function(owner)
        if not clears then reset() end
        render(owner)
    end)
    Addon.tooltipRegistered = registered or classic
end
