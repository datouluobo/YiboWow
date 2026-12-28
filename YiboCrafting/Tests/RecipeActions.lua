-- Run from the repository root with Lua 5.1. Real Core, TaskHub and Crafting manifests.
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target)
    local env, core = hub.env, hub.core
    env.GetServerTime = function() return hub.server end
    for line in io.lines("YiboCrafting/YiboCrafting_" .. target .. ".toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then hub.load("YiboCrafting/" .. line, "YiboCrafting") end
    end
    hub.event("ADDON_LOADED", "YiboCrafting"); hub.event("PLAYER_LOGIN")
    local addon = env.YiboCrafting
    assert(addon.initialized, table.concat(env.TEST_MESSAGES, "\n"))
    local actions = addon.RecipeActions
    local driver, native = actions.driver, actions.native
    actions:Initialize()
    assert(driver == actions.driver)
    local id, altID = core.Characters:GetCurrentID(), "Player-Test-Alt"
    local roster = core.Database:GetDB().characters.byID
    roster[id].domains.professions = { state = "known", revision = 1, updatedAt = hub.server, schemaVersion = 1,
        data = { professions = { { id = 129, name = "First Aid", skillLevel = 100, maxSkillLevel = 300 } } } }
    local alt = core.Defaults:Copy(roster[id])
    alt.id, alt.name, alt.domains.identity.data.id, alt.domains.identity.data.name = altID, "Alt", altID, "Alt"
    roster[altID] = alt
    core.Characters:InvalidateAllCache()
    for _, characterID in ipairs({ id, altID }) do
        if target == "Forever" then
            addon.Store.db.characters[characterID] = { professions = { [129] = { recipes = {
                [3275] = { recipeID = 3275, name = "Bandage", learned = true, observedAt = 1 },
            }, observedAt = 1 } } }
        else
            assert(addon.Store:ApplyRecipeSpellSnapshot(characterID, 129, { [3275] = true }, addon.RecipeCatalog.catalogVersion, 1))
        end
    end
    local parent = env.CreateFrame("Frame")
    local entry = { id = 3275, professionID = 129, name = "Bandage" }
    addon.RecipeMatrix:OpenDetails(parent, entry, { context = { characters = core.Characters:GetAll() },
        getState = function(_, who) return addon.Store:GetRecipeState(who, 129, 3275) end,
        preferredCrafter = altID, appendDetails = function() end })
    local panel = parent.recipeDetails
    local row = panel.materialControls
    local button = row.demand
    row.quantity:InputText("0")
    assert(not button:IsEnabled() and button.reason == "VALID_QUANTITY_REQUIRED")
    row.quantity:InputText("4")
    assert(button:IsEnabled(), button.reason)
    local binding = assert(core.BusinessItemActions.bindings[panel.recipeHit])
    local pin = binding.payloads.pin()
    assert(pin.scope.characterID == altID)
    local provider
    for _, descriptor in ipairs(core.Contracts:List("display.readings", { major = 1 })) do
        if descriptor.providerID == pin.providerID then provider = descriptor end
    end
    local readings = assert(core.Contracts:Call(addon.NAME, provider, "Read", { refs = { pin } }))
    assert(readings.readings[1].stateKey == "learned")
    local frameID = assert(core.FloatingReadings:CreateFrame("Craft"))
    panel.recipeHit:Fire("OnClick", "MiddleButton")
    local submenu = assert(core.ItemActionsMenu:FindRow(core:Text("ITEM_ACTIONS.PIN"), 1))
    submenu:Fire("OnEnter")
    assert(core.ItemActionsMenu:FindRow("Craft", 2)):Fire("OnClick")
    assert(core.FloatingReadings:FindRef(pin)[1] == frameID)
    panel.recipeHit:Fire("OnClick", "MiddleButton")
    local function Needs() return hub.addon.Needs:List({ providerID = addon.GoalTargets.PROVIDER }) end
    button:Fire("OnClick")
    local need = assert(Needs()[1])
    assert(need.intent.scope.characterID == altID and need.intent.conditions.quantity == 4)
    assert(button.label:GetText() == core.Locale:Get(addon.NAME, "DEMAND_VIEW"))
    local located
    hub.addon.Hooks.LocateNeed = function(key) located = key; return true end
    button:Fire("OnClick")
    assert(located == need.id and #Needs() == 1)
    local selected, linked, combat = 3275, false, false
    env.InCombatLockdown = function() return combat end
    local function Event(name) driver:Fire("OnEvent", name) end
    local function Poll() driver:Fire("OnUpdate", 0.21) end
    Event("TRADE_SKILL_SHOW")
    assert(not native:IsShown() and not actions.anchor)
    local window = env.CreateFrame("Frame")
    window:SetWidth(715)
    local close = env.CreateFrame("Button", window)
    window.CloseButton = close
    close.GetCenter = function() return 680, 877 end
    close.GetLeft = function() return window:GetRight() - 54 end
    local icon, title = env.CreateFrame("Button", window), window:CreateFontString()
    local toggle = env.CreateFrame("Button", window)
    toggle.GetLeft = function() return close:GetLeft() - 72 end
    toggle.GetTop = function() return 886 end
    toggle.GetBottom = function() return 868 end
    local original = function() end
    icon:SetScript("OnClick", original)
    if target == "Forever" then
        env.ProfessionsFrame = window
        local form = env.CreateFrame("Frame")
        window.CraftingPage = env.CreateFrame("Frame")
        window.CraftingPage.SchematicForm = form
        form.OutputIcon, form.RecipeName = icon, title
        window.SearchBox = toggle
        form.GetRecipeInfo = function() return { recipeID = selected, learned = true } end
        local function Profession() return { professionID = 129 } end
        env.C_TradeSkillUI = { IsTradeSkillReady = function() return true end,
            IsTradeSkillLinked = function() return linked end, GetBaseProfessionInfo = Profession,
            GetProfessionInfoByRecipeID = Profession }
    else
        env.TradeSkillFrame = window
        env.TradeSkillSkillIcon, env.TradeSkillSkillName = icon, title
        window.Frame = { HookedFrame = window, ToggleButton = toggle, ScrollFrame = env.CreateFrame("Frame", window),
            selected_sid = 3275, hash = { [3275] = 2 } }
        env.GetTradeSkillLine = function() return "First Aid" end
        env.GetTradeSkillSelectionIndex = function() return 2 end
        env.GetTradeSkillInfo = function() return "Bandage", "optimal" end
        env.GetTradeSkillRecipeLink = function() return "|Henchant:" .. selected .. "|h" end
        env.IsTradeSkillLinked = function() return linked end
    end
    Poll()
    assert(native:IsEnabled() and actions.anchor == window, native.reason)
    local function CheckPlacement()
        local point, relative, edge, x, y = native:GetPoint(1)
        assert(point == "RIGHT" and relative == window and edge == "TOPLEFT")
        assert(window:GetLeft() + x < toggle:GetLeft() and x - native:GetWidth() > window:GetWidth() / 2)
        assert(-y - native:GetHeight() / 2 >= 10 and -y + native:GetHeight() / 2 <= 36)
    end
    CheckPlacement()
    assert(native.label:GetText() == core.Locale:Get(addon.NAME, "DEMAND_ADD_SHORT"))
    window:SetWidth(380); Poll(); assert(not native:IsShown())
    window:SetWidth(450); Poll(); CheckPlacement()
    assert(native.icon:IsShown() and native.label:GetText() == "")
    assert(native.fullLabel == core.Locale:Get(addon.NAME, "DEMAND_ADD"))
    local function Release(region, mouse, focus)
        env.TEST_MOUSE_OVER = region
        env.GetMouseFoci = function() return { focus or (region == title and window or region) } end
        driver:Fire("OnEvent", "GLOBAL_MOUSE_UP", mouse or "MiddleButton")
        return core.ItemActionsMenu:GetContext()
    end
    core.ItemActionsMenu:Hide()
    assert(not Release(icon, "LeftButton") and not Release(title, "RightButton"))
    assert(not Release(title, nil, panel) and not Release(toggle))
    if window.Frame then
        local ala = window.Frame
        window.Frame = nil; Poll()
        local scrollChild = env.CreateFrame("Frame", nil, ala.ScrollFrame)
        local listRow = env.CreateFrame("Button", nil, scrollChild)
        local child = env.CreateFrame("Button", nil, listRow)
        local offset = 0
        listRow.Frame, listRow.Parent = ala, ala
        listRow.GetDataIndex = function() return 1 + offset end
        listRow:SetScript("OnClick", original)
        ala.list, ala.hash[3276], listRow.prev_sid = { 3276, 3275 }, 9, 3276
        assert(not Release(child))
        window.Frame = ala -- late installation; no new show event
        env.GetTradeSkillRecipeLink = function(index)
            return "|Henchant:" .. (index == 9 and 3276 or selected) .. "|h"
        end
        assert(not Release(child)) -- not learned in the snapshot yet
        assert(addon.Store:ApplyRecipeSpellSnapshot(id, 129, { [3275] = true, [3276] = true }, addon.RecipeCatalog.catalogVersion, 2))
        assert(not Release(child, "LeftButton") and not Release(listRow, "RightButton"))
        local opens, open = 0, core.BusinessItemActions.OpenMenu
        core.BusinessItemActions.OpenMenu = function(self, control)
            opens = opens + 1
            return open(self, control)
        end
        actions:Initialize(); Poll(); Poll()
        assert(Release(child) and opens == 1, "late ALA row must open exactly once")
        core.BusinessItemActions.OpenMenu = open
        Poll()
        local bound = assert(core.BusinessItemActions.bindings[driver])
        assert(bound.GetIntent().objectID == 3276 and bound.payloads.pin().objectID == "129:3276")
        assert(native.readIntent().objectID == 3275 and ala.selected_sid == 3275 and listRow:GetScript("OnClick") == original)
        local rowPin = bound.payloads.pin()
        core.ItemActionsMenu:FindRow(core:Text("ITEM_ACTIONS.PIN"), 1):Fire("OnEnter")
        core.ItemActionsMenu:FindRow("Craft", 2):Fire("OnClick")
        assert(core.FloatingReadings:FindRef(rowPin)[1] == frameID and rowPin.scope.characterID == id)
        offset = 1
        assert(not bound.GetIntent() and not bound.payloads.pin())
        Poll(); assert(not Release(listRow)) -- scroll moved before repaint
        listRow.prev_sid = 3275
        assert(Release(listRow) and core.BusinessItemActions.bindings[driver].GetIntent().objectID == 3275)
        ala.list = { 3275, 3276 } -- search reuses the same slot
        Poll(); assert(not core.ItemActionsMenu:GetContext())
        listRow.prev_sid, ala.hash[3276] = 3276, 2
        assert(not Release(listRow)) -- stale Blizzard index
        ala.hash[3276] = 9
        linked = true; assert(not Release(child)); linked = false
        assert(Release(listRow) and core.BusinessItemActions.bindings[driver].GetIntent().objectID == 3276)
        combat = true; Event("PLAYER_REGEN_DISABLED")
        assert(not Release(listRow))
        combat = false; Event("PLAYER_REGEN_ENABLED")
        assert(Release(listRow))
        listRow:Hide(); Poll(); assert(not core.ItemActionsMenu:GetContext())
        window.Frame.selected_sid = 3276
        assert(not Release(icon))
        window.Frame.selected_sid = 3275
    end
    window:SetWidth(380); Poll(); assert(not native:IsShown())
    title.IsMouseOver = false
    env.GetCursorPosition = function() return 40, 650 end
    assert(Release(title).control == driver)
    title.IsMouseOver = nil
    window:SetWidth(450); Poll()
    local nativePin = core.BusinessItemActions.bindings[driver].payloads.pin()
    assert(nativePin.scope.characterID == id)
    core.ItemActionsMenu:FindRow(core:Text("ITEM_ACTIONS.PIN"), 1):Fire("OnEnter")
    core.ItemActionsMenu:FindRow("Craft", 2):Fire("OnClick")
    assert(core.FloatingReadings:FindRef(nativePin)[1] == frameID)
    assert(Release(icon).control == driver and icon:GetScript("OnClick") == original)
    selected = 3276
    assert(not core.BusinessItemActions.bindings[driver].payloads.pin())
    Poll(); assert(not core.ItemActionsMenu:GetContext())
    native:Fire("OnClick")
    assert(not native:IsEnabled() and #Needs() == 1)
    linked, selected = true, 3275
    Poll(); assert(not native:IsEnabled())
    linked, combat = false, true
    Event("PLAYER_REGEN_DISABLED"); Event("TRADE_SKILL_SHOW")
    assert(not native:IsShown() and not button:IsEnabled() and not panel.recipeHit:IsShown())
    assert(not Release(icon))
    combat = false
    Event("PLAYER_REGEN_ENABLED")
    assert(native:IsShown() and native:IsEnabled() and button:IsEnabled())
    native:Fire("OnClick")
    assert(#Needs() == 2)
    assert(native.check:IsShown() and native.fullLabel == core.Locale:Get(addon.NAME, "DEMAND_VIEW"))
    window:SetWidth(715); Poll(); CheckPlacement()
    assert(not native.icon:IsShown() and native.label:GetText() == core.Locale:Get(addon.NAME, "DEMAND_VIEW_SHORT"))
    local current = assert(hub.addon.Needs:Lookup(native.readIntent()))
    native:Fire("OnClick"); assert(located == current.id and #Needs() == 2)
    for _, item in ipairs(Needs()) do
        if item.id == current.id then assert(item.intent.scope.characterID == id and item.intent.conditions.quantity == 1) end
    end
    Event("TRADE_SKILL_CLOSE")
    assert(not native:IsShown() and not driver:IsShown() and not actions.anchor and not actions.key)
    if target == "Forever" then
        env.ProfessionsFrame, env.C_TradeSkillUI = nil, nil
        env.TradeSkillFrame = env.CreateFrame("Frame")
        env.IsTradeSkillLinked = function() return false end
        env.GetTradeSkillLine = function() return "First Aid" end
        env.GetTradeSkillSelectionIndex = function() return 1 end
        env.GetTradeSkillInfo = function() return "Bandage", "optimal" end
        env.GetTradeSkillRecipeLink = function() return "|Hspell:3275|h" end
        Event("TRADE_SKILL_SHOW")
        assert(actions.anchor == env.TradeSkillFrame and native:IsEnabled())
        env.GetTradeSkillInfo = function() return "Category", "header" end
        Poll(); assert(not native:IsEnabled())
        env.GetTradeSkillInfo = function() error("unavailable") end
        Poll(); assert(not native:IsEnabled())
        Event("TRADE_SKILL_CLOSE")
    end
    local check = core.CheckAPIVersion
    core.CheckAPIVersion = function(_, version) return version <= 15 end
    panel.renderDetails(); assert(not button:IsEnabled() and button.reason == "UPGRADE_CORE_FOREVER")
    core.CheckAPIVersion = check
    local ref = core.Contracts:Resolve("action.demands", { major = 1 })
    assert(core.Contracts:Unregister(ref.owner, ref.registrationRef))
    assert(not button:IsEnabled() and button.reason == "DEMAND_UNAVAILABLE")
    assert(core.Contracts:Register(ref.owner, hub.addon.Needs.definition))
    assert(button:IsEnabled() and button.label:GetText() == core.Locale:Get(addon.NAME, "DEMAND_VIEW"))
    panel:Hide()
    assert(not actions.detail)
    print(target .. " recipe actions OK: real needs, pins, native selection, combat, cleanup and gates")
end
