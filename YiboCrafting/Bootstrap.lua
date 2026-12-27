local Addon = _G.YiboCrafting
local Core = _G.YiboCore
local function L(key, ...)
    local fullKey = "UI." .. key
    return Core.Locale:Get("YiboCrafting", fullKey, ...)
end

function Addon:Initialize()
    if self.initialized then return true end
    if not (Core and Core.CheckAPIVersion and Core:CheckAPIVersion(15) and Core.HasCapability and Core.Locale) then
        return nil, Core and Core.Locale and L("UPGRADE") or "YiboCrafting requires YiboCore API 15."
    end
    if not self.CLIENT_SUPPORTED then return nil, L("WRONG_CLIENT") end
    for name, version in pairs({ ["localization"] = 1, ["basic-input"] = 1, ["item-resolver"] = 1,
        ["character-name-format"] = 1, ["character-display-name"] = 1, ["character-identity"] = 1, ["account-view"] = 2,
        ["account-entry"] = 2, ["settings-workbench"] = 2, ["account-surface-budget"] = 2, ["character-cleanup"] = 1,
        ["characters"] = 1, ["data-domains"] = 1, ["events"] = 1, ["fields"] = 1,
        ["business-services"] = 1, ["business-providers"] = 1, ["business-item-actions"] = 2,
        ["pixel-line"] = 1, ["account-compact-layout"] = 1 }) do
        if not Core:HasCapability(name, version) then return nil, L("UPGRADE") .. " (" .. name .. ":" .. version .. ")" end
    end
    if not (Core.IsInitialized and Core:IsInitialized()) then return nil, L("CORE_NOT_READY") end
    if not (Core.Characters and Core.DataDomains and Core.Contracts and Core.ItemResolver and Core.AccountView and Core.UITheme
        and Core.CharacterCleanup and Core.Events and Core.Entry and Core.BusinessItemActions
        and type(Core.ItemResolver.GetInfo) == "function"
        and type(Core.ItemResolver.Parse) == "function"
        and type(Core.ItemResolver.Request) == "function"
        and type(Core.Contracts.Resolve) == "function" and type(Core.Contracts.Call) == "function"
        and type(Core.Contracts.Register) == "function" and type(Core.Contracts.NotifyChanged) == "function"
        and type(Core.AccountView.ShowPage) == "function" and type(Core.AccountView.GetSettings) == "function"
        and Core.Client and type(Core.Client.IsInCombat) == "function"
        and type(Core.Characters.Get) == "function" and type(Core.DataDomains.Get) == "function"
        and type(Core.Characters.GetCurrentID) == "function" and type(Core.Characters.GetAllCached) == "function"
        and type(Core.Events.Unregister) == "function"
        and type(Core.UITheme.CreateInput) == "function"
        and type(Core.UITheme.CreateBusinessTabs) == "function"
        and type(Core.UITheme.GetCharacterNameColor) == "function"
        and type(Core.Characters.FormatName) == "function"
        and type(Core.Characters.DisplayName) == "function" and type(Core.Characters.GetDisplayColor) == "function"
        and type(Core.UITheme.CreateMatrixHeader) == "function"
        and type(Core.UITheme.SetCharacterHeader) == "function"
        and type(Core.UITheme.GetCharacterMatrixColumnWidth) == "function"
        and type(Core.UITheme.ApplyPixelBackdrop) == "function"
        and type(Core.UITheme.ApplyPixelRule) == "function"
        and type(Core.UITheme.SetPixelAnchor) == "function"
        and type(Core.AccountView.GetColumnPageByWidth) == "function"
        and type(Core.AccountView.GetScrollSurfaceWidth) == "function") then return nil, L("UPGRADE") end
    local db, errorMessage = self.Store:Initialize()
    if not db then return nil, errorMessage end
    local registered, registerError = Core:RegisterAddon(self.NAME, { version = self.VERSION, requiredAPI = 15 })
    if not registered then return nil, registerError end
    if Core.CharacterCleanup then
        local cleanup, cleanupError = Core.CharacterCleanup:RegisterOwner(self.NAME, {
            Inspect = function(character)
                local record = db.characters[character.id]
                return {
                    hasData = record ~= nil,
                    label = L("CACHE_LABEL"),
                    detail = record and L("CACHE_PRESENT") or L("CACHE_EMPTY"),
                }
            end,
            Delete = function(character)
                db.characters[character.id] = nil
                if self.GoalTargets then self.GoalTargets:RecipeStatesChanged(character.id) end
                self.RecipeService:NotifyChanged()
                self:NotifyPageChanged()
                return true
            end,
        })
        if not cleanup then return nil, cleanupError end
    end
    if Core.Events then
        Core.Events:Register("CHARACTER_ID_CHANGED", self, function(_, oldID, newID)
            self.Store:MoveCharacterID(oldID, newID)
            if self.GoalTargets then self.GoalTargets:RecipeStatesChanged(newID) end
            self.RecipeService:NotifyChanged()
            self:NotifyPageChanged()
        end)
    end
    Core.Events:Register("DATA_DOMAIN_UPDATED", self, function(_, change)
        if change.domainID == "professions" then
            self.RecipeService:NotifyChanged()
            self:NotifyPageChanged()
        end
    end)
    local page, pageError = self.AccountPage:Register()
    if not page then return nil, pageError end
    local service, serviceError = self.RecipeService:Register(self.RecipeCatalog.professions, "outputItemIDs", function(id, recipe)
        return self.Store:GetRecipeState(id, recipe.professionID, recipe.recipeID) == "learned"
    end)
    if not service then return nil, serviceError end
    if self.GoalTargets then self.GoalTargets:Initialize() end
    if self.RecipeActions then self.RecipeActions:Initialize() end
    self.MerchantRecipes:Configure(self.RecipeCatalog.professions, function(entry, recipeID)
        local items = self.MistsTeachingItems[recipeID]
        if not entry.teachingItemID then return items end
        local merged = { entry.teachingItemID }
        for _, itemID in ipairs(items or {}) do merged[#merged + 1] = itemID end
        return merged
    end, function(id, recipe)
        return self.Store:GetRecipeState(id, recipe.professionID, recipe.recipeID)
    end)
    self.initialized = true
    self.MerchantRecipeDisplay:Install()
    -- Action Center source; optional (needs Core API16 + business-providers:1).
    if self.Opportunities then self.Opportunities:Register() end
    return true
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("TRADE_SKILL_SHOW")
frame:RegisterEvent("TRADE_SKILL_UPDATE")
frame:RegisterEvent("NEW_RECIPE_LEARNED")
frame:RegisterEvent("SPELLS_CHANGED")
-- Some client builds expose this event while others do not.  The stage-0
-- probe treats it as optional, so registration must not prevent addon startup.
pcall(frame.RegisterEvent, frame, "TRADE_SKILL_LIST_UPDATE")

local pendingStateReason, pendingScanReason, scanDue, scanQueued, scanWakeAt, scanTicket, scanTimer
local function ScanClock() return GetTime and GetTime() or GetServerTime and GetServerTime() or 0 end
local function ArmScan(delay, callback)
    if C_Timer.NewTimer then return C_Timer.NewTimer(delay, callback) end
    C_Timer.After(delay, callback)
end
local function ScheduleRecipeScan(reason, delay)
    if reason == "PLAYER_LOGIN" or reason == "TRADE_SKILL_SHOW"
        or reason == "NEW_RECIPE_LEARNED" or reason == "SPELLS_CHANGED" then
        pendingStateReason = reason
    end
    pendingScanReason, scanDue = reason, ScanClock() + delay
    if scanQueued and scanWakeAt <= scanDue then return end
    if scanTimer then scanTimer:Cancel() end
    local ticket = {}
    scanTicket, scanWakeAt = ticket, scanDue
    scanQueued = true
    local function Run()
        if scanTicket ~= ticket then return end
        if not Addon.initialized then scanQueued = nil; return end
        local remaining = scanDue - ScanClock()
        if remaining > 0.000001 and C_Timer and C_Timer.After then
            scanWakeAt = scanDue
            scanTimer = ArmScan(remaining, Run)
            return
        end
        local latestReason, stateReason = pendingScanReason, pendingStateReason or pendingScanReason
        scanQueued, pendingScanReason, pendingStateReason, scanDue = nil, nil, nil, nil
        scanTicket, scanTimer, scanWakeAt = nil, nil, nil
        Addon.Collector:Scan(latestReason)
        if Addon.RecipeStateScanner then Addon.RecipeStateScanner:Start(stateReason) end
    end
    if C_Timer and C_Timer.After then scanTimer = ArmScan(delay, Run) else Run() end
end

frame:SetScript("OnEvent", function(_, event)
    if event == "ADDON_LOADED" then
        if Addon.initialized then Addon.MerchantRecipeDisplay:Install() end
        return
    end
    if event == "PLAYER_LOGIN" then
        local initialized, message = Addon:Initialize()
        if not initialized and message then
            if Core and type(Core.Print) == "function" then Core:Print(message)
            elseif DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("[YiboCrafting] " .. message) end
        end
        if initialized then ScheduleRecipeScan("PLAYER_LOGIN", 2) end
        return
    end
    if not Addon.initialized then return end
    -- TRADE_SKILL_SHOW fires before the legacy recipe list is populated.  Wait
    -- for the window/list events to settle, coalescing the burst into one scan.
    ScheduleRecipeScan(event, (event == "TRADE_SKILL_SHOW" or event == "SPELLS_CHANGED") and 0.5 or 0.2)
end)

if Core and Core.Events then
    Core.Events:Register("CORE_READY", Addon, function()
        if not Addon.initialized then
            local ok = Addon:Initialize()
            if ok then ScheduleRecipeScan("PLAYER_LOGIN", 2) end
        end
    end)
end
