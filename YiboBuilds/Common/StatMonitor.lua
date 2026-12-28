local Addon = _G.YiboBuilds
local Monitor = { generation = 0 }
Addon.StatMonitor = Monitor

-- Never compare, format, or perform arithmetic on a secret return value.
local function Number(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value) == "number" and value > -math.huge and value < math.huge then return value end
end
local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return Number(a), Number(b), Number(c) end
end
Monitor.Read = Read

local function Attack(fn)
    local base, bonus, penalty = Read(fn, "player")
    if base and bonus and penalty then return Number(base + bonus + penalty) end
end
-- Mists PaperDollFrame_SetSpellCritChance: minimum across non-physical schools.
local function SpellCrit()
    local lowest
    for school = 2, 7 do
        local chance = Read(GetSpellCritChance, school)
        if not chance then
            -- Only a client with no school result may use its aggregate API.
            if school == 2 and not Monitor.schoolCritRequired then return Read(GetSpellCritChance) end
            return nil
        end
        lowest = math.min(lowest or chance, chance)
    end
    return lowest
end

local function Hit(v, key, index, modifier)
    if not Number(index) then return end
    v[key] = Read(GetCombatRating, index)
    local bonus = Read(GetCombatRatingBonus, index)
    if not bonus then return end
    v[key .. "Bonus"] = bonus
    local extra = Read(modifier)
    if extra then v[key .. "Total"] = Number(bonus + extra) end
end

local function Sample(character)
    local v = {}
    for school = 2, 7 do
        local damage = Read(GetSpellBonusDamage, school)
        if not damage then v.spell = nil; break end
        if not v.spell or damage > v.spell then v.spell = damage end
    end
    v.healing = Read(GetSpellBonusHealing)
    v.attack, v.ranged = Attack(UnitAttackPower), Attack(UnitRangedAttackPower)
    v.castSpeed = Read(UnitSpellHaste, "player")
    v.speed, v.rangedSpeed = Read(GetMeleeHaste), Read(GetRangedHaste)
    v.spellCrit = SpellCrit()
    v.mastery = Read(GetMasteryEffect)
    v.crit, v.rangedCrit = Read(GetCritChance), Read(GetRangedCritChance)
    Hit(v, "spellHit", CR_HIT_SPELL, GetSpellHitModifier)
    Hit(v, "hit", CR_HIT_MELEE, GetHitModifier)
    Hit(v, "rangedHit", CR_HIT_RANGED, GetHitModifier)
    v.expertise = Read(GetExpertisePercent)
    local _, casting = Read(GetManaRegen)
    if casting then v.mp5 = Number(casting * 5) end
    local domains = Addon.Core.DataDomains
    local equipment = domains and domains.Get and Addon.Core:HasCapability("data-domains", 1)
        and domains:Get(character.id, "equipment")
    if equipment and equipment.state == "known" and equipment.data and equipment.data.equipped then
        v.level = Number(equipment.data.itemLevel)
    end
    return v
end

function Monitor:History(id)
    local stats = self.db and self.db.stats
    local history = type(stats) == "table" and stats[id]
    if type(history) == "table" and type(history.entries) == "table" then return history end
end

function Monitor:Delete(id, context)
    local history = self:History(id)
    if not history then return end
    local cutoff = context and context.replay and tonumber(context.deletedAt)
    local now = Read(GetServerTime)
    for key, row in pairs(history.entries) do
        local stamp = type(row) == "table" and Number(row.observedAt)
        if not (cutoff and now and stamp and stamp > cutoff and stamp <= now) then
            history.entries[key] = nil
        end
    end
    if not next(history.entries) then self.db.stats[id] = nil end
    if not history.entries[history.active] then
        history.active = nil
        if self.currentID == id then self.live = nil end
        self:Changed(id, true)
    end
end

local function Different(a, b)
    if not a or a.key ~= b.key or a.profile ~= b.profile then return true end
    for k, value in pairs(a.values) do
        if b.values[k] ~= value or (a.stale and a.stale[k]) ~= (b.stale and b.stale[k]) then return true end
    end
    for k in pairs(b.values) do if a.values[k] == nil then return true end end
end

function Monitor:Capture()
    local character = Addon.Core.Characters:GetCurrent({ identityOnly = true })
    local now = Read(GetServerTime)
    local id = character and character.id
    local key, profile
    if id then key, profile = self:Profile(character) end
    if not id or not now or not key then
        if self.live then self.live = nil; self:Changed(self.currentID, true) end
        return
    end
    local row = { key = key, profile = profile, observedAt = now, values = Sample(character) }
    if self.SampleProfile then self:SampleProfile(row.values, key) end
    local previous = self.currentID == id and self.live
    local persist = not self.PrepareDisplay or self:PrepareDisplay(row, previous)
    self.live, self.currentID = row, id
    if persist and next(row.values) and (self.db.stats == nil or type(self.db.stats) == "table") then
        local stats = self.db.stats or {}
        self.db.stats = stats
        local history = self:History(id) or { entries = {} }
        stats[id] = history
        history.active, history.entries[key] = key, row
    end
    if Different(previous, row) then self:Changed(id, not previous or previous.key ~= key or previous.profile ~= profile or self:LabelsChanged(previous, row)) end
end

function Monitor:Request()
    if not self.inWorld or self.pending then return end
    local generation = self.generation
    self.pending = true
    local function Run()
        if generation ~= Monitor.generation then return end
        Monitor.pending = nil
        Monitor:Capture()
    end
    if C_Timer and C_Timer.After then C_Timer.After(InCombatLockdown and InCombatLockdown() and 1 or 0.5, Run)
    else Run() end
end

local function OnEvent(_, event, unit)
    if event == "PLAYER_LOGOUT" or event == "PLAYER_LEAVING_WORLD" then
        Monitor.inWorld, Monitor.pending, Monitor.live = nil, nil, nil
        Monitor.inCombat = nil
        Monitor.generation = Monitor.generation + 1
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        Monitor.inWorld = true
        local id = Addon.Core.Characters:GetCurrentID()
        if Monitor.currentID ~= id then Monitor.live = nil end
        Monitor.currentID = id
    elseif event == "PLAYER_REGEN_DISABLED" then
        Monitor.inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        Monitor.inCombat = nil
    end
    if event:sub(1, 5) == "UNIT_" and ((issecretvalue and issecretvalue(unit)) or unit ~= "player") then return end
    Monitor:Request()
end

function Monitor:Initialize()
    if self.frame then return end
    self.currentID = Addon.Core.Characters.GetCurrentID and Addon.Core.Characters:GetCurrentID()
    self:RegisterProvider()
    local frame = CreateFrame("Frame")
    self.frame = frame
    frame:SetScript("OnEvent", OnEvent)
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
        "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED",
        "COMBAT_RATING_UPDATE", "MASTERY_UPDATE", "UNIT_STATS", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER",
        "UNIT_SPELL_HASTE", "UNIT_ATTACK_SPEED", "UNIT_AURA", "PLAYER_DAMAGE_DONE_MODS", "SPELL_POWER_CHANGED" }) do
        if event:sub(1, 5) == "UNIT_" and frame.RegisterUnitEvent then
            pcall(frame.RegisterUnitEvent, frame, event, "player")
        else pcall(frame.RegisterEvent, frame, event) end
    end
    for _, event in ipairs(self.profileEvents) do pcall(frame.RegisterEvent, frame, event) end
end
