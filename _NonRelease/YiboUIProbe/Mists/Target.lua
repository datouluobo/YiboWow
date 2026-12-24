local _, ns = ...
if type(WOW_PROJECT_MISTS_CLASSIC) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_MISTS_CLASSIC then return end
ns.target = "Mists"
ns.dbName = "YiboUIProbeMistsDB"
ns.frames = "PlayerTalentFrame EclipseBarFrame MonkHarmonyBarFrame MonkStaggerBar WarlockPowerFrame PaladinPowerBarFrame PriestBarFrame PetBattleFrame"
ns.events = "PLAYER_SPECIALIZATION_CHANGED ACTIVE_TALENT_GROUP_CHANGED UPDATE_SHAPESHIFT_FORM PET_BATTLE_OPENING_START PET_BATTLE_CLOSE"
ns.apis = "C_SpecializationInfo.GetSpecialization C_SpecializationInfo.GetActiveSpecGroup C_SpecializationInfo.GetSpecializationRole GetSpecialization GetActiveSpecGroup GetSpecializationRole"
function ns.profile()
    local api = C_SpecializationInfo or {}
    local spec = ns.read(api.GetSpecialization or GetSpecialization)
    return { spec = spec, group = ns.read(api.GetActiveSpecGroup or GetActiveSpecGroup), role = spec and ns.read(api.GetSpecializationRole or GetSpecializationRole, spec) }
end

ns.predictionMode = "numeric"
function ns.predict()
    local total = UnitGetIncomingHeals("player") or 0
    local mine = math.min(total, UnitGetIncomingHeals("player","player") or 0)
    return mine, total-mine
end
