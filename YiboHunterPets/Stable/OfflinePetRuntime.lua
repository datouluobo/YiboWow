local addonName, ns = ...
if not ns.YBP_TARGET_OK or ns.OpenOfflinePets then return end

local owner = "YiboBeastPaths"
local frame = CreateFrame("Frame")
local integration, integrationCore, waitingCore, lastReason, capture
local savedVariablesLoaded, activeCapture, activePending
local stableOpen, updatePending, stableGeneration = false, false, 0
local function Ready() end

local function Start()
    if not ns.IsExpectedClient() then return false end
    if not savedVariablesLoaded then lastReason = "not-ready"; return false end
    local core = _G.YiboCore
    local ready, reason = ns.CheckOfflinePetCore(core)
    if not ready then lastReason = reason; return false end
    if not ns.RegisterLocale(core) then
        lastReason = "not-ready"; return false
    end
    -- Keep the existing SavedVariables root and offlinePets schema for both clients.
    if _G.YiboHunterPetsDB == nil then _G.YiboHunterPetsDB = {} end
    local root = _G.YiboHunterPetsDB
    local valid, err = ns.OfflinePetSnapshot.CheckStore(root, ns.YBP_TARGET)
    if not valid and err ~= "invalid-store" then lastReason = err; return false end
    if not integration or integrationCore ~= core then
        if not core:RegisterAddon(owner, { requiredAPI = 14, version = ns.VERSION }) then
            lastReason = "upgrade"; return false
        end
        local function text(key, ...) return core.Locale:Get(owner, key, ...) end
        integrationCore = core
        integration = ns.OfflinePetPage.New(core, root, ns.YBP_TARGET,
            ns.CreateOfflinePetRenderer(core, text), text,
            function()
                if ns.CancelTame then ns.CancelTame() end
                activePending = nil
                if capture then capture:Invalidate() end
                if activeCapture then activeCapture:Invalidate() end
            end)
        ns.IsUnifiedPageReady = function()
            return ns.IsExpectedClient() and _G.YiboCore == core and integration.active
                and ns.CheckOfflinePetCore(core) == true
        end
        local options = {
            target = ns.YBP_TARGET,
            Root = function() return root end,
            Now = function() return type(_G.time) == "function" and _G.time() or nil end,
            Read = function() return ns.ReadOfflinePets() end,
            SaveObservations = true,
            Schedule = function(callback)
                if not (_G.C_Timer and type(_G.C_Timer.After) == "function") then error("timer unavailable") end
                _G.C_Timer.After(1.25, callback)
            end,
            Notify = function() core.AccountView:NotifyPageChanged("yibo-beastpaths-offline-pets") end,
            Valid = function(id)
                if not ns.IsExpectedClient() or _G.YiboCore ~= core or not integration.active
                    or _G.YiboHunterPetsDB ~= root
                    or not ns.CheckOfflinePetCore(core) then return false end
                local _, class = UnitClass("player")
                return class == "HUNTER" and core.Characters:GetCurrentID() == id
            end,
        }
        local validSession = options.Valid
        options.Valid = function(id) return stableOpen and validSession(id) end
        capture = ns.OfflinePetCapture.New(options)
        if ns.ReadActivePets then
            activeCapture = ns.OfflinePetCapture.New({
                ActiveOnly = true, SaveObservations = true, target = options.target,
                Root = options.Root, Now = options.Now, Schedule = options.Schedule,
                Read = ns.ReadActivePets, Notify = options.Notify,
                Valid = function(id) return not stableOpen and validSession(id) end,
            })
        end
    end
    local ok, failure = integration:Start()
    if not ok then lastReason = failure; return false end
    if waitingCore then waitingCore.Events:Unregister("CORE_READY", owner .. ":offline", Ready); waitingCore = nil end
    lastReason = nil
    return true
end

local function AttemptStableRead()
    if not stableOpen or not Start() then return end
    local _, class = UnitClass("player")
    local characterID = integrationCore.Characters:GetCurrentID()
    if class == "HUNTER" and type(characterID) == "string" and characterID ~= "" then
        capture:Attempt(characterID)
    end
end

local function QueueActiveRead()
    if stableOpen or not activeCapture or not integration.active or not _G.C_Timer or not C_Timer.After then return end
    activeCapture:Invalidate()
    if activePending then return end
    local pending = {}
    activePending = pending
    C_Timer.After(0.25, function()
        if activePending ~= pending then return end
        activePending = nil
        if not stableOpen and activeCapture then
            activeCapture:Attempt(integrationCore.Characters:GetCurrentID())
        end
    end)
end

Ready = function()
    if not Start() then return end
    if stableOpen then AttemptStableRead() else QueueActiveRead() end
end

local function QueueStableUpdate()
    if not stableOpen then return end
    if capture then capture:Invalidate() end
    if updatePending or not (_G.C_Timer and type(_G.C_Timer.After) == "function") then return end
    updatePending = true
    local generation = stableGeneration
    local ok = pcall(_G.C_Timer.After, 0.25, function()
        if generation ~= stableGeneration then return end
        updatePending = false
        AttemptStableRead()
    end)
    if not ok then updatePending = false end
end

function ns.OpenOfflinePets(tab)
    if Start() then
        if tab == "maintenance" then
            return integrationCore.AccountView:ShowSettings("yibo-beastpaths-offline-pets") ~= false
        end
        if integrationCore.AccountView:Toggle("yibo-beastpaths-offline-pets") == false then return false end
        return true
    end
    local key = (lastReason == "invalid-root" or lastReason == "invalid-store") and "OFFLINE_STORE_INVALID"
        or lastReason == "missing" and "OFFLINE_CORE_MISSING"
        or lastReason == "not-ready" and "OFFLINE_CORE_NOT_READY" or "OFFLINE_CORE_UPGRADE"
    print(ns.Text(key))
    return false
end
local function Watch()
    local core = _G.YiboCore
    if core and core.Events and core.Events.Register and core.Events.Unregister and waitingCore ~= core then
        if waitingCore then waitingCore.Events:Unregister("CORE_READY", owner .. ":offline", Ready) end
        waitingCore = core
        core.Events:Register("CORE_READY", owner .. ":offline", Ready)
    end
end

local tameEvents = {}
for _, event in ipairs(ns.TameEvents or {}) do
    frame:RegisterEvent(event)
    tameEvents[event] = true
end
frame:SetScript("OnEvent", function(_, event, name, cast, spell)
    if tameEvents[event] then
        if ns.IsUnifiedPageReady and ns.IsUnifiedPageReady() and name == "player" then
            ns.TameEvent(event, name, cast, spell, QueueActiveRead)
        end
        return
    end
    if event == "ADDON_LOADED" and name == addonName then
        ns.ImportLegacyStores()
        savedVariablesLoaded = true
    end
    if event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and (name == addonName or name == "YiboCore")) then
        local wasActive = integration and integration.active
        if not Start() then Watch()
        elseif stableOpen and not wasActive then AttemptStableRead() end
    elseif event == "UNIT_PET" then
        if name == "player" then
            if stableOpen then QueueStableUpdate() else
                QueueActiveRead()
                if ns.RefreshAfterPetChange and ns.IsUnifiedPageReady and ns.IsUnifiedPageReady()
                    and select(2, UnitClass("player")) == "HUNTER" then
                    ns.RefreshAfterPetChange(QueueActiveRead)
                end
            end
        end
    elseif event == "PET_STABLE_SHOW" then
        if ns.CancelTame then ns.CancelTame() end
        activePending = nil
        if activeCapture then activeCapture:Invalidate() end
        stableGeneration = stableGeneration + 1
        stableOpen, updatePending = true, false
        if capture then capture:Invalidate() end
        AttemptStableRead()
    elseif event == "PET_STABLE_UPDATE" or event == ns.OfflinePetInfoEvent then
        if stableOpen then QueueStableUpdate() else QueueActiveRead() end
    elseif event == "PET_STABLE_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
        stableGeneration = stableGeneration + 1
        stableOpen, updatePending = false, false
        if capture then capture:Invalidate() end
        QueueActiveRead()
    end
end)
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("UNIT_PET")
frame:RegisterEvent("PET_STABLE_SHOW")
frame:RegisterEvent("PET_STABLE_UPDATE")
if ns.OfflinePetInfoEvent then frame:RegisterEvent(ns.OfflinePetInfoEvent) end
frame:RegisterEvent("PET_STABLE_CLOSED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
