local Addon = _G.YiboReputation
function Addon:Initialize()
    if self.initialized then return true end
    if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then
        local locale = _G.YiboCore and _G.YiboCore.Locale
        self:Print(locale and locale.Get and self:T("FOREVER.WRONG_CLIENT") or "This YiboReputation manifest requires Forever."); return false
    end
    local core = _G.YiboCore
    local valid = core and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(14)
        and type(core.IsInitialized) == "function" and core:IsInitialized() and type(core.HasCapability) == "function"
    if valid then
        for name, version in pairs({ localization = 1, ["character-name-format"] = 1, ["character-identity"] = 1,
            characters = 1, ["character-cleanup"] = 2, ["account-view"] = 2, ["account-entry"] = 2,
            ["account-preview-characters"] = 1, ["account-character-admission"] = 1, ["account-surface-realm-scope"] = 1, ["account-surface-budget"] = 2,
            ["basic-input"] = 1, ["pixel-line"] = 1 }) do
            if not core:HasCapability(name, version) then valid = false end
        end
    end
    for _, group in ipairs({ { core, "RegisterAddon", "Text" }, { core and core.Locale, "Get" },
        { core and core.Characters, "GetCurrentID", "GetCurrent", "FormatName" },
        { core and core.AccountView, "RegisterPage", "NotifyPageChanged", "Toggle", "GetColumnPage", "FitRepeatedColumnWidth", "GetScrollSurfaceWidth", "UpdateColumnPager" },
        { core and core.Entry, "RegisterBusinessEntry" }, { core and core.CharacterCleanup, "RegisterOwner" },
        { core and core.Defaults, "Copy" },
        { core and core.UITheme, "CreateText", "CreateButton", "CreateScrollFrame", "CreateInput", "CreateDropdown", "ApplyPixelBackdrop", "CreatePixelBorder", "SetPixelAnchor", "GetPixelSize", "GetMatrixInsets", "GetCharacterMatrixColumnWidth", "CreateMatrixHeader" } }) do
        for index = 2, #group do if type(group[1]) ~= "table" or type(group[1][group[index]]) ~= "function" then valid = false end end
    end
    if not valid then
        if core and core.Locale and core.Locale.Get then self:Print(self:T("FOREVER.CORE_REQUIRED"))
        else self:Print("YiboReputation requires a matching YiboCore build with API 14 and current-character capabilities.") end
        return false
    end
    self.Core = core
    if not self.Store:Initialize() then self:Print(self:T("FOREVER.STORE_MISMATCH")); return false end
    local ok, err = core:RegisterAddon(self.NAME, { version = self.VERSION, requiredAPI = 14 })
    if not ok then self:Print(err); return false end
    ok, err = core.CharacterCleanup:RegisterOwner(self.NAME, {
        Inspect = function(character) return { hasData = Addon.Store.db.characters[character.id] ~= nil, label = Addon:T("FOREVER.TITLE") } end,
        Delete = function(character, _, context) return Addon.Store:Delete(character, context) end })
    if not ok then self:Print(err); return false end
    ok, err = self:RegisterMatrixPage({ ShowScopeBar = function() return true end }); if not ok then self:Print(err); return false end
    -- Optional 固定到屏幕 (API16): gated inside; the API14 baseline above is unchanged.
    if self.DisplayReadings then self.DisplayReadings:Initialize() end
    -- Optional Add to Action Center (API16 + business-item-actions:5): gated inside.
    if self.GoalTargets then self.GoalTargets:Initialize() end
    if self.MountRewards then self.MountRewards:Initialize() end
    self.initialized, self._unsupportedEvents = true, {}
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "UPDATE_FACTION", "FACTION_STANDING_CHANGED", "BAG_UPDATE_DELAYED" }) do
        local registered, reason = pcall(self.Frame.RegisterEvent, self.Frame, event)
        if not registered then self._unsupportedEvents[event] = tostring(reason) end
    end
    return true
end
SLASH_YIBOREPUTATION1 = "/yrp"
SlashCmdList.YIBOREPUTATION = function(message)
    if not Addon.initialized then
        local core = _G.YiboCore
        Addon:Print(core and core.Locale and core.Locale.Get and Addon:T("FOREVER.CORE_REQUIRED") or "YiboReputation requires YiboCore API 14."); return
    end
    local command = string.lower((message or ""):match("^%s*(%S*)") or "")
    if command == "scan" then Addon.Scanner:Scan(); Addon:Print(Addon:ScanStatus())
    elseif command == "status" then Addon:Print(Addon:ScanStatus())
    else Addon.Core.AccountView:Toggle(Addon.PAGE_ID) end
end
Addon.Frame:RegisterEvent("ADDON_LOADED")
Addon.Frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then if (...) == Addon.NAME then Addon:Initialize() end
    elseif Addon.initialized then Addon.Scanner:OnEvent(event, ...) end
end)
local core = _G.YiboCore
if core and core.Events then core.Events:Register("CORE_READY", Addon, function() Addon:Initialize() end) end
