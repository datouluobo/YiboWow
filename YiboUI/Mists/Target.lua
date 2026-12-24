local _, Addon = ...
if type(WOW_PROJECT_MISTS_CLASSIC) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_MISTS_CLASSIC then return end
Addon.target = "Mists"
Addon.dbName = "YiboUIMistsDB"

-- Only this target has verified numeric player readings in and out of combat.
function Addon.updateHealth(bar)
    local maximum,current=UnitHealthMax("player"),UnitHealth("player")
    bar:SetMinMaxValues(0,maximum)
    bar:SetValue(current)
    bar.valueLabel:SetText(maximum>0 and string.format("%.0f%%",100*current/maximum) or "")
end

function Addon.updatePower(bar)
    local maximum,current=UnitPowerMax("player"),UnitPower("player")
    bar:SetMinMaxValues(0,maximum)
    bar:SetValue(current)
    bar.valueLabel:SetText(maximum>0 and tostring(current) or "")
end

local function progress(bar)
    local now=GetTime()
    if now>=bar.ends then
        bar:SetScript("OnUpdate",nil)
        bar:Hide()
        return
    end
    bar:SetValue(bar.channel and bar.ends-now or now-bar.starts)
end

function Addon.cast(bar)
    bar:SetScript("OnUpdate",nil)
    local spell,_,_,startMS,endMS=UnitCastingInfo("player")
    local channel=not spell
    if channel then spell,_,_,startMS,endMS=UnitChannelInfo("player") end
    if not spell then return false end
    bar.starts,bar.ends,bar.channel=startMS/1000,endMS/1000,channel
    bar.label:SetText(spell)
    bar:SetMinMaxValues(0,bar.ends-bar.starts)
    if bar.ends<=GetTime() then return false end
    bar:SetScript("OnUpdate",progress)
    progress(bar)
    return true
end

Addon.talentEvents={"PLAYER_SPECIALIZATION_CHANGED","ACTIVE_TALENT_GROUP_CHANGED"}
function Addon.talents()
    local api=C_SpecializationInfo or {}
    local get=api.GetSpecialization or GetSpecialization
    local role=api.GetSpecializationRole or GetSpecializationRole
    local group=api.GetActiveSpecGroup or GetActiveSpecGroup
    local spec=get and get()
    return spec,group and group(),spec and role and role(spec)
end

function Addon.classSource(class,types)
    if class=="PRIEST" then return types.ShadowOrbs end
    if class=="WARLOCK" then
        local spec=Addon.talents()
        if spec==2 then return types.DemonicFury,true end
        if spec==3 then return types.BurningEmbers,true end
        if spec~=1 then return end
    end
    return types[Addon.powerKeys[class]]
end

function Addon.comboValue()
    if GetComboPoints then return GetComboPoints("player","target") end
    return UnitPower("player",Enum.PowerType.ComboPoints)
end

Addon.nativePanels={PlayerTalentFrame="nativeCharacter",SpellBookFrame="nativeCharacter",
    TradeSkillFrame="nativeTrade",AuctionFrame="nativeTrade"}

function Addon.isCasting()
    return UnitCastingInfo("player") or UnitChannelInfo("player")
end

Addon.meterWindows={"DetailsBaseFrame1"}

Addon.trackerFrames={"WatchFrame","ObjectiveTrackerFrame"}
