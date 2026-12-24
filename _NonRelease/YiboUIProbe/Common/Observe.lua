local _, ns = ...
if not ns.target then return end

-- Only persist scalar observations. Never serialize a frame, name, GUID or event payload.
function ns.read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, v = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(v)) then
        local kind = type(v)
        if kind == "number" or kind == "boolean" or kind == "string" then return v end
    end
end
local read = ns.read
local frames = [[
PlayerFrame TargetFrame TargetFrameToT FocusFrame FocusFrameToT PetFrame PetFrameToT
BossTargetFrameContainer Boss1TargetFrame ArenaEnemyFrame1 ArenaEnemyFrames
PlayerCastingBarFrame CastingBarFrame TargetFrameSpellBar FocusFrameSpellBar PetCastingBarFrame
BuffFrame DebuffFrame TemporaryEnchantFrame LossOfControlFrame MirrorTimer1 DurabilityFrame
ComboFrame RuneFrame TotemFrame PlayerPowerBarAlt SpellActivationOverlayFrame
MainMenuBar MainActionBar ActionButton1 MultiBarBottomLeft MultiBarRight StanceBar StanceBarFrame
PetActionBar PetActionBarFrame OverrideActionBar PossessBarFrame VehicleSeatIndicator
MainMenuBarVehicleLeaveButton ExtraActionBarFrame ExtraActionButton1 ZoneAbilityFrame
MainMenuBarBackpackButton MicroMenuContainer NamePlateDriverFrame
PartyFrame PartyMemberFrame1 CompactRaidFrameManager CompactRaidFrameContainer ReadyCheckFrame
Minimap MinimapCluster WorldMapFrame BattlefieldMapFrame FlightMapFrame TaxiFrame GameTimeFrame
ObjectiveTrackerFrame WatchFrame QuestLogFrame QuestFrame GossipFrame TalkingHeadFrame
ChatFrame1 ChatFrame1EditBox FriendsFrame GuildFrame CalendarFrame
CharacterFrame PaperDollFrame ReputationFrame TokenFrame SpellBookFrame PlayerTalentFrame
ContainerFrame1 BankFrame GuildBankFrame VoidStorageFrame ItemSocketingFrame
MerchantFrame TradeFrame AuctionFrame AuctionHouseFrame MailFrame SendMailFrame LootFrame GroupLootFrame1
TradeSkillFrame ProfessionsFrame ClassTrainerFrame ArchaeologyFrame AchievementFrame CollectionsJournal
PetJournal MountJournal WardrobeFrame DressUpFrame PVEFrame LFDParentFrame EncounterJournal
PVPUIFrame WorldStateScoreFrame GameTooltip ShoppingTooltip1 StaticPopup1 UIErrorsFrame
GameMenuFrame SettingsPanel InterfaceOptionsFrame MacroFrame TalkingHeadFrame CinematicFrame
]]
local features = [[UnitHealth UnitHealthMax UnitPower UnitPowerMax UnitPowerType UnitPowerDisplayMod
UnitGetTotalAbsorbs UnitGetTotalHealAbsorbs UnitGetIncomingHeals UnitStagger UnitCastingInfo
GetComboPoints GetRuneCooldown GetRuneType GetTotemInfo UnitDetailedThreatSituation
UnitInVehicle GetVehicleUIIndicator IsMounted IsFlying UnitOnTaxi GetShapeshiftForm
GetPhysicalScreenSize GetCursorPosition InCombatLockdown GetFramerate debugprofilestop
RegisterStateDriver UnregisterStateDriver SecureHandlerWrapScript GetMouseFoci GetMouseFocus
C_NamePlate.GetNamePlates C_NamePlate.GetNamePlateForUnit C_UnitAuras.GetAuraDataByIndex
C_Traits.GetConfigInfo C_ClassTalents.GetActiveConfigID C_AddOns.IsAddOnLoaded
C_Timer.After C_EventUtils.IsEventValid C_Spell.GetSpellPowerCost GetSpellPowerCost]]
local addons = [[YiboCore YiboMail YiboTaskHub Plater Details Questie Cell DBM-Core BigWigs
Bartender4 Dominos Bagnon Grid2 ElvUI NDui EUI WeakAuras OmniCC ShadowedUnitFrames
Blizzard_AuctionUI Blizzard_AuctionHouseUI Blizzard_TradeSkillUI Blizzard_InspectUI]]
function ns.inventory()
    local s = ns.session
    s.api, s.plugins = {}, {}
    for name in (features .. " " .. ns.apis):gmatch("%S+") do
        local obj = _G
        for part in name:gmatch("[^.]+") do obj = obj and obj[part] end
        s.api[name] = type(obj) == "function"
    end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    for name in addons:gmatch("%S+") do
        local v = read(meta, name, "Version")
        local active = read(loaded, name)
        if active or v then s.plugins[name] = {loaded = active, version = v} end
    end
    s.toc = read(meta, "YiboUIProbe", "X-Yibo-Target")
    s.power = {}
    for key, id in pairs(Enum and Enum.PowerType or {}) do
        if type(id) == "number" and id >= 0 and id < 100 then s.power[key] = id end
    end
end

local function frameInfo(f)
    local parent = f.GetParent and f:GetParent()
    local anchor, relative, point, x, y = f:GetPoint(1)
    return {
        kind = f:GetObjectType(), parent = parent and parent:GetName(),
        anchor = anchor, relative = relative and relative:GetName(), point = point, x = x, y = y,
        width = f:GetWidth(), height = f:GetHeight(), scale = f:GetEffectiveScale(),
        protected = read(f.IsProtected, f), forbidden = read(f.IsForbidden, f),
        mouse = read(f.IsMouseEnabled, f), strata = read(f.GetFrameStrata, f),
        movable = read(f.IsMovable, f), alpha = read(f.GetAlpha, f),
        hasAtlas = type(f.SetAtlas)=="function", mouseOver = read(f.IsMouseOver, f),
        hasBackdrop = type(f.SetBackdrop)=="function", canInspectRegions = type(f.GetRegions)=="function",
        statusBar = type(f.SetStatusBarTexture)=="function", masking = type(f.CreateMaskTexture)=="function"
    }
end
function ns.scan(reason, full)
    local s = ns.session
    for name in (frames .. " " .. ns.frames):gmatch("%S+") do
        local f = _G[name]
        if f then
            local rec = s.frames[name]
            if not rec then
                rec = { first = reason, at = ns.elapsed(), opens = 0 }
                s.frames[name] = rec
            end
            local visible = read(f.IsVisible, f)
            local opened = visible and not rec.visible
            if opened then
                rec.opens = rec.opens + 1
                rec.lastOpen = ns.elapsed()
            elseif rec.visible and not visible then rec.lastClose = ns.elapsed() end
            rec.visible = visible
            if full or opened or not rec.base then
                local ok, info = pcall(frameInfo, f)
                if ok then
                    rec.base = rec.base or info
                    if opened and not rec.firstOpen then rec.firstOpen = info end
                    rec[InCombatLockdown() and "combat" or "latest"] = info
                else rec.unreadable = true end
            end
        end
    end
end

local peakAPI = { UNIT_ABSORB_AMOUNT_CHANGED = UnitGetTotalAbsorbs,
    UNIT_HEAL_PREDICTION = UnitGetIncomingHeals, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = UnitGetTotalHealAbsorbs }
function ns.peak(peaks,event)
    local value
    if event=="UNIT_HEALTH" then
        local hp, max = read(UnitHealth,"player"), read(UnitHealthMax,"player")
        if hp and max and max>0 then
            value = math.floor(hp*100/max)
            if peaks.minHP==nil or value<peaks.minHP then peaks.minHP=value end
        end
    else
        value=read(peakAPI[event],"player")
        if value and value>(peaks[event] or 0) then peaks[event]=value end
    end
end

local function unit(id)
    if not read(UnitExists, id) then return end
    local _, token = UnitPowerType(id)
    if id=="player" and issecretvalue then
        local state = ns.session.restrictions
        for _,key in ipairs({"UnitHealth","UnitHealthMax","UnitPower","UnitPowerMax","UnitGetTotalAbsorbs","UnitGetIncomingHeals","UnitGetTotalHealAbsorbs"}) do
            if _G[key] then
                local ok, value = pcall(_G[key],id)
                local result
                if not ok then result="error"
                elseif issecretvalue(value) then result="restricted"
                elseif value==nil then result="missing"
                else result="readable" end
                local tag = (InCombatLockdown() and "combat." or "rest.") .. key .. "." .. result
                state[tag] = (state[tag] or 0)+1
            end
        end
    end
    return { hp = read(UnitHealth,id), maxHP = read(UnitHealthMax,id), kind = token,
        value = read(UnitPower,id), max = read(UnitPowerMax,id), dead = read(UnitIsDeadOrGhost,id),
        shield = read(UnitGetTotalAbsorbs,id), healing = read(UnitGetIncomingHeals,id),
        healAbsorb = read(UnitGetTotalHealAbsorbs,id), casting = read(UnitCastingInfo,id) ~= nil,
        channel = read(UnitChannelInfo,id) ~= nil }
end
function ns.snapshot(reason)
    local s = ns.session
    local _, class = UnitClass("player")
    local _, instance = IsInInstance()
    local width, height
    if GetPhysicalScreenSize then width, height = GetPhysicalScreenSize() end
    local row = { at = ns.elapsed(), event = reason, combat = InCombatLockdown() or false,
        class = class, profile = ns.profile(), form = read(GetShapeshiftForm),
        mounted = read(IsMounted), flying = read(IsFlying), taxi = read(UnitOnTaxi,"player"),
        vehicle = read(UnitInVehicle,"player"), rest = read(IsResting), instance = instance,
        role = read(UnitGroupRolesAssigned,"player"), group = read(GetNumGroupMembers),
        same = read(UnitIsUnit,"target","focus"), scale = UIParent:GetEffectiveScale(),
        width = width, height = height, fps = read(GetFramerate), units = {}, powers = {},
        stagger = read(UnitStagger,"player"), combo = read(GetComboPoints,"player","target") }
    for id in ("player pet target targettarget focus focustarget pettarget vehicle boss1 arena1"):gmatch("%S+") do
        row.units[id] = unit(id)
    end
    for key, id in pairs(s.power) do
        local cap = read(UnitPowerMax, "player", id)
        if cap and cap > 0 then row.powers[key] = {cap, read(UnitPower,"player",id)} end
    end
    if class == "DEATHKNIGHT" and GetRuneCooldown then
        row.runes = {}
        for i=1,6 do
            local ok, start, duration, ready = pcall(GetRuneCooldown,i)
            if ok then row.runes[i] = { kind = read(GetRuneType,i), duration = duration, ready = ready } end
        end
    end
    if GetTotemInfo and class == "SHAMAN" then
        row.totems = {}
        for i=1,4 do
            local ok, active, _, _, duration = pcall(GetTotemInfo,i)
            if ok then row.totems[i] = {active = active, duration = duration} end
        end
    end
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and plates then row.plates = #plates end
    end
    if #s.samples >= 120 then table.remove(s.samples, 2) end
    if row.units.target then s.seen.target=true end
    if row.units.focus then s.seen.focus=true end
    if row.mounted then s.seen.mounted=true end
    if row.vehicle then s.seen.vehicle=true end
    s.firstByEvent = s.firstByEvent or {}
    if not s.firstByEvent[reason] then s.firstByEvent[reason] = row end
    s.samples[#s.samples+1] = row
end
