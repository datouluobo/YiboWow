local _, Addon = ...
if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end
Addon.setupCharacter = function() return UnitGUID("player") end
Addon.target = "Forever"
Addon.dbName = "YiboUIForeverDB"

-- Pass restricted values straight to native widgets, never through Lua arithmetic or formatting.
local function percent(label,reader,...)
    if not (label and label.SetFormattedText and reader and CurveConstants and CurveConstants.ScaleTo100) then return end
    local ok,value=pcall(reader,...)
    if ok and pcall(label.SetFormattedText,label,"%d%%",value) then return end
    label:SetText("")
end
function Addon.unitPercent(label,unit)
    percent(label,UnitHealthPercent,unit,true,CurveConstants and CurveConstants.ScaleTo100)
end
function Addon.updateHealth(bar)
    bar:SetMinMaxValues(0,UnitHealthMax("player"))
    bar:SetValue((UnitHealth("player")))
    percent(bar.valueLabel,UnitHealthPercent,"player",true,CurveConstants and CurveConstants.ScaleTo100)
end

function Addon.updatePower(bar)
    bar:SetMinMaxValues(0,UnitPowerMax("player"))
    bar:SetValue((UnitPower("player")))
    if UnitPowerType then
        percent(bar.valueLabel,UnitPowerPercent,"player",(UnitPowerType("player")),true,CurveConstants and CurveConstants.ScaleTo100)
    end
end

local function clock(bar,duration)
    bar:SetScript("OnUpdate",nil)
    if not bar.seconds then return end
    bar.seconds:SetText("")
    if not (type(duration)=="table" or type(duration)=="userdata") or
        (issecretvalue and issecretvalue(duration)) or not duration.GetRemainingDuration or not bar.seconds.SetFormattedText then return end
    local fmt=Addon.text("HUD_SECONDS")
    local elapsed=.1
    bar:SetScript("OnUpdate",function(self,dt)
        elapsed=elapsed+dt
        if elapsed<.1 then return end
        elapsed=0
        local ok,left=pcall(duration.GetRemainingDuration,duration)
        if not ok or not pcall(self.seconds.SetFormattedText,self.seconds,fmt,left) then self:SetScript("OnUpdate",nil) end
    end)
end

function Addon.cast(bar,unit)
    bar:SetScript("OnUpdate",nil)
    unit=unit or "player"
    local direction=Enum and Enum.StatusBarTimerDirection
    if not (direction and UnitCastingDuration and UnitChannelDuration and bar.SetTimerDuration) then return false end
    local duration=UnitCastingDuration(unit)
    if duration then
        bar.label:SetText((UnitCastingInfo(unit)))
        bar:SetTimerDuration(duration,nil,direction.ElapsedTime)
        clock(bar,duration)
        return true
    end
    duration=UnitChannelDuration(unit)
    if not duration then return false end
    bar.label:SetText((UnitChannelInfo(unit)))
    bar:SetTimerDuration(duration,nil,direction.RemainingTime)
    clock(bar,duration)
    return true
end

Addon.talentEvents={"PLAYER_SPECIALIZATION_CHANGED","ACTIVE_TALENT_GROUP_CHANGED","TRAIT_CONFIG_UPDATED"}
function Addon.talents()
    local config=C_ClassTalents and C_ClassTalents.GetActiveConfigID
    local active=config and config()
    local group=GetActiveTalentGroup and GetActiveTalentGroup()
    local spec=GetSpecialization and GetSpecialization()
    if issecretvalue then
        if issecretvalue(active) then active=nil end
        if issecretvalue(group) then group=nil end
        if issecretvalue(spec) then spec=nil end
    end
    local role=spec and GetSpecializationRole and GetSpecializationRole(spec)
    if issecretvalue and issecretvalue(role) then role=nil end
    return spec,group,role,active
end

function Addon.classSource(class,types)
    if class=="MAGE" and types.ArcaneCharges then return types.ArcaneCharges end
    return types[Addon.powerKeys[class]]
end

function Addon.comboValue()
    return UnitPower("player",Enum.PowerType.ComboPoints)
end

Addon.nativePanels={PlayerSpellsFrame="nativeCharacter",ProfessionsFrame="nativeTrade",AuctionHouseFrame="nativeTrade"}

function Addon.isCasting()
    return (UnitCastingDuration and UnitCastingDuration("player")) or (UnitChannelDuration and UnitChannelDuration("player"))
end

Addon.externalMeters={"EllesmereUIDamageMeters","Details"}
Addon.meterWindows={"EllesmereUIDMFrame1","DetailsBaseFrame1"}

Addon.trackerFrames={"ObjectiveTrackerFrame","WatchFrame"}

function Addon.watchRows() return Addon.modernWatchRows() end

function Addon.hasSession()
    return C_DamageMeter and C_DamageMeter.GetCombatSessionFromType and Enum.DamageMeterSessionType and Enum.DamageMeterType
end

function Addon.sessionRows(heal)
    local kind=heal and Enum.DamageMeterType.HealingDone or Enum.DamageMeterType.DamageDone
    local data=C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Current,kind)
    return data and data.combatSources
end
