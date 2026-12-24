local _,ui=...
if not ui.target then return end

local panels={
    CharacterFrame="nativeCharacter",MerchantFrame="nativeTrade",MailFrame="nativeTrade",BankFrame="nativeTrade",
    AchievementFrame="nativeCollection",CollectionsJournal="nativeCollection",
}
for key,group in pairs(ui.nativePanels) do panels[key]=group end

-- Only our own textures are changed. Native textures, scripts and hit areas stay untouched.
local function decorate(frame)
    local parts={}
    local function line(a,b,w,h,x,y,x2,y2)
        local tex=frame:CreateTexture(nil,"OVERLAY")
        tex:SetPoint(a,frame,a,x,y)
        tex:SetPoint(b,frame,b,x2,y2)
        if w then tex:SetWidth(w) else tex:SetHeight(h) end
        parts[#parts+1]=tex
    end
    line("TOPLEFT","TOPRIGHT",nil,2,1,0,-1,0)
    line("BOTTOMLEFT","BOTTOMRIGHT",nil,2,1,0,-1,0)
    line("TOPLEFT","BOTTOMLEFT",2,nil,0,-2,0,2)
    line("TOPRIGHT","BOTTOMRIGHT",2,nil,0,-2,0,2)
    line("TOPLEFT","TOPRIGHT",nil,2,62,-25,-36,-25)
    return parts
end

local function sync(state)
    if ui.core.Client:IsInCombat() then
        state:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    state:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local colors=ui.core.UITheme.Colors
    if state.enabled then
        for key,group in pairs(panels) do
            local frame=_G[key]
            if ui.db[group]~=false and frame and frame.CreateTexture and not state.parts[frame] and not (frame.IsForbidden and frame:IsForbidden()) then
                local parts=decorate(frame)
                parts.group=group
                state.parts[frame]=parts
            end
        end
    end
    for frame,parts in pairs(state.parts) do
        if not (frame.IsForbidden and frame:IsForbidden()) then
            for i,tex in ipairs(parts) do
                if state.enabled and ui.db[parts.group]~=false then
                    tex:SetColorTexture(unpack(i==5 and colors.accent or colors.line))
                    tex:Show()
                else tex:Hide() end
            end
        end
    end
end

function ui.nativeTheme(enabled)
    enabled=enabled and not ui.retained("SKIN")
    local state=ui.native
    if not state then
        if not enabled then return end
        state=CreateFrame("Frame")
        state.parts={}
        state:SetScript("OnEvent",sync)
        ui.native=state
    end
    state.enabled=enabled
    if enabled then
        state:RegisterEvent("ADDON_LOADED")
        ui.core.Events:Register("UI_THEME_CHANGED",state,sync)
    else
        state:UnregisterEvent("ADDON_LOADED")
        ui.core.Events:Unregister("UI_THEME_CHANGED",state,sync)
    end
    sync(state)
end
