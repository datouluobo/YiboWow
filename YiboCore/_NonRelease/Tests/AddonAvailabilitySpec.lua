-- A2: Addon-presence gating (`addon-availability:1`). Every Core UI element
-- that exists only for one business addon follows Core.Addons. Covers the
-- Action Center (`action.demands`) item `+` button, gesture, tooltip line and
-- settings block, help cards / notes, and cleanup text, on each target, with
-- no provider, a late provider, and unregistration.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/AddonAvailabilitySpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local function Configure(env)
    env.TEST_GUID = "Player-Avail-1"
    env.GetMouseFocus = function() return env.TEST_FOCUS end
    env.GetMouseFoci = function() return { env.TEST_FOCUS } end
end

local function SettingsHeadings(core)
    local list = {}
    for _, row in ipairs(core.AccountView.frame.instances.settings.rows) do
        if row.shown ~= false and row.controlType == "heading" then list[#list + 1] = row:GetText() end
    end
    return table.concat(list, "\n")
end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Boot(target, nil, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:HasCapability("addon-availability", 1) and core:HasCapability("business-item-actions", 4), target .. ": capabilities")
    local actions, addons = core.BusinessItemActions, core.Addons
    local title = core:Text("CORE.ADD_TO_ACTION_CENTER")

    -- 1. No Action Center: every Action Center surface is hidden.
    Check(not addons:IsFeatureAvailable("action-center") and not actions:IsAvailable(), target .. ": unavailable without a provider")
    core.AccountView:ShowSettings("core"); flush()
    Check(not core.AccountView._pages.settings.lastError, target .. ": general settings render")
    Check(core.AccountView.settingsTargetPageID == "general", target .. ": legacy core target opens 常规 (item actions)")
    Check(not SettingsHeadings(core):find(title, 1, true), target .. ": no 添加到行动中心 block without TaskHub")

    core:RegisterAddon("FixtureSource", {})
    local control = env.CreateFrame("Button", nil, env.UIParent)
    control:Show()
    local intent = { providerID = "FixtureSource:targets", targetType = "item", objectID = 1, scope = { mode = "account" } }
    Check(actions:Bind(control, { owner = "FixtureSource", GetIntent = function() return intent end }), target .. ": bind still accepted")
    env.TEST_FOCUS = control
    actions:SetOptions({ mode = "menu" })
    actions:RefreshHover(); actions:ShowMenu(control)
    Check(control.yiboItemMenu and not control.yiboItemMenu.shown, target .. ": `+` button hidden without a provider")
    actions:SetOptions({ mode = "middle" })
    Check(not actions:Matches("MiddleButton") and actions:Handle(control, "MiddleButton") == false, target .. ": gesture not consumed without a provider")
    local lines = actions:TooltipLines({ { kind = "text", text = "Item" } }, control)
    Check(#lines == 1, target .. ": no add-gesture tooltip line without a provider")

    -- 2. Late provider: the same binding lights up, settings re-render.
    local changes = {}
    core.Events:Register("ADDON_AVAILABILITY_CHANGED", changes, function(_, change) changes[#changes + 1] = change end)
    core:RegisterAddon("FixtureHub", {})
    local ref = core.Contracts:Register("FixtureHub", { kind = "service", name = "action.demands", providerID = "FixtureHub:demands",
        version = { major = 1, minor = 1 }, methods = { Add = function() return { id = "g1" } end, Lookup = function() return nil end,
            LookupItems = function(request) return { items = {} } end } })
    Check(ref and addons:IsFeatureAvailable("action-center") and actions:IsAvailable(), target .. ": available after late registration")
    Check(#changes == 1 and changes[1].feature == "action-center" and changes[1].available == true, target .. ": change notified once")
    flush()
    Check(SettingsHeadings(core):find(title, 1, true), target .. ": settings block appears after the provider registers")
    Check(actions:Matches("MiddleButton"), target .. ": gesture active")
    lines = actions:TooltipLines({ { kind = "text", text = "Item" } }, control)
    Check(#lines == 2, target .. ": tooltip gains the gesture line")
    actions:SetOptions({ mode = "menu" })
    actions:ShowMenu(control)
    Check(control.yiboItemMenu.shown, target .. ": `+` button shown with a provider")

    -- 3. Provider unregisters (disabled / unloaded): hidden again.
    core.Contracts:Unregister("FixtureHub", ref); flush()
    Check(not actions:IsAvailable() and not control.yiboItemMenu.shown, target .. ": hidden again after unregister")
    Check(#changes == 2 and changes[2].available == false, target .. ": unregister notified")
    Check(not SettingsHeadings(core):find(title, 1, true), target .. ": settings block removed after unregister")

    -- 4. Incompatible major version counts as unavailable.
    core.Contracts:Register("FixtureHub", { kind = "service", name = "action.demands", providerID = "FixtureHub:demands",
        version = { major = 2, minor = 0 }, methods = { Add = function() end } })
    Check(not actions:IsAvailable(), target .. ": incompatible contract version is unavailable")

    -- 5. Help: cards only for addons available on this target.
    core.AccountView:ShowPage("help"); flush()
    local help = core.AccountView.frame.instances.help
    local shown = 0
    for _, card in ipairs(help.cards) do
        if card.shown then
            shown = shown + 1
            Check(card.addonName == core.NAME or addons:IsAvailable(card.addonName), target .. ": shown help card is available: " .. tostring(card.addonName))
        end
    end
    Check(shown == 1 and help.cards[1].shown and help.cards[1].addonName == core.NAME and #help.cards > 1, target .. ": only the Core help card with no business addon loaded (" .. shown .. ")")
    local policies = core._private.target.addons
    local someAddon = next(policies)
    if someAddon then
        core:RegisterAddon(someAddon, {})
        core.AccountView:RefreshPage(); flush()
        local found = false
        for _, card in ipairs(help.cards) do if card.addonName == someAddon and card.shown then found = true end end
        local hasCard = policies[someAddon].operation ~= nil
        Check(found == hasCard, target .. ": help card follows " .. someAddon .. " connecting")
    end
    for _, line in ipairs(help.notes) do
        if line.shown then Check(line.addonName == core.NAME or addons:IsAvailable(line.addonName), target .. ": help note gated") end
    end

    -- 6. Cleanup text lists only owners that could hold data.
    local db = core.Database:GetDB()
    db.characters.byID["Other-1"] = { id = "Other-1", name = "Other", realm = "", class = "MAGE", level = 10, seenOrder = 9 }
    db.characters.seenOrder["Other-1"] = 9
    core.Characters:InvalidateAllCache()
    local impact = core.CharacterCleanup:GetImpact("Other-1")
    for name in pairs(impact.owners) do
        Check(addons:MayHoldData(name), target .. ": cleanup names only addons that may hold data: " .. name)
    end
    local missing
    for name, policy in pairs(policies) do if policy.cleanupKey and name ~= someAddon then missing = name end end
    if missing then
        Check(impact.owners[missing] == nil, target .. ": never-installed " .. missing .. " not mentioned")
        db.characterDataOwners = db.characterDataOwners or {}
        db.characterDataOwners[missing] = true
        impact = core.CharacterCleanup:GetImpact("Other-1")
        Check(impact.owners[missing] ~= nil, target .. ": previously registered owner still listed when not loaded")
    end
end

print("PASS addon availability gating: " .. checks .. " checks")
