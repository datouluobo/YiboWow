local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local count = 0
local function check(v, message) count = count + 1; assert(v, message) end
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Boot(target)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    local view = core.AccountView
    local state = "missing"
    core.AddonStatus.Get = function(_, name)
        return { state = state, availability = "known", installed = state ~= "missing" }
    end
    view:ShowPage("overview")
    local function find(name)
        for _, button in ipairs(view.frame.navButtons) do
            if button.shown and button.discoveryAddon == name then return button end
        end
    end
    local addon
    for _, item in ipairs(core.AddonCatalog) do if item.accountPageID then addon = item; break end end
    check(addon ~= nil, target .. ": catalog account page")
    local button = find(addon.name)
    check(button ~= nil, target .. ": missing discovery visible")
    check(button.label:GetText():find(core:Text("CORE.NOT_INSTALLED"), 1, true) ~= nil, target .. ": missing label")
    button.scripts.OnClick(button)
    local about = view.frame.instances.about
    local row = about.addonRowsByName[addon.name]
    check(view.activePageID == "about" and row ~= nil, target .. ": about destination")
    check(not row.linkButton or row.linkOpen, target .. ": link expanded")
    state = "installed-disabled"
    view:ShowPage("overview")
    button = find(addon.name)
    check(button and button.label:GetText():find(core:Text("CORE.INSTALLED_DISABLED"), 1, true), target .. ": disabled label")
    state = "unavailable"
    view:ShowPage("overview")
    button = find(addon.name)
    check(button and button.label:GetText():find(core:Text("CORE.ADDON_STATUS_UNAVAILABLE"), 1, true), target .. ": unknown state")
    assert(core:RegisterAddon(addon.name, {}))
    local definition = { id = addon.accountPageID, title = "Registered", Create = function() end, Refresh = function() end }
    check(view:RegisterPage(addon.name, definition), target .. ": late page registration")
    view:RefreshNavigation()
    check(not find(addon.name), target .. ": registered page replaces discovery")
    view:UnregisterPage(addon.accountPageID)
    view:GetSettings().pages[addon.accountPageID] = false
    view:RefreshNavigation()
    check(not find(addon.name), target .. ": saved hidden page")
    for _, item in ipairs(core.AddonCatalog) do
        if not item.accountPageID then check(not find(item.name), target .. ": settings-only excluded") end
    end
end
print("PASS navigation discovery: " .. count .. " checks")


