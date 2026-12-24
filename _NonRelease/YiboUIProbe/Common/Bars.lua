local addon, ns = ...
if not ns.target then return end

local root, title, bars, startTime, nextUpdate
local clip, mineBar, otherBar
local setupFailed = {}
local function addBar(id, x, y, w, h, color, side)
    local b = CreateFrame("StatusBar",nil,root)
    bars[id] = b
    b:SetSize(w,h)
    b:SetPoint("CENTER",root,"CENTER",x,y)
    b:EnableMouse(false)
    b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    b:SetStatusBarColor(unpack(color))
    local bg = b:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(b)
    bg:SetColorTexture(.025,.045,.065,.85)
    if side then
        b:SetOrientation("VERTICAL")
        -- Keep the mask fixed to the full bar, even as the fill texture shrinks.
        local mask = b:CreateMaskTexture()
        mask:SetAllPoints(b)
        mask:SetTexture("Interface\\AddOns\\"..addon.."\\"..side..".tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        b:GetStatusBarTexture():AddMaskTexture(mask)
        bg:AddMaskTexture(mask)
    end
end

local function segment(previous,r,g,b)
    local bar = CreateFrame("StatusBar",nil,clip)
    bar:EnableMouse(false)
    bar:SetSize(60,240)
    bar:SetOrientation("VERTICAL")
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(r,g,b,.86)
    bar:SetPoint("BOTTOMLEFT",previous:GetStatusBarTexture(),"TOPLEFT",0,0)
    -- Only the segment moves. Its mask stays on the health track.
    local mask = bar:CreateMaskTexture()
    mask:SetAllPoints(bars.Left)
    mask:SetTexture("Interface\\AddOns\\"..addon.."\\Left.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    bar:GetStatusBarTexture():AddMaskTexture(mask)
    return bar
end

local function buildPrediction()
    clip = CreateFrame("Frame",nil,root)
    clip:Hide()
    clip:EnableMouse(false)
    clip:SetAllPoints(bars.Left)
    clip:SetClipsChildren(true)
    mineBar = segment(bars.Left,.76,1,.48)
    otherBar = segment(mineBar,.25,.87,1)
end

local function build()
    root = CreateFrame("Frame",nil,UIParent)
    root:SetSize(430,360)
    root:SetPoint("CENTER",UIParent,"CENTER",0,0)
    root:EnableMouse(false)
    title = root:CreateFontString(nil,"OVERLAY","GameFontNormal")
    title:SetPoint("CENTER",root,"CENTER",0,190)
    bars = {}
    local life, power = {.1,.87,.62}, {1,.7,.18}
    addBar("health",0,160,260,10,life)
    addBar("power",0,144,260,9,power)
    addBar("shield",0,171,260,4,{.25,.75,1})
    addBar("incoming",0,133,260,4,{.82,1,.54})
    for _,side in ipairs({"Left","Right","Shield"}) do
        local ok = pcall(addBar,side,side=="Shield" and -135.2 or side=="Left" and -124.2 or 124.2,0,60,240,
            side=="Shield" and {.25,.75,1} or side=="Left" and life or power,side)
        if not ok then
            setupFailed[side] = true
            -- A failed mask must not leave an unmasked rectangle over the game.
            if bars[side] then bars[side]:Hide(); bars[side]=nil end
        end
    end
    if bars.Left and not pcall(buildPrediction) then setupFailed.prediction=true end
end

function ns.closeBars()
    if root then root:Hide() end
    ns.barsActive = nil
end

function ns.startBars()
    if not root then build() end
    root:Show()
    startTime, nextUpdate = GetTime(),0
    ns.barsActive = true
    local s = ns.session
    s.bars = s.bars or { attempts=0, accepted={}, failed={}, phases={} }
    s.bars.attempts = s.bars.attempts+1
    s.bars.setupFailed = setupFailed
    s.bars.predictionMode = ns.predictionMode
    s.bars.leftMask, s.bars.rightMask = bars.Left~=nil, bars.Right~=nil
end

local samples = {
    {hp=50,power=25,shield=0,mine=20,others=15},
    {hp=60,power=75,shield=10,mine=15,others=35},
    {hp=19,power=100,shield=25,mine=0,others=0},
}

local function prediction(sample)
    local mine, others, maximum
    if sample then
        mine, others, maximum = sample.mine, sample.others, 100
    else
        mine, others = ns.predict()
        maximum = UnitHealthMax("player")
    end
    mineBar:SetMinMaxValues(0,maximum)
    otherBar:SetMinMaxValues(0,maximum)
    mineBar:SetValue(mine)
    otherBar:SetValue(others)
end

local function render(b, phase, id)
    if id=="Shield" then id="shield" end
    local sample = samples[phase]
    if sample then
        local value = (id=="health" or id=="Left") and sample.hp or sample.power
        if id=="incoming" then value=sample.mine+sample.others elseif id=="shield" then value=sample.shield end
        b:SetMinMaxValues(0,100)
        b:SetValue(value)
    elseif id=="Right" or id=="power" then
        b:SetMinMaxValues(0,UnitPowerMax("player"))
        b:SetValue((UnitPower("player")))
    else
        b:SetMinMaxValues(0,UnitHealthMax("player"))
        local fn = UnitHealth
        if id=="shield" then fn=UnitGetTotalAbsorbs elseif id=="incoming" then fn=UnitGetIncomingHeals end
        b:SetValue((fn("player")))
    end
end

function ns.updateBars()
    local now = GetTime()
    if now < nextUpdate then return end
    nextUpdate = now + .1
    local phase = math.min(4,1+math.floor((now-startTime)/6))
    local record = ns.session.bars
    record.phases[phase] = record.phases[phase] or ns.elapsed()
    local state = phase < 4 and "demo" or InCombatLockdown() and "combat" or "rest"
    title:SetText(ns.text("bar"..phase))
    local leftOK
    for id,b in pairs(bars) do
        local key = state.."."..id
        local ok = pcall(render,b,phase,id)
        local bucket = ok and record.accepted or record.failed
        bucket[key] = (bucket[key] or 0)+1
        b:SetShown(ok)
        if id=="Left" then leftOK=ok end
    end
    if clip and not setupFailed.prediction then
        local ok = leftOK and pcall(prediction,samples[phase])
        clip:SetShown(ok)
        local bucket = ok and record.accepted or record.failed
        local key = state..".prediction"
        bucket[key] = (bucket[key] or 0)+1
    end
end
