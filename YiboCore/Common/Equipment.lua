local Core = _G.YiboCore

if not Core._private.target.supported or not Core.Target:Has("item-level")
    or Core.DataDomains._definitions.equipment then return end

local function EquippedAverage(read)
    if not read then return end
    local _, equipped = read()
    if (not issecretvalue or not issecretvalue(equipped)) and type(equipped) == "number"
        and equipped >= 0 and equipped < math.huge then return equipped end
end

Core.DataDomains:Register(Core.NAME, {
    id = "equipment", version = 2,
    events = { PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, PLAYER_EQUIPMENT_CHANGED = true },
    Collect = function()
        local equipped = EquippedAverage(GetAverageItemLevel)
            or EquippedAverage(C_PaperDollInfo and C_PaperDollInfo.GetAverageItemLevel)
        if equipped == nil then return nil, "unavailable" end
        return { itemLevel = equipped, equipped = true }, "known"
    end,
    ProjectLegacy = function(record, data, domain)
        record.profile = record.profile or {}
        record.observedAt = record.observedAt or {}
        if domain.state == "known" then
            record.profile.itemLevel = data.itemLevel
            record.observedAt.itemLevel = domain.updatedAt
        end
        record.availability = record.availability or {}
        record.availability.itemLevel = domain.state
    end,
})
