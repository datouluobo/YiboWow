local Core = _G.YiboCore

function Core._private.RegisterSpecializationDomain(readIndex, readInfo)
    if not Core._private.target.supported or not Core.Target:Has("specializations")
        or Core.DataDomains._definitions.specialization then return end

    Core.DataDomains:Register(Core.NAME, {
        id = "specialization", version = 1,
        events = { PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, PLAYER_SPECIALIZATION_CHANGED = true },
        Collect = function()
            if not readIndex or not readInfo then return nil, "unavailable" end
            local index = readIndex()
            if not index then return nil, "not-yet-scanned" end
            local id, name, _, icon = readInfo(index)
            if not id or type(name) ~= "string" or name == "" then return nil, "not-yet-scanned" end
            return { specialization = { id = id, name = name, icon = icon } }, "known"
        end,
        ProjectLegacy = function(record, data, domain)
            record.profile = record.profile or {}
            record.observedAt = record.observedAt or {}
            if domain.state == "known" then
                record.profile.specialization = data.specialization
                record.observedAt.specialization = domain.updatedAt
            end
            record.availability = record.availability or {}
            record.availability.specialization = domain.state
        end,
    })
end
