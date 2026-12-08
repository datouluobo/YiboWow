local Core = _G.YiboCore

function Core._private.RegisterRidingDomain(readSkill, maxRank, licenses)
    if not Core.Target:Has("riding-ranks") then return end
    local events = { PLAYER_ENTERING_WORLD = true, SKILL_LINES_CHANGED = true }
    if licenses then events.LEARNED_SPELL_IN_TAB = true end
    local loginReadFor
    Core.DataDomains:Register("YiboCore", {
        id = "riding", version = 2,
        events = events,
        Collect = function(context)
            local reason = context.reason
            local loginRead = (reason == "PLAYER_ENTERING_WORLD" or reason == "character-ready")
                and loginReadFor ~= context.characterID
            if loginRead then loginReadFor = context.characterID end
            local previous = Core.DataDomains:Get(context.characterID, "riding")
            local data = previous and previous.data or {}

            if (loginRead or reason == "SKILL_LINES_CHANGED") and (data.skillRank or 0) < maxRank then
                local skillRank = readSkill()
                if skillRank ~= nil and skillRank >= (data.skillRank or 0) then data.skillRank = skillRank end
            end

            if licenses and (loginRead or reason == "LEARNED_SPELL_IN_TAB") then
                local learned = reason == "LEARNED_SPELL_IN_TAB" and Core._private.currentEvent[1]
                local isKnown = C_SpellBook and C_SpellBook.IsSpellKnown or IsSpellKnown
                if isKnown then
                    for key, spell in pairs(licenses) do
                        if data[key] ~= true and (loginRead or learned == spell) then
                            local known = isKnown(spell)
                            if type(known) == "boolean" then data[key] = known end
                        end
                    end
                end
            end
            if not next(data) then return nil, "not-yet-scanned" end
            return data, "known"
        end,
    })
end
