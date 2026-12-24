local _, Addon = ...
if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end
Addon.target = "Forever"
Addon.dbName = "YiboUIForeverDB"

-- Never compare, format or persist restricted values.
function Addon.updateHealth(bar)
    bar:SetMinMaxValues(0,UnitHealthMax("player"))
    bar:SetValue((UnitHealth("player")))
end

function Addon.updatePower(bar)
    bar:SetMinMaxValues(0,UnitPowerMax("player"))
    bar:SetValue((UnitPower("player")))
end

function Addon.cast(bar)
    local direction=Enum and Enum.StatusBarTimerDirection
    if not (direction and UnitCastingDuration and UnitChannelDuration and bar.SetTimerDuration) then return false end
    local duration=UnitCastingDuration("player")
    if duration then
        bar.label:SetText((UnitCastingInfo("player")))
        bar:SetTimerDuration(duration,nil,direction.ElapsedTime)
        return true
    end
    duration=UnitChannelDuration("player")
    if not duration then return false end
    bar.label:SetText((UnitChannelInfo("player")))
    bar:SetTimerDuration(duration,nil,direction.RemainingTime)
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

Addon.meterWindows={"EllesmereUIDMFrame1","DetailsBaseFrame1"}

Addon.trackerFrames={"ObjectiveTrackerFrame","WatchFrame"}
