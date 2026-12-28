local Addon = _G.YiboVault

function Addon:CheckCoreRequirements()
    local core = _G.YiboCore
    if not (core and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(self.REQUIRED_CORE_API)
        and type(core.HasCapability) == "function" and core:HasCapability("localization", 1)
        and type(core.IsInitialized) == "function" and core:IsInitialized()
        and core.Locale and type(core.Locale.Get) == "function"
        and type(core.RegisterAddon) == "function" and core.Contracts
        and type(core.Contracts.Register) == "function" and type(core.Contracts.NotifyChanged) == "function"
        and core.AccountView and type(core.AccountView.RegisterPage) == "function"
        and type(core.AccountView.GetRegisteredPages) == "function"
        and type(core.AccountView.BuildContext) == "function"
        and type(core.AccountView.GetScrollSurfaceWidth) == "function"
        and type(core.AccountView.GetVisibleCharacters) == "function"
        and core:HasCapability("target-features", 1)
        and core.Target and type(core.Target.GetFeatureState) == "function"
        and core:HasCapability("character-order", 1)
        and core.CharacterOrder and type(core.CharacterOrder.Apply) == "function"
        and type(core.AccountView.NotifyPageChanged) == "function"
        and type(core.AccountView.ShowPage) == "function" and type(core.AccountView.Toggle) == "function"
        and core.Entry and type(core.Entry.RegisterBusinessEntry) == "function"
        and core:HasCapability("business-services", 1)
        and core:HasCapability("character-name-format", 1)
        and core:HasCapability("basic-input", 1)
        and core:HasCapability("item-resolver", 1)
        and core:HasCapability("character-identity", 1)
        and core:HasCapability("account-entry", 2)
        and core:HasCapability("account-surface-budget", 2)
        and core:HasCapability("pixel-line", 1)
        -- Owner roster ↔ character dropdown (Core character choice).
        and core:HasCapability("adaptive-choice", 2)
        and core.UITheme and type(core.UITheme.CreateAdaptiveChoice) == "function"
        and core.Characters and type(core.Characters.GetCurrent) == "function"
        and type(core.Characters.GetCurrentID) == "function"
        and type(core.Characters.GetAllCached) == "function"
        and type(core.Characters.GetAll) == "function" and type(core.Characters.Get) == "function"
        and type(core.Characters.FormatName) == "function"
        and core.UITheme and type(core.UITheme.CreateInput) == "function"
        and type(core.UITheme.CreateDropdown) == "function"
        and core.UITheme.Geometry and type(core.UITheme.Geometry.characterRosterMinWidth) == "number"
        and type(core.UITheme.MeasureText) == "function"
        and type(core.UITheme.ApplyPixelBackdrop) == "function" and type(core.UITheme.GetPixelSize) == "function"
        and type(core.UITheme.SetPixelAnchor) == "function"
        and core.ItemResolver and type(core.ItemResolver.Parse) == "function"
        and type(core.ItemResolver.GetInfo) == "function"
        and type(core.ItemResolver.Request) == "function") then
        if core and core.Locale and type(core.Locale.Get) == "function" then
            Addon:PrintBootstrap(Addon:T("BOOT.CORE_REQUIRED"))
        else
            Addon:PrintBootstrap("Requires a matching YiboCore build with API 15 and localization:1. Please upgrade Core.")
        end
        return nil
    end
    return core
end

function Addon:RegisterWithCore()
    local core = self:CheckCoreRequirements()
    if not core then return false end
    self.Core = core
    local registered, registerError = core:RegisterAddon(self.NAME, { version = self.VERSION, requiredAPI = self.REQUIRED_CORE_API })
    if not registered then self:Print(registerError or self:T("ERROR.CORE_REGISTER")); return false end
    if core.CharacterCleanup and type(core.CharacterCleanup.RegisterOwner) == "function" then
        local cleanup, cleanupError = core.CharacterCleanup:RegisterOwner(self.NAME, {
            Inspect = function(character) return Addon:InspectCharacter(character) end,
            Delete = function(character) return Addon:DeleteCharacter(character) end,
        })
        if not cleanup then self:Print(cleanupError or self:T("ERROR.CLEANUP_REGISTER")); return false end
    end
    local page, pageError = self.AccountPage:Register()
    if not page then self:Print(pageError or self:T("ERROR.PAGE_REGISTER")); return false end
    if self.GoalTargets then self.GoalTargets:Initialize() end
    local service, serviceError = self.Items:RegisterService()
    if not service then self:Print(serviceError); return false end
    -- Optional: needs Core API16 + business-providers:1; Vault runs without it.
    if self.Opportunities then self.Opportunities:Initialize() end
    if core.Events and not self.mailTransitMoneyListener then
        local function RefreshMoney(_, descriptor, change)
            if descriptor.name == "mail.items" and descriptor.version.major == 1 and descriptor.version.minor >= 2
                and (type(change) ~= "table" or change.transfersUnchanged ~= true) then
                core.AccountView:NotifyPageChanged(self.AccountPage.ID)
            end
        end
        for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
            core.Events:Register(event, self, RefreshMoney)
        end
        self.mailTransitMoneyListener = true
    end
    return true
end
