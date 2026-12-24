local _, ns = ...
if not ns.target then return end
local native
local board, wake, status, bar, fill, arc, shield, predicted, segments
local function texture(f, x, y, width, height, r, g, b)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetPoint("CENTER", f, "CENTER", x, y)
    t:SetSize(width, height)
    t:SetColorTexture(r,g,b,1)
    return t
end
local function label(f, y)
    local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("CENTER", f, "CENTER", 0, y)
    return t
end
local function makeArc(f, radius, n)
    local parts = {}
    for i=1,n do
        local theta = (i/n - .5)*2.3
        local t = texture(f, -math.cos(theta)*radius, math.sin(theta)*radius, 7, 6, .2,.8,.6)
        if t.SetRotation then pcall(t.SetRotation,t,-theta) end
        parts[i] = t
    end
    return parts
end
local function build()
    board = CreateFrame("Frame",nil,UIParent)
    board:SetSize(400,170)
    board:SetPoint("CENTER",UIParent,"CENTER",0,-90)
    board:EnableMouse(false)
    native = CreateFrame("StatusBar",nil,board)
    native:SetSize(222,10)
    native:SetPoint("CENTER",board,"CENTER",0,-46)
    native:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    native:SetStatusBarColor(.2,.85,.65,1)
    native:EnableMouse(false)
    native:Hide()
    status = label(board,71)
    bar = texture(board,0,-46,222,14,.08,.09,.12)
    fill = texture(board,0,0,222,10,.2,.8,.6)
    fill:ClearAllPoints()
    fill:SetPoint("LEFT",bar,"LEFT")
    segments = {}
    for i=1,5 do segments[i] = texture(board,(i-3)*28,-17,22,9,.2,.8,.6) end
    arc = makeArc(board, 127, 54)
    shield = makeArc(board, 137, 54)
    predicted = makeArc(board, 117, 54)
    local desc = label(board,-73)
    desc:SetText(ns.text("legend"))
    wake = CreateFrame("Frame",nil,UIParent)
    wake:SetSize(190,60)
    wake:SetPoint("RIGHT",UIParent,"RIGHT",-70,0)
    wake:EnableMouse(false)
    texture(wake,0,0,190,60,.06,.27,.28)
    label(wake,0):SetText(ns.text("wake"))
end

local function graphics()
    local result = {}
    local function test(key, fn)
        result[key] = pcall(fn)
    end
    test("line",function()
        local l = board:CreateLine(nil,"OVERLAY")
        l:SetStartPoint("BOTTOMLEFT",board,120,0)
        l:SetEndPoint("BOTTOMRIGHT",board,-120,0)
        l:SetThickness(2)
        l:SetColorTexture(.1,.9,.7,1)
    end)
    test("rotation",function()
        local t = texture(board,-30,26,25,25,.8,.6,.15)
        t:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        t:SetRotation(.785)
    end)
    test("mask",function()
        local t = texture(board,0,26,24,24,.13,.8,1)
        local m = board:CreateMaskTexture()
        m:SetAllPoints(t)
        m:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        t:AddMaskTexture(m)
    end)
    test("gradient",function()
        local t = texture(board,53,26,64,16,1,1,1)
        if t.SetGradient and CreateColor then
            t:SetGradient("HORIZONTAL",CreateColor(1,.3,.2),CreateColor(.2,.5,1))
        else
            t:SetGradientAlpha("HORIZONTAL",1,.3,.2,1,.2,.5,1,1)
        end
    end)
    return result
end

function ns.display(mode)
    if not mode then
        if board then board:Hide() end
        if wake then wake:Hide() end
        ns.mode = nil
        return
    end
    if not board then build(); ns.graphics = graphics() end
    ns.session.graphics = ns.graphics
    -- Demonstrate a group offset, then a child-only offset on our own samples.
    board:ClearAllPoints()
    board:SetPoint("CENTER",UIParent,"CENTER",mode==2 and 42 or 0,-90)
    for i,t in ipairs(segments) do
        t:ClearAllPoints()
        t:SetPoint("CENTER",board,"CENTER",(i-3)*28,mode==3 and -29 or -17)
    end
    ns.mode = mode
    if mode==1 then ns.entered, ns.lastHover = nil, GetTime() end
    board:Show()
    wake:Show()
    wake:SetAlpha(1)
end

function ns.paint()
    local s, now = ns.session, GetTime()
    local n = ({100,68,19})[ns.mode]
    local a, heal = ns.mode==1 and 18 or 0, ns.mode==3 and 15 or 0
    local restricted = false
    if ns.mode==4 then
        local hp, cap = UnitHealth("player"), UnitHealthMax("player")
        restricted = issecretvalue and (issecretvalue(hp) or issecretvalue(cap)) or false
        if restricted then
            -- Never compare, format or save restricted values. Test only the native display sink.
            s.restrictedHP = true
            local ok = pcall(function()
                native:SetMinMaxValues(0,cap)
                native:SetValue(hp)
            end)
            s.nativeAccepted = ok
            native:SetShown(ok)
            status:SetText(ns.text(ok and "native" or "missing"))
        elseif cap and cap>0 and hp then
            n = math.floor(hp*100/cap+.5)
            local absorb = ns.read(UnitGetTotalAbsorbs,"player")
            local incoming = ns.read(UnitGetIncomingHeals,"player")
            a = absorb and absorb*100/cap
            heal = incoming and incoming*100/cap
            s.numericHP = true
        else
            status:SetText(ns.text("missing"))
        end
    end
    if not restricted then native:Hide() end
    if n then
        status:SetText(string.format("%s  %d%%   +%s   ↑%s", ns.text(ns.mode==4 and "live" or "sample"),n,
            a and string.format("%.0f%%",a) or "?", heal and string.format("%.0f%%",heal) or "?"))
    end
    fill:SetAlpha(n and 1 or 0)
    local available = n ~= nil
    n, a, heal = n or 0, a or 0, heal or 0
    local low = n <= 25
    fill:SetWidth(math.max(.01,2.22*n))
    fill:SetColorTexture(low and 1 or .12,low and .16 or .85,.38,1)
    for i,t in ipairs(arc) do
        local value = (i-.5)*100/#arc
        t:SetColorTexture(low and 1 or .12,low and .16 or .85,.38,available and (value <= n and 1 or .23) or 0)
        shield[i]:SetColorTexture(.25,.75,1,value <= a and 1 or 0)
        predicted[i]:SetColorTexture(.9,1,.6,value > n and value <= n+heal and 1 or 0)
    end
    for i,t in ipairs(segments) do t:SetAlpha(available and (i <= math.ceil(n/20) and 1 or .2) or 0) end
    -- Geometric hit testing leaves both visible and invisible samples click-through.
    local x,y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    local cx,cy = wake:GetCenter()
    if not cx then return end
    local inside = math.abs(x/scale-cx)<95 and math.abs(y/scale-cy)<30
    if inside then ns.lastHover = now end
    if inside ~= ns.entered then
        if inside then s.enters = s.enters+1 elseif ns.entered then s.leaves = s.leaves+1 end
        ns.entered = inside
    end
    wake:SetAlpha(math.max(0,math.min(1,1-(now-ns.lastHover-1.5)*3)))
end
