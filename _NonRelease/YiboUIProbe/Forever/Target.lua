local _, ns = ...
if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end
ns.target = "Forever"
ns.dbName = "YiboUIProbeForeverDB"
ns.frames = "ClassTalentFrame PlayerSpellsFrame PVPRankFrame TalentFrame"
ns.events = "TRAIT_CONFIG_UPDATED ACTIVE_TALENT_GROUP_CHANGED UPDATE_SHAPESHIFT_FORM PLAYER_SPECIALIZATION_CHANGED"
ns.apis = "GetActiveTalentGroup GetSpecialization GetSpecializationRole"
function ns.profile()
    local talents = C_ClassTalents
    return { active = talents and ns.read(talents.GetActiveConfigID), group = ns.read(GetActiveTalentGroup) }
end

local calculator
ns.predictionMode = CreateUnitHealPredictionCalculator and UnitGetDetailedHealPrediction and "calculator" or "total"
function ns.predict()
    if ns.predictionMode == "total" then
        return UnitGetIncomingHeals("player"), 0
    end
    calculator = calculator or CreateUnitHealPredictionCalculator()
    UnitGetDetailedHealPrediction("player","player",calculator)
    local _, mine, others = calculator:GetIncomingHeals()
    return mine, others
end
