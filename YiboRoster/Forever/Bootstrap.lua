local name, Addon = ...
Addon.VERSION = "0.2.0"
-- API15: adaptive-choice:1 (result segments, faction choice) and
-- character-display-name:1 (row names) are API15 capabilities.
Addon.REQUIRED_CORE_API = 15

-- Wrong-target guard: stop before any SavedVariables access or registration.
if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then
    Addon.StartupMessage("wrongTarget")
    return
end

-- Exactly the Core capabilities this addon calls.
local capabilities = {
    localization = 1,                    -- owner resources
    characters = 1,                      -- Characters:Get / GetCurrentID
    ["character-display-name"] = 1,      -- Characters:DisplayName / GetDisplayColor
    ["character-cleanup"] = 1,           -- CharacterCleanup:RegisterOwner
    ["account-view"] = 2,                -- RegisterPage, NotifyPageChanged, Toggle, row pager
    ["data-domains"] = 1,                -- identity and professions domains
    ["profession-profile"] = 1,          -- primary professions by skill line
    ["target-features"] = 1,             -- Target:GetProfessionSlots
    events = 1,                          -- DATA_DOMAIN_UPDATED
    ["pixel-line"] = 1,                  -- CreatePixelRule / ApplyPixelBackdrop
    ["adaptive-choice"] = 1,             -- CreateAdaptiveChoice
    ["basic-input"] = 1,                 -- CreateInput (saved plan names)
    -- Independent entry: RegisterBusinessEntry with defaultChannels (three
    -- channels incl. the built-in bar) is account-entry:2.
    ["account-entry"] = 2,
    -- Hover-only preview columns (GetPreviewFieldDefinitions / ResetPreviewFields
    -- in 字段与悬停) are rendered by the settings workbench.
    ["settings-workbench"] = 2,
}
local viewMethods = { "RegisterPage", "NotifyPageChanged", "Toggle", "GetColumnPage", "UpdateColumnPager",
    "GetColumnPagerWidth" }
local themeMethods = { "CreateBusinessTabs", "CreateAdaptiveChoice", "CreateButton", "CreateDropdown", "CreateCheckbox",
    "CreateScrollFrame", "CreateText", "CreateInput", "MeasureText", "CreatePixelRule", "ApplyPixelBackdrop",
    "BindTooltip", "ClearTooltip", "GetDataRowColor" }

local function HasMethods(object, names)
    if type(object) ~= "table" then return false end
    for _, method in ipairs(names) do
        if type(object[method]) ~= "function" then return false end
    end
    return true
end

local function CheckCore(core)
    if not (core and core.IsInitialized and core:IsInitialized() and core.CheckAPIVersion
        and core:CheckAPIVersion(Addon.REQUIRED_CORE_API) and core.HasCapability) then return false end
    for capability, version in pairs(capabilities) do
        if not core:HasCapability(capability, version) then return false end
    end
    return HasMethods(core.UITheme, themeMethods) and HasMethods(core.AccountView, viewMethods)
        and HasMethods(core.Characters, { "Get", "GetCurrentID", "DisplayName", "GetDisplayColor" })
        and HasMethods(core.Target, { "GetProfessionSlots" }) and HasMethods(core.DataDomains, { "Get" })
        and HasMethods(core.Entry, { "RegisterBusinessEntry" })
end

local function Initialize()
    local core = _G.YiboCore
    if not CheckCore(core) then Addon.StartupMessage("incompatible"); return nil end
    -- Save data first: a store of another shape is left untouched.
    local store = Addon.Data.OpenStore(_G.YiboRosterForeverDB)
    if not store then Addon.StartupMessage("badStore"); return nil end
    Addon.core = core
    Addon.RegisterLocale(core)
    local slots = core.Target:GetProfessionSlots()
    Addon.professionSlots = math.max(1, math.min(3, tonumber(slots and slots.primary) or 2))
    Addon.db = store

    local registered, err = core:RegisterAddon(name, { version = Addon.VERSION, requiredAPI = Addon.REQUIRED_CORE_API })
    if not registered then return nil, err end
    registered, err = core.CharacterCleanup:RegisterOwner(name, {
        Inspect = function(character)
            return { hasData = Addon.Data.References(store, character.id), label = Addon:T("title") }
        end,
        -- Saved rows of a deleted character are marked "角色已不存在",
        -- never dropped silently.
        Delete = function(character)
            Addon.Data.MarkDeleted(store, character)
            Addon.Session.OnCharacterDeleted(character)
            Addon.rosterDirty = true
            Addon.Notify()
            return true
        end,
    })
    if not registered then return nil, err end
    registered, err = Addon.RegisterPage()
    if not registered then return nil, err end
    registered, err = Addon.RegisterEntry()
    if not registered then return nil, err end
    _G.YiboRosterForeverDB = store
    core.Events:Register("DATA_DOMAIN_UPDATED", Addon, function(_, payload)
        local domain = type(payload) == "table" and payload.domainID
        if domain == "professions" or domain == "identity" then
            Addon.rosterDirty = true
            Addon.Notify()
        end
    end)
    SLASH_YIBOROSTER1 = "/yrs"
    SlashCmdList.YIBOROSTER = function() core.AccountView:Toggle(Addon.pageID) end
    return true
end

if Addon.startup then return end
local frame = CreateFrame("Frame")
Addon.startup = frame
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event)
    self:UnregisterEvent(event)
    if Addon.initialized then return end
    local ok, err = Initialize()
    Addon.initialized = ok == true
    if not ok and err then Addon.StartupMessage("startFailed", tostring(err)) end
end)
