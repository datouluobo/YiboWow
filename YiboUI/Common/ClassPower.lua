local _,ui=...
if not ui.target then return end

ui.powerKeys={ROGUE="ComboPoints",DRUID="ComboPoints",MONK="Chi",PALADIN="HolyPower",WARLOCK="SoulShards"}
local colors={
    MONK={.22,.94,.74},PALADIN={1,.82,.32},WARLOCK={.78,.49,1},
    PRIEST={.66,.54,1},MAGE={.36,.8,1},ROGUE={1,.64,.24},DRUID={1,.58,.2},
}
local runeColors={{.96,.3,.38},{.52,.9,.3},{.34,.79,1},{.77,.49,1}}
local function readable(v)
    return not (issecretvalue and issecretvalue(v)) and type(v)=="number"
end

function ui.shapePower(bar,key,width,height)
    local shape=key=="classic" and "Diamond" or key and key~="focus" and "Pearl"
    if shape and bar.CreateMaskTexture then
        if not bar.shapeMask then
            local mask=bar:CreateMaskTexture()
            mask:SetAllPoints(bar)
            bar.shapeMask=mask
            bar:GetStatusBarTexture():AddMaskTexture(mask)
            bar.base:AddMaskTexture(mask)
        end
        bar.shapeMask:SetTexture("Interface\\AddOns\\YiboUI\\Media\\"..shape..".tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        local side=math.min(width,height*1.55)
        bar:SetSize(side,side)
    else
        if bar.shapeMask then bar.shapeMask:SetTexture("Interface\\Buttons\\WHITE8X8") end
        bar:SetSize(width,height)
    end
end

local function segment(row,i,count,color)
    local bar=row.cells[i]
    if not bar then
        bar=CreateFrame("StatusBar",nil,row)
        bar:EnableMouse(false)
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        local bg=bar:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints(bar)
        bg:SetColorTexture(.045,.095,.13,.94)
        bar.base=bg
        row.cells[i]=bar
    end
    local step=(row.width+3)/count
    bar:ClearAllPoints()
    bar:SetPoint("CENTER",row,"CENTER",(i-(count+1)/2)*step,0)
    ui.shapePower(bar,count>1 and row.shapeKey or nil,step-3,10)
    bar:SetStatusBarColor(unpack(color))
    bar:Show()
    return bar
end

function ui.samplePower(parent,width)
    local row=CreateFrame("Frame",nil,parent)
    row:EnableMouse(false)
    row:SetSize(86,10)
    row:SetPoint("CENTER",parent,"CENTER",0,-30)
    row.cells,row.width={},width or 86
    for i=1,5 do
        local bar=segment(row,i,5,colors.MONK)
        bar:SetMinMaxValues(i-1,i)
        bar:SetValue(3)
    end
    return row
end

local function tick(bar)
    local elapsed=GetTime()-bar.start
    bar:SetValue(elapsed)
    if elapsed>=bar.duration then bar:SetScript("OnUpdate",nil) end
end

local function runes(row)
    if not GetRuneCooldown or not GetRuneType then return end
    for i=1,6 do
        local start,duration,ready=GetRuneCooldown(i)
        local kind=GetRuneType(i)
        if not readable(kind) or not runeColors[kind] or (issecretvalue and issecretvalue(ready)) or ready==nil then return end
        local bar=segment(row,i,6,runeColors[kind])
        if ready then
            bar:SetMinMaxValues(0,1)
            bar:SetValue(1)
        else
            if not readable(start) or not readable(duration) or duration<=0 then return end
            bar.start,bar.duration=start,duration
            bar:SetMinMaxValues(0,duration)
            bar:SetScript("OnUpdate",tick)
            tick(bar)
        end
    end
    row:Show()
end

local function clear(row)
    row:Hide()
    for _,bar in ipairs(row.cells) do bar:SetScript("OnUpdate",nil);bar:Hide() end
end

local function updateValues(row)
    local value
    if row.combo then value=ui.comboValue() else value=UnitPower("player",row.id) end
    if not (issecretvalue and issecretvalue(value)) and value==nil then clear(row);return end
    for i=1,row.count do row.cells[i]:SetValue(value) end
end

local function refresh(row,event)
    if event=="UNIT_POWER_UPDATE" and row.id and row:IsShown() then
        updateValues(row)
        return
    end
    row.id=nil
    clear(row)
    if UnitInVehicle and UnitInVehicle("player") then return end
    local class=row.class
    if class=="DEATHKNIGHT" then runes(row);return end
    local types=Enum and Enum.PowerType
    if not types then return end
    local id,continuous=ui.classSource(class,types)
    if not id then return end
    local primary=UnitPowerType("player")
    if issecretvalue and issecretvalue(primary) then return end
    if id==primary or (class=="DRUID" and primary~=types.Energy) then return end
    local max=UnitPowerMax("player",id)
    if not readable(max) or max<=0 then return end
    local count=continuous and 1 or max
    if count>10 or count%1~=0 then return end
    row.id,row.combo,row.count=id,id==types.ComboPoints,count
    -- Each native bar clips the same reading to its own interval, including restricted values.
    for i=1,count do
        local bar=segment(row,i,count,colors[class])
        bar:SetMinMaxValues(i-1,continuous and max or i)
    end
    row:Show()
    updateValues(row)
end

function ui.classPower(enabled)
    local row=ui.classRow
    if row then row:UnregisterAllEvents();clear(row) end
    if not enabled then return end
    local _,class=UnitClass("player")
    if not colors[class] and class~="DEATHKNIGHT" then return end
    if not row then
        row=CreateFrame("Frame",nil,UIParent)
        row:EnableMouse(false)
        row.cells={}
        row:SetScript("OnEvent",refresh)
        ui.classRow=row
    end
    row.class=class
    row.shapeKey=ui.db.edges and ui.db.edges.complete and ui.db.preset or nil
    row.width=ui.place(row,"classBar")
    row:RegisterEvent("PLAYER_ENTERING_WORLD")
    if class=="DRUID" then row:RegisterEvent("UPDATE_SHAPESHIFT_FORM") end
    if class=="ROGUE" or class=="DRUID" then row:RegisterEvent("PLAYER_TARGET_CHANGED") end
    for _,event in ipairs(ui.talentEvents) do pcall(row.RegisterEvent,row,event) end
    for _,event in ipairs({"UNIT_DISPLAYPOWER","UNIT_ENTERED_VEHICLE","UNIT_EXITED_VEHICLE"}) do
        row:RegisterUnitEvent(event,"player")
    end
    if class=="DEATHKNIGHT" then
        for _,event in ipairs({"RUNE_POWER_UPDATE","RUNE_TYPE_UPDATE"}) do pcall(row.RegisterEvent,row,event) end
    else
        row:RegisterUnitEvent("UNIT_MAXPOWER","player")
        row:RegisterUnitEvent("UNIT_POWER_UPDATE","player")
    end
    refresh(row)
end
