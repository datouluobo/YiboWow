local Monitor = _G.YiboBuilds.StatMonitor
local Read = Monitor.Read
Monitor.schoolCritRequired = true
Monitor.profileEvents = { "PLAYER_SPECIALIZATION_CHANGED" }

local profiles = {
    [62] = "caster", [63] = "caster", [64] = "caster",
    [65] = "healer", [66] = "melee", [70] = "melee",
    [71] = "melee", [72] = "melee", [73] = "tank",
    [102] = "caster", [103] = "melee", [104] = "melee", [105] = "healer",
    [250] = "melee", [251] = "melee", [252] = "melee",
    [253] = "ranged", [254] = "ranged", [255] = "ranged",
    [256] = "healer", [257] = "healer", [258] = "caster",
    [259] = "melee", [260] = "melee", [261] = "melee",
    [262] = "caster", [263] = "melee", [264] = "healer",
    [265] = "caster", [266] = "caster", [267] = "caster",
    [268] = "melee", [269] = "melee", [270] = "healer",
}

function Monitor:SampleTank(v)
    v.block = Read(GetBlockChance)
    v.dodge = Read(GetDodgeChance)
    v.parry = Read(GetParryChance)
end

function Monitor:Profile()
    local api = C_SpecializationInfo or {}
    local group = Read(api.GetActiveSpecGroup or GetActiveSpecGroup, false)
    local index = Read(api.GetSpecialization, false, false, group)
    if not index or index < 1 then index = Read(GetSpecialization, false, false, group) end
    if not index or index < 1 then return end
    local id = Read(api.GetSpecializationInfo, index) or Read(GetSpecializationInfo, index)
    if id and profiles[id] then return id, profiles[id] end
end
