local Addon = _G.YiboBuilds
local talentEvents = { TRAIT_CONFIG_UPDATED = true, TRAIT_NODE_CHANGED = true,
    TRAIT_TREE_CURRENCY_INFO_UPDATED = true, PLAYER_TALENT_UPDATE = true, ACTIVE_TALENT_GROUP_CHANGED = true }
local enchantEvents = { TRADE_SKILL_SHOW = true, TRADE_SKILL_CLOSE = true,
    TRADE_SKILL_DATA_SOURCE_CHANGED = true, TRADE_SKILL_LIST_UPDATE = true, TRADE_SKILL_DETAILS_UPDATE = true }
function Addon:Initialize()
    if self.initialized then return true end
    if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then
        local locale = _G.YiboCore and _G.YiboCore.Locale
        self:Print(locale and locale.Get and self:T("FOREVER.WRONG_CLIENT") or "This YiboBuilds manifest requires Forever."); return false
    end
    local core = _G.YiboCore
    local valid = core and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(15)
        and type(core.IsInitialized) == "function" and core:IsInitialized() and type(core.HasCapability) == "function"
    if valid then
        for name, version in pairs({ localization = 1, ["item-resolver"] = 1, ["character-name-format"] = 1, ["character-identity"] = 1,
            characters = 1, ["character-cleanup"] = 2, ["account-view"] = 2, ["account-entry"] = 2,
            ["account-preview-characters"] = 1, ["account-character-admission"] = 1, ["account-surface-realm-scope"] = 1, ["account-surface-budget"] = 2,
            ["basic-input"] = 1, ["pixel-line"] = 1, ["adaptive-choice"] = 2 }) do
            if not core:HasCapability(name, version) then valid = false end
        end
    end
    for _, group in ipairs({ { core, "RegisterAddon", "Text" }, { core and core.Locale, "Get" },
        { core and core.Characters, "GetCurrentID", "GetCurrent", "FormatName" },
        { core and core.AccountView, "RegisterPage", "NotifyPageChanged", "Toggle" },
        { core and core.Entry, "RegisterBusinessEntry" }, { core and core.CharacterCleanup, "RegisterOwner" },
        { core and core.ItemResolver, "GetInfo", "Parse" }, { core and core.Defaults, "Copy" },
        { core and core.UITheme, "CreateText", "CreateButton", "CreateScrollFrame", "CreateInput", "CreateDropdown", "CreateAdaptiveChoice", "GetCharacterNameColor", "ApplyPixelBackdrop",
            "GetPixelSize", "SetPixelAnchor", "CreateMatrixHeader", "SetMatrixHeader", "GetDataRowColor" } }) do
        for index = 2, #group do if type(group[1]) ~= "table" or type(group[1][group[index]]) ~= "function" then valid = false end end
    end
    local geometry = core and core.UITheme and core.UITheme.Geometry
    if not valid or not geometry or type(geometry.characterRosterMinWidth) ~= "number" then
        if core and core.Locale and core.Locale.Get then self:Print(self:T("FOREVER.CORE_REQUIRED"))
        else self:Print("YiboBuilds requires a matching YiboCore build with API 15 and current-character capabilities.") end
        return false
    end
    self.Core = core
    if not self.Store:Initialize() then self:Print(self:T("FOREVER.STORE_MISMATCH")); return false end
    if self.StatMonitor then self.StatMonitor.db = self.Store.db end
    local ok, err = core:RegisterAddon(self.NAME, { version = self.VERSION, requiredAPI = 15 })
    if not ok then self:Print(err); return false end
    ok, err = core.CharacterCleanup:RegisterOwner(self.NAME, {
        Inspect = function(character)
            local db = Addon.Store.db
            local id=character.id
            return { hasData = (Addon.StatMonitor and Addon.StatMonitor:History(id) ~= nil) or self.Store:HasSnapshot(id) or (db.characters[id] ~= nil or (db.talents or {})[id] ~= nil)
                or (type(db.equipmentBaselines) == "table" and db.equipmentBaselines[id] ~= nil), label = Addon:T("FOREVER.TITLE") }
        end,
        Delete = function(character, _, context) return Addon.Store:Delete(character, context) end })
    if not ok then self:Print(err); return false end
    ok, err = self.AccountPage:Register(); if not ok then self:Print(err); return false end
    if self.CraftingLinks then self.CraftingLinks:Initialize() end
    -- Optional Add to Action Center (API16 + business-item-actions:5); gated inside.
    if self.GoalTargets then self.GoalTargets:Initialize() end
    self.initialized, self._unsupportedEvents = true, {}
    if self.StatMonitor then self.StatMonitor:Initialize() end
    local function Register(event)
        local registered, reason = pcall(self.Frame.RegisterEvent, self.Frame, event)
        if not registered then self._unsupportedEvents[event] = tostring(reason) end
    end
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "UNIT_INVENTORY_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do Register(event) end
    for event in pairs(talentEvents) do Register(event) end
    for event in pairs(enchantEvents) do Register(event) end
    return true
end
SLASH_YIBOBUILDS1 = "/ybb"
SlashCmdList.YIBOBUILDS = function(message)
    if not Addon.initialized then
        local core = _G.YiboCore
        Addon:Print(core and core.Locale and core.Locale.Get and Addon:T("FOREVER.CORE_REQUIRED") or "YiboBuilds requires YiboCore API 15."); return
    end
    local command = string.lower((message or ""):match("^%s*(%S*)") or "")
    if command == "scan" then Addon.Scanner:Scan(true); Addon:Print(Addon.AccountPage:Status())
    elseif command == "status" then Addon:Print(Addon.AccountPage:Status())
    else Addon.Core.AccountView:Toggle(Addon.PAGE_ID) end
end
Addon.Frame:RegisterEvent("ADDON_LOADED")
Addon.Frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then if (...) == Addon.NAME then Addon:Initialize() end
    elseif Addon.initialized and event == "BAG_UPDATE_DELAYED" then
        if Addon.Scanner.inWorld then Addon.AccountPage:RefreshOpenDetail() end
    elseif Addon.initialized then
        Addon.Scanner:OnEvent(event, ...)
        if event == "PLAYER_ENTERING_WORLD" then
            Addon.Talents:Cancel()
            Addon.Talents:Request()
        elseif event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
            Addon.Talents:Cancel()
            Addon:NotifyChanged()
        elseif talentEvents[event] then
            Addon.Talents:Request()
            if event == "TRAIT_CONFIG_UPDATED" or event == "PLAYER_TALENT_UPDATE" or event == "ACTIVE_TALENT_GROUP_CHANGED" then
                Addon.Scanner:Request(false)
            end
        elseif enchantEvents[event] then
            Addon:NotifyChanged()
        end
    end
end)
local core = _G.YiboCore
if core and core.Events then core.Events:Register("CORE_READY", Addon, function() Addon:Initialize() end) end
