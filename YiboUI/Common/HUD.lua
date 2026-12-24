local _,ui=...
if not ui.target then return end
local t=ui.text
local function public(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end
ui.publicValue=public

function ui.hudLabel(parent,align)
    local theme=ui.core.UITheme
    local label=theme:CreateText(parent,theme.Font.body,theme.Colors.text,align or "LEFT")
    label:SetWordWrap(false)
    if label.SetMaxLines then label:SetMaxLines(1) end
    return label
end

function ui.hudPanel(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:EnableMouse(false)
    f.bg=f:CreateTexture(nil,"BACKGROUND")
    f.bg:SetAllPoints(f)
    f.rule=f:CreateTexture(nil,"ARTWORK")
    f.rule:SetPoint("TOPLEFT",f,"TOPLEFT",0,0)
    f.rule:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0)
    f.rule:SetHeight(2)
    f.edge=f:CreateTexture(nil,"ARTWORK")
    f.edge:SetPoint("TOPLEFT",f,"TOPLEFT",0,0)
    f.edge:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",0,0)
    f.edge:SetWidth(2)
    return f
end

function ui.tintPanel(f,key)
    local c=ui.presets[key].colors
    f.bg:SetColorTexture(c.bg[1],c.bg[2],c.bg[3],.99)
    f.rule:SetColorTexture(unpack(c.accent))
    f.edge:SetColorTexture(unpack(key=="immersive" and {.84,.25,.13,1} or c.line))
end

local function unitData(f,event)
    local unit=f.unit
    if not unit or not UnitExists(unit) then
        f.name:SetText("")
        f.percent:SetText("")
        f.health:SetValue(0)
        if f.cast then f.cast:Hide();f.cast:SetScript("OnUpdate",nil) end
        if f.sub then f.sub:SetText("");f.aura:SetText("") end
        if f.badge then f.badge:SetText("") end
        if f.power then f.power:SetValue(0) end
        return
    end
    if not event or event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" then
        f.health:SetMinMaxValues(0,UnitHealthMax(unit))
        f.health:SetValue((UnitHealth(unit)))
        ui.unitPercent(f.percent,unit)
    end
    if not event or event=="UNIT_NAME_UPDATE" or event=="UNIT_CLASSIFICATION_CHANGED" then
        f.name:SetText((UnitName(unit)))
        if f.portrait and f.portrait:IsShown() then SetPortraitTexture(f.portrait,unit) end
        if f.badge then
            local rank=UnitClassification and public(UnitClassification(unit))
            f.badge:SetText(unit=="focus" and t("HUD_FOCUS") or
                (rank=="elite" or rank=="rareelite" or rank=="worldboss") and t("HUD_ELITE") or "")
        end
    end
    if f.power and (not event or event=="UNIT_POWER_UPDATE" or event=="UNIT_MAXPOWER" or event=="UNIT_DISPLAYPOWER") then
        f.power:SetMinMaxValues(0,UnitPowerMax(unit))
        f.power:SetValue((UnitPower(unit)))
    end
    if f.cast and (not event or event:find("^UNIT_SPELLCAST_")) then
        f.cast:SetShown(ui.cast(f.cast,unit))
    end
    if f.sub and (not event or event=="UNIT_TARGET") then
        f.sub:SetText((UnitName(unit.."target")))
    end
    if f.aura and (not event or event=="UNIT_AURA") then
        f.aura:SetText("")
        local read=C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
        if read then
            local ok,a=pcall(read,unit,1,"HARMFUL")
            if ok and a then
                local count=public(a.applications)
                if count and count>1 and f.aura.SetFormattedText then
                    f.aura:SetFormattedText("%s x%d",a.name,count)
                else f.aura:SetText(a.name) end
            end
        end
    end
end

local function dispatch(f,event)
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_FOCUS_CHANGED" or event=="PLAYER_ENTERING_WORLD"
        or event=="GROUP_ROSTER_UPDATE" or event=="INSTANCE_ENCOUNTER_ENGAGE_UNIT" then event=nil end
    unitData(f,event)
end

local function card(parent,compact)
    local f=ui.hudPanel(parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(parent:GetFrameLevel()+(compact and 1 or 9))
    f.health=ui.horizontal(f,.13,.54,.48)
    local health=f.health
    health:SetPoint("TOPLEFT",f,"TOPLEFT",6,compact and -3 or -24)
    health:SetPoint("TOPRIGHT",f,"TOPRIGHT",-6,compact and -3 or -24)
    if compact then health:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",6,3) else health:SetHeight(10) end
    health.trim:Hide()
    health:Show()
    local line=compact and health or f
    f.name=ui.hudLabel(line)
    f.percent=ui.hudLabel(line,"RIGHT")
    f.percent:SetPoint("RIGHT",line,compact and "RIGHT" or "TOPRIGHT",-8,compact and 0 or -13)
    f.name:SetPoint("LEFT",line,compact and "LEFT" or "TOPLEFT",8,compact and 0 or -13)
    f.name:SetPoint("RIGHT",f.percent,"LEFT",compact and -5 or -48,0)
    f.percent:SetWidth(compact and 46 or 52)
    if compact and parent:GetWidth()<128 then
        f.name:ClearAllPoints()
        f.name:SetPoint("LEFT",line,"LEFT",4,0)
        f.name:SetPoint("RIGHT",line,"RIGHT",-4,0)
        f.percent:Hide()
    end
    if not compact then
        f.badge=ui.hudLabel(f,"RIGHT")
        f.badge:SetPoint("RIGHT",f.percent,"LEFT",-5,0)
        f.power=ui.horizontal(f,.28,.47,.87)
        f.power:SetPoint("TOPLEFT",health,"BOTTOMLEFT",0,-1)
        f.power:SetPoint("TOPRIGHT",health,"BOTTOMRIGHT",0,-1)
        f.power:SetHeight(4)
        f.power.trim:Hide()
        f.power:Show()
        f.cast=ui.horizontal(f,.66,.31,.13)
        f.cast:SetPoint("TOPLEFT",health,"BOTTOMLEFT",0,-7)
        f.cast:SetPoint("TOPRIGHT",health,"BOTTOMRIGHT",0,-7)
        f.cast:SetHeight(19)
        f.cast.trim:Hide()
        ui.castClock(f.cast)
        if parent:GetHeight()>=78 then
            local title=ui.hudLabel(f)
            title:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",8,3)
            title:SetText(t("HUD_TARGET"))
            f.sub=ui.hudLabel(f,"RIGHT")
            f.sub:SetPoint("LEFT",title,"RIGHT",6,0)
            f.sub:SetPoint("RIGHT",f,"BOTTOM",16,11)
            f.aura=ui.hudLabel(f,"RIGHT")
            f.aura:SetPoint("LEFT",f,"BOTTOM",21,11)
            f.aura:SetPoint("RIGHT",f,"BOTTOMRIGHT",-8,11)
            f.aura:SetTextColor(.98,.72,.45)
        end
    end
    if compact then
        f:SetScript("OnUpdate",function(self,dt)
            self.check=(self.check or 0)+dt
            if self.check<.2 then return end
            self.check=0
            local current=public(parent.unit)
            if current and current~=self.unit then self:Hide() end
        end)
    end
    f:SetScript("OnEvent",dispatch)
    f:SetScript("OnShow",function(self) unitData(self) end)
    return f
end

local function release(f)
    f:UnregisterAllEvents()
    if f.cast then f.cast:SetScript("OnUpdate",nil) end
    f.unit=nil
    f:Hide()
end

local function bind(f,unit)
    if f.unit~=unit then
        release(f)
        f.unit=unit
        local function listen(event) f:RegisterUnitEvent(event,unit) end
        for _,event in ipairs({"UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_NAME_UPDATE"}) do listen(event) end
        if f.aura then listen("UNIT_AURA") end
        if f.cast then
            for _,event in ipairs({"UNIT_POWER_UPDATE","UNIT_MAXPOWER","UNIT_DISPLAYPOWER","UNIT_TARGET","UNIT_CLASSIFICATION_CHANGED"}) do listen(event) end
            for _,suffix in ipairs({"START","STOP","DELAYED","INTERRUPTED","FAILED","CHANNEL_START","CHANNEL_UPDATE","CHANNEL_STOP"}) do
                listen("UNIT_SPELLCAST_"..suffix)
            end
        end
        f:RegisterEvent("PLAYER_ENTERING_WORLD")
        if unit=="target" then f:RegisterEvent("PLAYER_TARGET_CHANGED")
        elseif unit=="focus" then f:RegisterEvent("PLAYER_FOCUS_CHANGED")
        elseif unit:match("^boss") then f:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
        else f:RegisterEvent("GROUP_ROSTER_UPDATE") end
    end
    unitData(f)
    f:Show()
end

-- Native unit buttons own all secure clicks. The child has no hit region.
function ui.unitCards(state,preset,full)
    state.cards=state.cards or {}
    local live={}
    local function attach(parent,unit,compact)
        if not parent or (parent.IsForbidden and parent:IsForbidden()) or not parent.GetFrameLevel
            or parent:GetWidth()<(compact and 54 or 126) or parent:GetHeight()<(compact and 18 or 61) then return end
        local f=state.cards[parent]
        if not f then f=card(parent,compact);state.cards[parent]=f end
        live[parent]=true
        ui.tintPanel(f,preset)
        if unit=="player" and SetPortraitTexture then
            if preset=="classic" and not f.portrait then
                f.portrait=f:CreateTexture(nil,"ARTWORK")
                f.portrait:SetSize(34,34)
                f.portrait:SetPoint("TOPLEFT",f,"TOPLEFT",4,-4)
            end
            if f.portrait then
                f.portrait:SetShown(preset=="classic")
                local x=preset=="classic" and 42 or 6
                f.name:ClearAllPoints()
                f.name:SetPoint("LEFT",f,"TOPLEFT",x+2,-13)
                f.name:SetPoint("RIGHT",f.percent,"LEFT",-4,0)
                f.health:ClearAllPoints()
                f.health:SetPoint("TOPLEFT",f,"TOPLEFT",x,-24)
                f.health:SetPoint("TOPRIGHT",f,"TOPRIGHT",-6,-24)
            end
        end
        local _,class=UnitClass(unit)
        local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[public(class)]
        if unit=="target" or unit:match("^boss") then f.health:SetStatusBarColor(.81,.33,.18)
        elseif c then f.health:SetStatusBarColor(c.r*.75,c.g*.75,c.b*.75)
        else f.health:SetStatusBarColor(.13,.55,.47) end
        bind(f,unit)
    end
    if full then
        for _,id in ipairs({"TARGET","FOCUS","PLAYER"}) do
            local held=state.held[id]
            if held then attach(held.frame,id:lower(),false) end
        end
        if state.held.BOSS then
            for n=1,8 do
                local b=_G["Boss"..n.."TargetFrame"]
                if b then attach(b,"boss"..n,true) end
            end
        end
        local party=state.held.PARTY
        if party then
            if not state.partyTitle then
                local title=ui.hudPanel(UIParent)
                title:SetHeight(21)
                title.label=ui.hudLabel(title)
                title.label:SetPoint("LEFT",title,"LEFT",8,0)
                state.partyTitle=title
            end
            local title=state.partyTitle
            title:ClearAllPoints()
            title:SetPoint("BOTTOMLEFT",party.frame,"TOPLEFT",0,3)
            title:SetWidth(math.max(118,party.frame:GetWidth()))
            ui.tintPanel(title,preset)
            local n=GetNumGroupMembers and GetNumGroupMembers()
            title.label:SetText(t("HUD_PARTY")..(n and ("    "..n.." / 5") or ""))
            title:Show()
            local function member(b)
                if not b or (b.IsForbidden and b:IsForbidden()) then return end
                local unit=public(b.unit)
                if type(unit)=="string" and (unit=="player" or unit:match("^party%d$")) then attach(b,unit,true) end
            end
            for i=1,5 do
                member(_G["CompactPartyFrameMember"..i])
                member(_G["PartyMemberFrame"..i])
                member(party.frame["MemberFrame"..i])
            end
            if party.frame.GetChildren then
                for _,child in ipairs({party.frame:GetChildren()}) do member(child) end
            end
        end
    end
    if state.partyTitle and not (full and state.held.PARTY) then state.partyTitle:Hide() end
    if full and state.held.RAID then
        for i=1,40 do
            local b=_G["CompactRaidFrame"..i]
            if b and not (b.IsForbidden and b:IsForbidden()) then
                local unit=public(b.unit)
                if type(unit)=="string" and unit:match("^raid%d+$") then attach(b,unit,true) end
            end
        end
    end
    for owner,f in pairs(state.cards) do if not live[owner] and f.unit then release(f) end end
end

function ui.modernWatchRows()
    local log=C_QuestLog
    if not (log and log.GetNumQuestWatches and log.GetQuestIDForQuestWatchIndex and log.GetTitleForQuestID and log.GetQuestObjectives) then return end
    local list={}
    for i=1,log.GetNumQuestWatches() do
        local id=log.GetQuestIDForQuestWatchIndex(i)
        local title=id and log.GetTitleForQuestID(id)
        if title then
            list[#list+1]={text=title,title=true,id=id}
            for _,o in ipairs(log.GetQuestObjectives(id) or {}) do
                if o.text then list[#list+1]={text=o.text,done=o.finished} end
            end
        end
    end
    return list
end

