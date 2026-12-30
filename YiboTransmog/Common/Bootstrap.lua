local _, Addon = ...
local Collection = Addon.Collection

-- Minimum Core: API15 (target-features:1 and charts:1 are API15 capabilities).
-- The account page (Common/Pages) needs the account-view family, charts:1
-- for every overview chart, basic-input for the name search and
-- character-display-name for journal and class colors.
Addon.CORE_CAPABILITIES = {
    localization = 1,                    -- Locale:Get / Register (owner YiboTransmog)
    characters = 1,                      -- Characters:GetCurrentID / GetCurrent / Get
    ["character-identity"] = 2,          -- GUID IDs, CHARACTER_ID_CHANGED
    ["character-name-format"] = 1,
    ["character-display-name"] = 1,      -- Characters:DisplayName / GetDisplayColor
    ["character-cleanup"] = 2,           -- CharacterCleanup:RegisterOwner
    events = 1,                          -- Events:Register (CORE_READY, CHARACTER_ID_CHANGED)
    ["target-features"] = 1,             -- Target:Has("transmog")
    ["account-view"] = 2,                -- RegisterPage / NotifyPageChanged / Toggle
    ["account-entry"] = 2,               -- RegisterBusinessEntry
    ["basic-input"] = 1,                 -- CreateInput (collection name search)
    ["pixel-line"] = 1,                  -- ApplyPixelBackdrop
    charts = 1,                          -- CreateChart* + RegisterChartCategory
    ["settings-workbench"] = 2,          -- page settings.CreateSettingsPanel (item hint switches)
}

local REQUIRED_METHODS = {
    { "core", "RegisterAddon", "CheckAPIVersion", "IsInitialized", "HasCapability" },
    { "Locale", "Get", "Register" },
    { "Characters", "GetCurrentID", "GetCurrent", "Get", "DisplayName", "GetDisplayColor" },
    { "CharacterCleanup", "RegisterOwner" },
    { "Events", "Register" },
    { "Target", "Has" },
    { "Defaults", "Copy" },
    { "AccountView", "RegisterPage", "NotifyPageChanged", "Toggle" },
    { "Entry", "RegisterBusinessEntry" },
    { "UITheme", "CreateText", "CreateButton", "CreateDropdown", "CreateInput", "CreateScrollFrame",
        "CreateBusinessTabs", "ApplyPixelBackdrop", "MeasureText", "GetDataRowColor",
        "RegisterChartCategory", "CreateChartKPI", "CreateChartSparkline", "CreateChartBarList",
        "CreateChartColumnLine", "CreateChartComposition", "CreateChartHeatmap" },
}

local function Diagnostic(message)
    if Addon.reportedFailure == message then return end
    Addon.reportedFailure = message
    Addon:Print(message)
end

-- Returns true or false, reasonKey.
function Addon:CheckCore(core)
    if type(core) ~= "table" or type(core.IsInitialized) ~= "function" or not core:IsInitialized() then
        return false, "BOOT.CORE_NOT_READY"
    end
    if type(core.CheckAPIVersion) ~= "function" or not core:CheckAPIVersion(self.REQUIRED_CORE_API)
        or type(core.HasCapability) ~= "function" then return false, "BOOT.CORE_REQUIRED" end
    for capability, version in pairs(self.CORE_CAPABILITIES) do
        if not core:HasCapability(capability, version) then return false, "BOOT.CORE_REQUIRED" end
    end
    for _, group in ipairs(REQUIRED_METHODS) do
        local object = group[1] == "core" and core or core[group[1]]
        for index = 2, #group do
            if type(object) ~= "table" or type(object[group[index]]) ~= "function" then return false, "BOOT.CORE_REQUIRED" end
        end
    end
    if not core.Target:Has("transmog") then return false, "BOOT.TARGET_NO_TRANSMOG" end
    return true
end

function Addon:Initialize()
    if self.initialized then return true end
    if not self.Target:IsClient() then
        Diagnostic(self:HasText() and self:T(self.Target.wrongClientText) or "This YiboTransmog manifest requires a matching client.")
        return false
    end
    local core = _G.YiboCore
    local ok, reasonKey = self:CheckCore(core)
    if not ok then
        if reasonKey == "BOOT.CORE_NOT_READY" then return false end -- CORE_READY retries
        Diagnostic(self:HasText() and self:T(reasonKey, self.REQUIRED_CORE_API)
            or "YiboTransmog requires YiboCore API 15 with localization and character identity.")
        return false
    end
    self.Core = core
    local stored, why = self.Store:Initialize()
    if not stored then self.Core = nil; Diagnostic(self:T("BOOT.STORE_MISMATCH", tostring(why))); return false end
    -- Older saves: trim to the current journal cap, drop the legacy counter.
    self.Journal:Compact()
    -- Each registration runs once even when a later step failed and
    -- Initialize is retried by the next ADDON_LOADED / CORE_READY / login.
    self.registeredSteps = self.registeredSteps or {}
    local steps = self.registeredSteps
    if not steps.addon then
        local registered, err = core:RegisterAddon(self.NAME, { version = self.VERSION, requiredAPI = self.REQUIRED_CORE_API })
        if not registered then Diagnostic(tostring(err)); return false end
        steps.addon = true
    end
    if not steps.cleanup then
        local registered, err = core.CharacterCleanup:RegisterOwner(self.NAME, {
            Inspect = function(character)
                local id = character and character.id
                return { hasData = Addon.CharacterUsage:Has(id) or Addon.Journal:HasCharacter(id), label = Addon:T("CACHE.LABEL") }
            end,
            Delete = function(character)
                Addon.CharacterUsage:Delete(character.id)
                Addon.Journal:RemoveCharacter(character.id)
                Addon:NotifyChanged("character-deleted")
                return true
            end,
        })
        if not registered then Diagnostic(tostring(err)); return false end
        steps.cleanup = true
    end
    if not steps.identity then
        core.Events:Register("CHARACTER_ID_CHANGED", self, self.OnCharacterIDChanged)
        steps.identity = true
    end
    if not steps.page then
        -- Page and entry register once; a failed entry is retried on the next
        -- Initialize without registering the page again (Pages:Register).
        local registered, err = self.Pages:Register()
        if not registered then Diagnostic(self:T("BOOT.PAGE_REGISTER", tostring(err))); return false end
        steps.page = true
    end
    Collection:Probe()
    self.initialized = true
    -- Item hints read the index and settings; hooks install once (Install is
    -- idempotent and re-run on ADDON_LOADED for late frames).
    self.ItemHooks:Install()
    self.unsupportedEvents = {}
    for _, event in ipairs(Collection.EVENTS) do self:RegisterNative(event) end

    if type(IsLoggedIn) == "function" and IsLoggedIn() then self:StartSession("login") end
    return true
end

-- Core promoted a fallback character ID to the GUID: move usage rows and
-- journal attribution to the new ID.
function Addon.OnCharacterIDChanged(_, oldID, newID)
    local usage = Addon.CharacterUsage:Rename(oldID, newID)
    local journal = Addon.Journal:RenameCharacter(oldID, newID)
    if usage or journal then Addon:NotifyChanged("character-renamed") end
end

function Addon:RegisterNative(event)
    local ok, reason = pcall(self.Frame.RegisterEvent, self.Frame, event)
    if not ok then self.unsupportedEvents[event] = tostring(reason) end
end

-- Item data arrives one item per event; pages get one message per frame.
function Addon:QueueItemLoaded(itemID)
    self.loadedItems = self.loadedItems or {}
    self.loadedItems[itemID] = true
    if self.itemFlushPending then return end
    self.itemFlushPending = true
    Collection:After(0, function()
        local items = Addon.loadedItems
        Addon.loadedItems, Addon.itemFlushPending = nil, nil
        if items then Addon.Messages:Fire(Addon.MESSAGE.ITEM_DATA_LOADED, { itemIDs = items }) end
    end)
end

function Addon:BindEntry()
    if self.Frame then return end
    Addon.Frame = Addon.Frame or CreateFrame("Frame")
    SLASH_YIBOTRANSMOG1 = Addon.SLASH
    SlashCmdList.YIBOTRANSMOG = function(message)
        if not Addon.initialized then
            if not Addon.Target:IsClient() then
                Addon:Print(Addon:HasText() and Addon:T(Addon.Target.wrongClientText) or "This YiboTransmog manifest requires a matching client.")
                return
            end
            Addon:Print(Addon:HasText() and Addon:T("BOOT.CORE_REQUIRED", Addon.REQUIRED_CORE_API)
                or "YiboTransmog requires YiboCore API 15.")
            return
        end
        local command = string.lower((message or ""):match("^%s*(%S*)") or "")
        if command == "rebuild" then
            if Addon.Index:Build("manual") then Addon:Print(Addon:T("STATUS.REBUILD_STARTED"))
            else for _, line in ipairs(Addon:StatusLines()) do Addon:Print(line) end end
        elseif command == "status" then
            for _, line in ipairs(Addon:StatusLines()) do Addon:Print(line) end
            local rewards = Addon.ItemHooks:RewardStatus()
            if rewards then Addon:Print(rewards) end
        elseif command == "" then
            Addon.Pages:Toggle()
        else
            Addon:Print(Addon:T("STATUS.HELP"))
        end
    end
    Addon.Messages:Register(Addon.MESSAGE.INDEX_READY, Addon, function() Addon:OnIndexReady() end)
    Addon.Frame:RegisterEvent("ADDON_LOADED")
    Addon.Frame:RegisterEvent("PLAYER_LOGIN")
    Addon.Frame:SetScript("OnEvent", function(frame, event, ...)
        if event == "ADDON_LOADED" then
            if (...) == Addon.NAME then Addon:Initialize() end
        elseif event == "PLAYER_LOGIN" then
            frame:UnregisterEvent("PLAYER_LOGIN")
            -- Last chance: Core still not ready at login means it failed; say so once.
            if not Addon.initialized and not Addon:Initialize() and Addon.Target:IsClient()
                and not Addon.reportedFailure then
                Diagnostic(Addon:HasText() and Addon:T("BOOT.CORE_REQUIRED", Addon.REQUIRED_CORE_API)
                    or "YiboTransmog requires YiboCore API 15 with localization and character identity.")
            end
        elseif Addon.initialized then
            Addon:OnEvent(event, ...)
        end
    end)
    local core = _G.YiboCore
    if type(core) == "table" and type(core.Events) == "table" and type(core.Events.Register) == "function" then
        core.Events:Register("CORE_READY", Addon, function() Addon:Initialize() end)
    end
end
