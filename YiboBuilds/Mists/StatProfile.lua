local Monitor = _G.YiboBuilds.StatMonitor
local Read = Monitor.Read
Monitor.schoolCritRequired = true
Monitor.profileEvents = { "PLAYER_SPECIALIZATION_CHANGED" }

-- The profile preserves the old six automatic pins. The template itself uses
-- stable fields: a saved move or removal must not change meaning on update.
local profiles, defaults = {}, {}
Monitor.defaults = defaults
local function Spec(id, profile, list)
    profiles[id], defaults[id] = profile, {}
    for field in list:gmatch("%S+") do table.insert(defaults[id], field) end
    table.insert(defaults[id], "level")
end

-- Mage, paladin, warrior
Spec(62, "caster", "spell intellect spellAccuracy mastery castSpeed spellCrit")
Spec(63, "caster", "spell intellect spellAccuracy spellCrit castSpeed mastery")
Spec(64, "caster", "spell intellect spellAccuracy castSpeed mastery spellCrit")
Spec(65, "healer", "healing intellect spirit mastery castSpeed spellCrit mp5")
Spec(66, "melee", "block dodge parry mastery accuracy expertise speed stamina")
Spec(70, "melee", "attack strength accuracy expertise speed mastery crit")
Spec(71, "melee", "attack speed crit accuracy expertise mastery strength")
Spec(72, "melee", "attack strength accuracy expertise crit mastery speed")
Spec(73, "tank", "block dodge parry mastery accuracy expertise stamina strength")
-- Druid, death knight
Spec(102, "caster", "spell intellect spellAccuracy castSpeed spellCrit mastery")
Spec(103, "melee", "attack speed crit accuracy expertise agility mastery")
Spec(104, "melee", "dodge stamina agility crit mastery speed accuracy expertise")
Spec(105, "healer", "healing intellect spirit castSpeed mastery spellCrit mp5")
Spec(250, "melee", "mastery dodge parry stamina accuracy expertise speed")
Spec(251, "melee", "attack strength accuracy expertise mastery speed crit")
Spec(252, "melee", "attack strength accuracy expertise speed crit mastery")
-- Hunter, priest, rogue
Spec(253, "ranged", "ranged agility rangedAccuracy expertise crit mastery rangedSpeed")
Spec(254, "ranged", "ranged agility rangedAccuracy expertise crit rangedSpeed mastery")
Spec(255, "ranged", "ranged agility rangedAccuracy expertise crit rangedSpeed mastery")
Spec(256, "healer", "healing intellect spirit spellCrit mastery castSpeed mp5")
Spec(257, "healer", "healing intellect spirit mastery castSpeed spellCrit mp5")
Spec(258, "caster", "spell intellect spellAccuracy castSpeed spellCrit mastery")
Spec(259, "melee", "attack agility accuracy expertise mastery speed crit")
Spec(260, "melee", "attack agility accuracy expertise speed mastery crit")
Spec(261, "melee", "attack agility accuracy expertise speed crit mastery")
-- Shaman, warlock, monk
Spec(262, "caster", "spell castSpeed spellCrit spellAccuracy mastery intellect")
Spec(263, "melee", "attack agility accuracy expertise mastery speed crit")
Spec(264, "healer", "healing intellect spirit castSpeed spellCrit mastery mp5")
Spec(265, "caster", "spell intellect spellAccuracy mastery castSpeed spellCrit")
Spec(266, "caster", "spell intellect spellAccuracy mastery spellCrit castSpeed")
Spec(267, "caster", "spell intellect spellAccuracy mastery spellCrit castSpeed")
Spec(268, "melee", "dodge parry agility stamina crit speed mastery accuracy expertise")
Spec(269, "melee", "attack agility accuracy expertise speed crit mastery")
Spec(270, "healer", "healing intellect spirit spellCrit castSpeed mastery mp5")

local primary = { "strength", "agility", "stamina", "intellect", "spirit" }
Monitor.extraFields = { "strength", "agility", "stamina", "intellect", "spirit", "block", "dodge", "parry",
    "accuracy", "spellAccuracy", "rangedAccuracy" }
function Monitor:Offers(field, key)
    if field == "block" then return key == 73 or key == 66 end
    if field == "parry" and key == 104 then return false end
    return true
end

function Monitor:SampleProfile(v, id)
    for index, field in ipairs(primary) do
        local _, effective = Read(UnitStat, "player", index)
        v[field] = effective
    end
    if self:Offers("block", id) then v.block = Read(GetBlockChance) end
    v.dodge = Read(GetDodgeChance)
    if self:Offers("parry", id) then v.parry = Read(GetParryChance) end
end

function Monitor:Profile()
    local api = C_SpecializationInfo or {}
    local group = Read(api.GetActiveSpecGroup or GetActiveSpecGroup, false)
    local index = Read(api.GetSpecialization, false, false, group)
    if not index or index < 1 then index = Read(GetSpecialization, false, false, group) end
    if not index or index < 1 then return end
    local function Info(fn)
        if not fn then return end
        local ok, id, name = pcall(fn, index)
        if ok and not (issecretvalue and issecretvalue(id)) and profiles[id] then
            self.specName = not (issecretvalue and issecretvalue(name)) and type(name) == "string" and name or tostring(id)
            return id
        end
    end
    local id = Info(api.GetSpecializationInfo) or Info(GetSpecializationInfo)
    if id then return id, profiles[id] end
end
