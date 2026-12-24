local _,ui=...
if not ui.target then return end

local function available(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected())
end

-- Yield if another skin changes the alpha while we hold it.
local function set(item,dim)
    local frame=item.frame
    if item.released or not available(frame) then return end
    local current=frame:GetAlpha()
    if issecretvalue and issecretvalue(current) then return end
    if item.applied and math.abs(current-item.applied)>.001 then
        item.released=true
        return
    end
    if dim and not item.applied and current>.35 then
        item.previous=current
        frame:SetAlpha(.35)
        item.applied=.35
    elseif not dim and item.applied then
        frame:SetAlpha(item.previous)
        item.applied=nil
    end
end

local function visible(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden()) and frame:IsVisible()
end

local function over(frame)
    return visible(frame) and frame:IsMouseOver()
end

local function interacting(key,frame)
    if over(frame) then return true end
    if key=="map" then return over(MinimapCluster) or visible(WorldMapFrame) end
    if visible(ChatFrame1EditBox) or over(ChatFrame1Tab) then return true end
    if visible(frame) then
        if frame.AtBottom then return not frame:AtBottom() end
        if frame.GetScrollOffset then return frame:GetScrollOffset()>0 end
    end
end

local function update(state)
    local quiet=not ui.core.Client:IsInCombat() and (IsMounted() or UnitOnTaxi("player") or IsResting())
    local ticking=state.manual>0 or state.whisper>0
    for key,item in pairs(state.items) do
        if quiet and interacting(key,item.frame) then item.hold=1.5 end
        local awake=item.hold>0 or state.manual>0 or (key=="chat" and state.whisper>0)
        set(item,quiet and not awake)
        ticking=ticking or quiet or item.hold>0
    end
    if state.ticking~=ticking then
        state.ticking=ticking
        state:SetScript("OnUpdate",ticking and state.tick or nil)
    end
end

local function tick(state,elapsed)
    state.elapsed=state.elapsed+elapsed
    if state.elapsed<.1 then return end
    state.manual=math.max(0,state.manual-state.elapsed)
    state.whisper=math.max(0,state.whisper-state.elapsed)
    for _,item in pairs(state.items) do item.hold=math.max(0,item.hold-state.elapsed) end
    state.elapsed=0
    update(state)
end

local function changed(state,event)
    if event=="CHAT_MSG_WHISPER" or event=="CHAT_MSG_BN_WHISPER" then
        local chat=state.items.chat
        if chat and visible(chat.frame) and chat.frame:IsEventRegistered(event) then state.whisper=6 end
    end
    update(state)
end

function ui.revealNative()
    local state=ui.nativeScene
    if state and next(state.items) then
        state.manual=10
        update(state)
    end
end

function ui.nativeScenes(enabled)
    local state=ui.nativeScene
    if state then
        state:UnregisterAllEvents()
        state:SetScript("OnUpdate",nil)
        for _,item in pairs(state.items) do set(item,false) end
        state.items={}
    end
    local db=ui.db
    if not enabled or not (db.chatScene or db.mapScene) then return end
    if not state then
        state=CreateFrame("Frame")
        state.items={}
        state.tick=tick
        state:SetScript("OnEvent",changed)
        ui.nativeScene=state
    end
    state.elapsed,state.manual,state.whisper,state.ticking=0,0,0,false
    if db.chatScene and (not db.edges or not db.edges.complete or ui.edgeSource("CHAT")) and available(ChatFrame1) then
        state.items.chat={frame=ChatFrame1,hold=0}
        state:RegisterEvent("CHAT_MSG_WHISPER")
        state:RegisterEvent("CHAT_MSG_BN_WHISPER")
    end
    if db.mapScene and (not db.edges or not db.edges.complete or ui.edgeSource("MAP")) and available(Minimap) then state.items.map={frame=Minimap,hold=0} end
    if not next(state.items) then return end
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_UPDATE_RESTING","PLAYER_MOUNT_DISPLAY_CHANGED",
        "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_CONTROL_LOST","PLAYER_CONTROL_GAINED"}) do
        state:RegisterEvent(event)
    end
    update(state)
end
