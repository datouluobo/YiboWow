local name, Addon = ...
if not Addon.target or Addon.frame then return end
Addon.VERSION = "0.9.0"
Addon.REQUIRED_CORE_API = 16
local core = _G.YiboCore
local frame = CreateFrame("Frame")
Addon.frame,Addon.core = frame,core

local function open()
    core.AccountView:ShowSettings("addon-settings:"..name)
end

local function initialize()
    if not Addon.loaded or Addon.ready or not core:IsInitialized() then return end
    if not core.CheckAPIVersion or not core.HasCapability or not core:CheckAPIVersion(Addon.REQUIRED_CORE_API) or not core:HasCapability("localization",1)
        or not core:HasCapability("characters",1) or not core:HasCapability("account-view",2) or not core:HasCapability("ui-theme",1) or not core:HasCapability("settings-workbench",2)
        or not core:HasCapability("settings-entry",4) or not core:HasCapability("builtin-entry-bar",3)
        or not core:HasCapability("addon-availability",1) or not core.Addons:IsSupported(name) then
        core:Print(Addon.text("UPGRADE"))
        return
    end
    local saved=_G[Addon.dbName]
    if saved~=nil and (type(saved)~="table" or saved.target~=Addon.target or not Addon.validStore(saved)) then
        core:Print(Addon.text("ERROR"))
        return
    end
    if not core:RegisterAddon(name,{version=Addon.VERSION,requiredAPI=Addon.REQUIRED_CORE_API})
        or not Addon.registerPalettes()
        or not core:RegisterSettingsPanel(name,{id=name,title=Addon.text("TITLE"),CreateSettingsPanel=Addon.panel})
        or not core.Entry:RegisterSettingsEntry(name,{
            id=name,settingsPanelID=name,defaultBuiltinBar=false,
            OnActivate=open,GetTooltip=function() return {Addon.text("TITLE")} end,
        }) then
        core:Print(Addon.text("ERROR"))
        return
    end
    Addon.loadProfiles(saved)
    _G[Addon.dbName]=Addon.store
    Addon.ready=true
    if Addon.db.mode then
        Addon.resolve(true)
    elseif Addon.entered then
        if core.Client:IsInCombat() then frame:RegisterEvent("PLAYER_REGEN_ENABLED") else open() end
    end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent",function(_,event,id)
    if event=="ADDON_LOADED" then
        if id~=name then return end
        frame:UnregisterEvent(event)
        Addon.loaded=true
        if not core or not core.Locale or not core.Locale.Register or not core.IsInitialized or not core.Events then
            if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(name.." / YiboCore API 16") end
            return
        end
        Addon.registerLanguage(core)
        core.Events:Register("CORE_READY",Addon,initialize)
        initialize()
    elseif Addon.ready and Addon.db.mode then
        Addon.resolve()
    elseif event=="PLAYER_ENTERING_WORLD" or (Addon.entered and event=="PLAYER_REGEN_ENABLED") then
        Addon.entered=true
        if Addon.ready and not Addon.guided then
            Addon.guided=not core.Client:IsInCombat()
            if core.Client:IsInCombat() then frame:RegisterEvent("PLAYER_REGEN_ENABLED") else open() end
        end
    end
end)
