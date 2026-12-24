local _,ui=...
if not ui.target then return end

function ui.horizontal(parent,r,g,b)
    local bar=CreateFrame("StatusBar",nil,parent)
    bar:Hide()
    bar:EnableMouse(false)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(r,g,b,.92)
    local bg=bar:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetColorTexture(.025,.053,.077,.94)
    local rule=bar:CreateTexture(nil,"OVERLAY")
    rule:SetPoint("TOPLEFT",bar,"TOPLEFT",0,0)
    rule:SetPoint("TOPRIGHT",bar,"TOPRIGHT",0,0)
    rule:SetHeight(2)
    bar.trim=rule
    local theme=ui.core.UITheme
    bar.label=theme:CreateText(bar,theme.Font.body,theme.Colors.text,"CENTER")
    bar.label:SetPoint("LEFT",bar,"LEFT",6,0)
    bar.label:SetPoint("RIGHT",bar,"RIGHT",-6,0)
    return bar
end

function ui.castClock(bar)
    if bar.seconds then return end
    bar.seconds=ui.hudLabel(bar,"RIGHT")
    bar.seconds:SetPoint("RIGHT",bar,"RIGHT",-5,0)
    bar.seconds:SetWidth(52)
    bar.label:ClearAllPoints()
    bar.label:SetPoint("LEFT",bar,"LEFT",5,0)
    bar.label:SetPoint("RIGHT",bar.seconds,"LEFT",-3,0)
end

local function target(bar)
    if not UnitExists("target") then bar:Hide();return end
    bar.label:SetText((UnitName("target")))
    bar:SetMinMaxValues(0,UnitHealthMax("target"))
    bar:SetValue((UnitHealth("target")))
    bar:Show()
end

local function casting(bar)
    bar:SetShown(ui.cast(bar))
end

local function stop(bar)
    if not bar then return end
    bar:UnregisterAllEvents()
    bar:SetScript("OnUpdate",nil)
    bar:Hide()
end

function ui.targetIndicator(enabled)
    stop(ui.targetBar)
    if enabled and ui.db.targetBar and not (ui.db.edges and ui.db.edges.complete and select(2,ui.edgeSource("TARGET"))=="OTHER_OWNER") and not (ui.edges and ui.edges.held.TARGET) then
        local bar=ui.targetBar or ui.horizontal(UIParent,.18,.44,.52)
        ui.targetBar=bar
        ui.place(bar,"targetBar")
        bar:SetScript("OnEvent",target)
        bar:RegisterEvent("PLAYER_TARGET_CHANGED")
        bar:RegisterEvent("PLAYER_ENTERING_WORLD")
        for _,event in ipairs({"UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_NAME_UPDATE"}) do
            bar:RegisterUnitEvent(event,"target")
        end
        target(bar)
    end
end

function ui.indicators(enabled)
    ui.classPower(enabled and ui.db.classBar and not ui.retained("RESOURCE"))
    ui.targetIndicator(enabled)
    stop(ui.castBar)
    if enabled and ui.db.castBar then
        local bar=ui.castBar or ui.horizontal(UIParent,.09,.49,.54)
        ui.castBar=bar
        ui.castClock(bar)
        ui.place(bar,"castBar")
        bar:SetScript("OnEvent",casting)
        for _,suffix in ipairs({"START","STOP","DELAYED","INTERRUPTED","FAILED","CHANNEL_START","CHANNEL_UPDATE","CHANNEL_STOP"}) do
            bar:RegisterUnitEvent("UNIT_SPELLCAST_"..suffix,"player")
        end
        bar:RegisterEvent("PLAYER_ENTERING_WORLD")
        casting(bar)
    end
end
