local Addon = _G.YiboCrafting
function Addon:Initialize()
    if self.initialized then return true end
    if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then
        local locale = _G.YiboCore and _G.YiboCore.Locale
        self:Print(locale and locale.Get and self:T("FOREVER.WRONG_CLIENT") or "This YiboCrafting manifest requires Forever."); return false
    end
    local core = _G.YiboCore
    local valid = core and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(15)
        and type(core.IsInitialized) == "function" and core:IsInitialized() and type(core.HasCapability) == "function"
    if valid then
        for name, version in pairs({ localization = 1, ["character-name-format"] = 1, ["character-display-name"] = 1, ["character-identity"] = 1,
            characters = 1, ["data-domains"] = 1, ["profession-profile"] = 1, events = 1, ["character-cleanup"] = 2, ["account-view"] = 2, ["account-entry"] = 2, ["settings-workbench"] = 2,
            ["account-preview-characters"] = 1, ["account-character-admission"] = 1, ["account-surface-realm-scope"] = 1,
            ["account-surface-budget"] = 2, ["account-compact-layout"] = 1, ["basic-input"] = 1, ["pixel-line"] = 1, ["item-resolver"] = 2,
            ["business-services"] = 1 }) do
            if not core:HasCapability(name, version) then valid = false end
        end
    end
    for _, group in ipairs({ { core, "RegisterAddon", "Text" }, { core and core.Locale, "Get" },
        { core and core.Characters, "GetCurrentID", "GetCurrent", "Get", "GetAllCached", "FormatName", "DisplayName", "GetDisplayColor" },
        { core and core.AccountView, "RegisterPage", "NotifyPageChanged", "Toggle", "ShowPage", "GetSettings", "GetColumnPageByWidth", "UpdateColumnPager", "GetScrollSurfaceWidth" },
        { core and core.Entry, "RegisterBusinessEntry" }, { core and core.CharacterCleanup, "RegisterOwner" }, { core and core.Client, "IsInCombat" },
        { core and core.ItemResolver, "GetInfo", "Parse", "Request" }, { core and core.Defaults, "Copy" }, { core and core.DataDomains, "Get" },
        { core and core.Events, "Register", "Unregister" }, { core and core.Contracts, "Resolve", "Call", "Register", "NotifyChanged" },
        { core and core.UITheme, "CreateText", "CreateButton", "CreateCheckbox", "MeasureText", "CreateScrollFrame", "CreateInput", "AttachClearButton", "CreateDropdown", "ShowTooltip",
            "CreateMatrixHeader", "SetCharacterHeader", "GetPixelSize", "SetPixelAnchor", "ApplyPixelBackdrop", "ApplyPixelRule",
            "GetMatrixInsets", "GetCharacterMatrixColumnWidth", "GetIconTextColumnWidth", "CreateCurrentCharacterOutline", "UpdateCurrentCharacterColumnOutline",
            "ApplyDataColumnTints", "GetDataRowColor" } }) do
        for index = 2, #group do if type(group[1]) ~= "table" or type(group[1][group[index]]) ~= "function" then valid = false end end
    end
    if not valid then
        if core and core.Locale and core.Locale.Get then self:Print(self:T("FOREVER.CORE_REQUIRED"))
        else self:Print("YiboCrafting requires YiboCore API 15 with character display names.") end
        return false
    end
    self.Core = core
    if not self.Store:Initialize() then self:Print(self:T("FOREVER.STORE_MISMATCH")); return false end
    local ok, err = core:RegisterAddon(self.NAME, { version = self.VERSION, requiredAPI = 15 })
    if not ok then self:Print(err); return false end
    ok, err = core.CharacterCleanup:RegisterOwner(self.NAME, {
        Inspect = function(character) return { hasData = Addon.Store.db.characters[character.id] ~= nil, label = Addon:T("FOREVER.TITLE") } end,
        Delete = function(character, _, context) return Addon.Store:Delete(character, context) end })
    if not ok then self:Print(err); return false end
    ok, err = self.AccountPage:Register(); if not ok then self:Print(err); return false end
    ok, err = self.RecipeService:Register(self.RecipeCatalog, "products", function(id, recipe)
        return self.Store:GetRecipeState(id, recipe.professionID, recipe.recipeID) == "learned"
    end)
    if not ok then self:Print(err); return false end
    self.MerchantRecipes:Configure(self.RecipeCatalog, function(entry) return entry.teachingItems end,
        function(id, recipe) return self.Store:GetRecipeState(id, recipe.professionID, recipe.recipeID) end)
    self.initialized, self._unsupportedEvents = true, {}
    self.MerchantRecipeDisplay:Install()
    -- Action Center sources; optional (need Core API16). The minimum Core
    -- API15 above is unchanged: below API16 only these two stop.
    if self.GoalTargets then self.GoalTargets:Initialize() end
    if self.RecipeActions then self.RecipeActions:Initialize() end
    if self.Opportunities then self.Opportunities:Register() end
    core.Events:Register("DATA_DOMAIN_UPDATED",self,function(_,change)
        if change.domainID=="professions" and change.characterID==core.Characters:GetCurrentID() then
            Addon:NotifyChanged(); Addon.Scanner:Request()
        elseif change.domainID=="professions" then
            Addon.MerchantRecipeDisplay:Refresh()
        end
    end)
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED", "SKILL_LINES_CHANGED" }) do
        local registered, reason = pcall(self.Frame.RegisterEvent, self.Frame, event)
        if not registered then self._unsupportedEvents[event] = tostring(reason) end
    end
    return true
end
SLASH_YIBOCRAFTING1 = "/ycr"
SlashCmdList.YIBOCRAFTING = function(message)
    if not Addon.initialized then
        local core = _G.YiboCore
        Addon:Print(core and core.Locale and core.Locale.Get and Addon:T("FOREVER.CORE_REQUIRED") or "YiboCrafting requires YiboCore API 15."); return
    end
    local command = string.lower((message or ""):match("^%s*(%S*)") or "")
    if command == "scan" then Addon.Scanner:Scan(); Addon:Print(Addon.AccountPage:Status())
    elseif command == "report" then Addon.Scanner:Scan(); Addon.Scanner:Report()
    elseif command == "status" then Addon:Print(Addon.AccountPage:Status())
    else Addon.Core.AccountView:Toggle(Addon.PAGE_ID) end
end
Addon.Frame:RegisterEvent("ADDON_LOADED")
Addon.Frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if (...) == Addon.NAME then Addon:Initialize() end
        if Addon.initialized then Addon.MerchantRecipeDisplay:Install() end
    elseif Addon.initialized then Addon.Scanner:OnEvent(event, ...) end
end)
local core = _G.YiboCore
if core and core.Events then core.Events:Register("CORE_READY", Addon, function() Addon:Initialize() end) end
