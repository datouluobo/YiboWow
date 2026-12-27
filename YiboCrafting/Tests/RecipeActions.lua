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
    assert(not native:IsEnabled() and native.reason == "NATIVE_SELECTION")
    local window = env.CreateFrame("Frame")
    if target == "Forever" then
        env.ProfessionsFrame = window
        local form = env.CreateFrame("Frame")
        window.CraftingPage = env.CreateFrame("Frame")
        window.CraftingPage.SchematicForm = form
        form.GetRecipeInfo = function() return { recipeID = selected, learned = true } end
        local function Profession() return { professionID = 129 } end
        env.C_TradeSkillUI = { IsTradeSkillReady = function() return true end,
            IsTradeSkillLinked = function() return linked end, GetBaseProfessionInfo = Profession,
            GetProfessionInfoByRecipeID = Profession }
    else
        env.TradeSkillFrame = window
        env.GetTradeSkillLine = function() return "First Aid" end
        env.GetTradeSkillSelectionIndex = function() return 2 end
        env.GetTradeSkillInfo = function() return "Bandage", "optimal" end
        env.GetTradeSkillRecipeLink = function() return "|Henchant:" .. selected .. "|h" end
        env.IsTradeSkillLinked = function() return linked end
    end
    Poll()
    assert(native:IsEnabled() and actions.anchor == window, native.reason)
    selected = 3276
    native:Fire("OnClick")
    assert(not native:IsEnabled() and #Needs() == 1)
    linked, selected = true, 3275
    Poll(); assert(not native:IsEnabled())
    linked, combat = false, true
    Event("PLAYER_REGEN_DISABLED"); Event("TRADE_SKILL_SHOW")
    assert(not native:IsShown() and not button:IsEnabled())
    combat = false
    Event("PLAYER_REGEN_ENABLED")
    assert(native:IsShown() and native:IsEnabled() and button:IsEnabled())
    native:Fire("OnClick")
    assert(#Needs() == 2)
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
