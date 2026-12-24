local name, ui = ...
if not ui.target then return end

local white = "Interface\\Buttons\\WHITE8X8"
function ui.arcTrack(parent, side, size, x, y, color)
    local bar = CreateFrame("StatusBar",nil,parent)
    bar:EnableMouse(false)
    bar:SetSize(size/4,size)
    bar:SetPoint("CENTER", parent,"CENTER",x,y)
    bar:SetOrientation("VERTICAL")
    bar:SetStatusBarTexture(white)
    bar:SetStatusBarColor(unpack(color))
    local bg=bar:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetColorTexture(.02,.046,.065,.85)
    local mask=bar:CreateMaskTexture()
    mask:SetAllPoints(bar)
    mask:SetTexture("Interface\\AddOns\\"..name.."\\Media\\"..side..".tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    bar:GetStatusBarTexture():AddMaskTexture(mask)
    bg:AddMaskTexture(mask)
    return bar
end

local function refresh(root, event, unit)
    if event=="PLAYER_ENTERING_WORLD" then event,unit=nil,nil end
    if unit and unit ~= "player" then return end
    if not event or event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" then
        if root.showLife then
            ui.updateHealth(root.life)
        end
    end
    if root.showPower and event~="UNIT_HEALTH" and event~="UNIT_MAXHEALTH" then
        ui.updatePower(root.power)
    end
end

local function build(root,arc)
    root:EnableMouse(false)
    root:SetSize(400,320)
    root:SetPoint("CENTER",UIParent,"CENTER",0,0)
    if arc then
        root.life=ui.arcTrack(root,"Left",240,-124.2,0,{.10,.87,.62})
        root.power=ui.arcTrack(root,"Right",240,124.2,0,{1,.7,.18})
    else
        root.life=ui.horizontal(root,.1,.68,.48)
        root.power=ui.horizontal(root,.22,.55,.92)
    end
    for _,bar in ipairs({root.life,root.power}) do
        local life=bar==root.life
        if not arc then
            bar.valueLabel=bar.label
        else
            local theme=ui.core.UITheme
            local label=theme:CreateText(bar,theme.Font.body,theme.Colors.text,life and "RIGHT" or "LEFT")
            label:SetPoint(life and "RIGHT" or "LEFT",bar,life and "LEFT" or "RIGHT",life and -4 or 4,0)
            bar.valueLabel=label
        end
    end
    root:SetScript("OnEvent",refresh)
end

local bounds = {gap={65,290},offset={-100,150},size={120,320}}
local slots = {both={"life","power"},life={"life"},power={"power"},
    center={"life","power","classBar","castBar"},classBar={"classBar"},castBar={"castBar"},targetBar={"targetBar"}}

local function place(root)
    for _,id in ipairs(slots.both) do
        local bar=root[id]
        ui.place(bar,id)
        if ui.db.edges and ui.db.edges.complete then
            local c=ui.presets[ui.db.preset].colors
            bar.valueLabel:SetTextColor(unpack(c.accent))
            if not bar.caption then
                bar.caption=ui.hudLabel(bar,"CENTER")
                if ui.isArc() then
                    bar.caption:SetPoint("TOP",bar.valueLabel,"BOTTOM",0,-2)
                else
                    bar.caption:SetPoint("BOTTOMLEFT",bar,"TOPLEFT",8,3)
                    bar.mat=bar:CreateTexture(nil,"BACKGROUND",nil,-7)
                    bar.mat:SetPoint("TOPLEFT",bar,"TOPLEFT",-6,24)
                    bar.mat:SetPoint("BOTTOMRIGHT",bar,"BOTTOMRIGHT",6,-7)
                end
            end
            if bar.mat then bar.mat:SetColorTexture(unpack(c.bg));bar.mat:Show() end
            if id=="life" and not ui.isArc() then bar.caption:SetText((UnitName("player")))
            else bar.caption:SetText(ui.text("DEMO_"..id)) end
            bar.caption:Show()
            if not ui.isArc() then
                if id=="life" then bar:SetStatusBarColor(.08,.62,.50,.95)
                else bar:SetStatusBarColor(.83,.55,.15,.95) end
            end
        else
            if bar.caption then bar.caption:Hide() end
            if bar.mat then bar.mat:Hide() end
            bar.valueLabel:SetTextColor(unpack(ui.core.UITheme.Colors.text))
            if not ui.isArc() then
                if id=="life" then bar:SetStatusBarColor(.1,.68,.48,.92)
                else bar:SetStatusBarColor(.22,.55,.92,.92) end
            end
        end
    end
end

function ui.adjust(scope,key,delta,draft)
    local layout=draft or ui.db.layout or {}
    if key then
        -- Clamp one common delta so a group move never erases individual offsets.
        for _,id in ipairs(slots[scope]) do
            local lo,hi=unpack(bounds[key])
            if not ui.position(id,layout).gap then
                if key=="size" then lo,hi=80,420
                elseif id=="targetBar" then lo,hi=15,220
                else lo,hi=-30,350 end
            end
            local v=ui.position(id,layout)[key]
            delta=math.min(hi-v,math.max(lo-v,delta))
        end
    end
    for _,id in ipairs(slots[scope]) do
        if key then
            local base=ui.position(id,{})
            local pos=layout[id] or {gap=base.gap,offset=base.offset,size=base.size}
            pos[key]=pos[key]+delta
            layout[id]=pos
        else
            layout[id]=nil
        end
    end
    if draft then return end
    ui.db.layout=layout
    if ui.hud then place(ui.hud) end
    ui.indicators(not ui.store.paused and not ui.store.disabled and (ui.db.mode=="focus" or ui.db.mode=="mixed"))
end

function ui.apply()
    local db,theme=ui.db,ui.core.UITheme
    local mode=(ui.store.paused or ui.store.disabled) and "off" or db.mode
    if mode=="off" then
        theme:FollowPalette(name,nil)
    else
        local key=mode=="theme" and db.themePreset or db.preset or "focus"
        theme:FollowPalette(name,ui.presets[key].palette)
    end
    local life=mode=="focus" or (mode=="mixed" and db.life)
    local power=mode=="focus" or (mode=="mixed" and db.power)
    local root=ui.hud
    if root then root:UnregisterAllEvents(); root:Hide() end
    local arc=ui.isArc()
    root=arc and ui.arcs or nil
    if not arc then root=ui.bars end
    ui.hud=root
    ui.nativeTheme(mode~="off" and db.nativeTheme==true)
    local enabled=mode=="focus" or mode=="mixed"
    ui.manageEdges(enabled)
    ui.indicators(enabled)
    if not life and not power then
        ui.scenes(enabled,false)
        return
    end
    if not root then
        root=CreateFrame("Frame",nil,UIParent)
        root:Hide()
        if not pcall(build,root,arc) then
            ui.scenes(enabled,false)
            ui.core:Print(ui.text("MASK_ERROR"))
            return
        end
        if arc then ui.arcs=root else ui.bars=root end
        ui.hud=root
    end
    place(root)
    root.showLife,root.showPower=life,power
    root.life:SetShown(life)
    root.power:SetShown(power)
    root:RegisterEvent("PLAYER_ENTERING_WORLD")
    if life then
        root:RegisterUnitEvent("UNIT_HEALTH","player")
        root:RegisterUnitEvent("UNIT_MAXHEALTH","player")
    end
    if power then
        root:RegisterUnitEvent("UNIT_POWER_UPDATE","player")
        root:RegisterUnitEvent("UNIT_MAXPOWER","player")
        root:RegisterUnitEvent("UNIT_DISPLAYPOWER","player")
    end
    refresh(root)
    root:Show()
    ui.scenes(true,power)
end
