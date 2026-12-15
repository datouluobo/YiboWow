local Core = _G.YiboCore

if not Core._private.target.supported or Core.DataDomains._definitions.professions then return end

Core._private.RegisterProfessionDomain(
    { PLAYER_ENTERING_WORLD = true, SKILL_LINES_CHANGED = true },
    function(context)
        if not GetProfessions or not GetProfessionInfo then return nil, "unavailable" end
        local slots = { GetProfessions() }
        local data = { professions = {}, primaryProfessions = {} }
        for slot = 1, 5 do
            local index = slots[slot]
            if index then
                local name, icon, level, maximum, _, _, id, _, _, _, skillLineName = GetProfessionInfo(index)
                if type(name) ~= "string" or name == "" or type(level) ~= "number"
                    or type(maximum) ~= "number" or level < 0 or maximum < level then
                    return nil, "not-yet-scanned"
                end
                local item = { id = id, slot = slot, name = name, icon = icon, skillLevel = level,
                    maxSkillLevel = maximum, skillLineName = skillLineName }
                data.professions[#data.professions + 1] = item
                if slot <= 2 then data.primaryProfessions[slot] = item end
            end
        end
        if #data.professions == 0 and context.reason ~= "SKILL_LINES_CHANGED" then return nil, "not-yet-scanned" end
        return data, "known"
    end)
