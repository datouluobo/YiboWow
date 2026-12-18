-- ForeverActionTargetsSpec: YiboCrafting `action.targets` ("YiboCrafting:targets")
-- on Forever with the real Core, the real YiboTaskHub Forever manifest and the
-- real YiboCrafting Forever manifest (Common/GoalTargets.lua shared with Mists).
--   * provider registered on Forever (API16 + business-item-actions:5);
--   * the Forever recipe matrix binds learned character cells (craft 1 for
--     that character) and the product icon (hold 1, current realm scope);
--     unlearned / unknown cells are not bound;
--   * middle click -> Core menu -> 加入行动中心 creates the need with the
--     source defaults (no Configure, no form);
--   * Evaluate: own cast counted -> completed; other character craft progress
--     stays unknown (never completed);
--   * LookupItems marker on the bound cell;
--   * gate: API15 Core keeps the page and binds nothing.
-- Run from the workspace root: lua YiboCrafting/Tests/ForeverActionTargetsSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboCrafting ForeverActionTargetsSpec")
local Check = C.Check

local PROVIDER = "YiboCrafting:targets"
local CURRENT, ALT = "Player-Hub-1", "Player-Alt-A"
-- Forever catalog facts used below (Forever/RecipeCatalog.lua, First Aid 129):
-- 3275 Linen Bandage -> product 1251; 3276 Heavy Linen Bandage -> 2581.
local RECIPE, PRODUCT, OTHER_RECIPE = 3275, 1251, 3276

local function Configure(env)
    env.GetMouseFocus = function() return env.TEST_FOCUS end
    env.GetMouseFoci = function() return { env.TEST_FOCUS } end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsShiftKeyDown = function() return false end
end

local function Boot(options)
    options = options or {}
    local hub = H.Boot("Forever", { configure = Configure })
    local env, core = hub.env, hub.core
    env.GetServerTime = function() return hub.server end
    env.C_Spell = { GetSpellName = function(id) return id == RECIPE and "Linen Bandage" or nil end }
    if options.beforeCrafting then options.beforeCrafting(env, core) end
    for line in io.lines("YiboCrafting/YiboCrafting_Forever.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then hub.load("YiboCrafting/" .. line:gsub("\\", "/"), "YiboCrafting") end
    end
    hub.event("ADDON_LOADED", "YiboCrafting"); hub.event("PLAYER_LOGIN")
    hub.crafting = env.YiboCrafting
    return hub
end

local function Roster(hub)
    local db = hub.core.Database:GetDB()
    local current = db.characters.byID[CURRENT]
    local function Domain()
        return { state = "known", revision = 1, updatedAt = hub.server, schemaVersion = 1,
            data = { professions = { { id = 129, name = "First Aid", skillLevel = 100, maxSkillLevel = 300 } } } }
    end
    current.domains.professions = Domain()
    local alt = hub.core.Defaults:Copy(current)
    alt.id, alt.name, alt.seenOrder = ALT, "Alt", 3
    alt.domains = { identity = hub.core.Defaults:Copy(current.domains.identity), professions = Domain() }
    alt.domains.identity.data.id, alt.domains.identity.data.name = ALT, "Alt"
    db.characters.byID[ALT] = alt
    hub.core.Characters:InvalidateAllCache()
end

local function SetStates(hub, characterID, states)
    local db = hub.crafting.Store.db
    db.characters[characterID] = db.characters[characterID] or { professions = {} }
    local profession = db.characters[characterID].professions[129] or { recipes = {}, observedAt = 1 }
    db.characters[characterID].professions[129] = profession
    for recipeID, learned in pairs(states) do
        profession.recipes[recipeID] = { recipeID = recipeID, name = "R" .. recipeID, learned = learned, observedAt = 1 }
    end
end

local function Texts(menu)
    local list = {}
    for _, row in ipairs(menu:GetRows(1)) do list[#list + 1] = row.text end
    return list
end
local function Has(list, value) for _, v in ipairs(list) do if v == value then return true end end return false end
local function Click(menu, text)
    local row = menu:FindRow(text, 1)
    assert(row, "menu row missing: " .. tostring(text) .. " in {" .. table.concat(Texts(menu), "|") .. "}")
    row.scripts.OnClick(row)
end

-- Renders the Forever Crafting page and returns the matrix row for a recipe.
local function RecipeRow(hub, recipeID)
    hub.env.SlashCmdList.YIBOCRAFTING("")
    hub.flush()
    local parent = hub.core.AccountView.frame.instances.crafting
    assert(parent and parent.crafting, "crafting page rendered")
    local search = parent.crafting.search
    search:SetValue("R" .. recipeID)
    hub.crafting.AccountPage:Refresh(parent, parent.context or hub.core.AccountView.frame.context or {
        characters = hub.core.Characters:GetAll(), fields = {} })
    for _, row in ipairs(parent.crafting.panel.rows or {}) do
        if row:IsShown() and row.recipeDetailEntry and row.recipeDetailEntry.id == recipeID then return row, parent end
    end
end

do
    local hub = Boot()
    local env, core, crafting = hub.env, hub.core, hub.crafting
    local Actions, Menu = core.BusinessItemActions, core.ItemActionsMenu
    local Needs = hub.addon.Needs
    local ADD = core:Text("ITEM_ACTIONS.ADD_TO_ACTION_CENTER")
    Check(crafting.initialized, "Forever Crafting initialized")
    Check(crafting.GoalTargets.ref ~= nil, "action.targets provider registered on Forever")
    local listed
    for _, ref in ipairs(core.Contracts:List("action.targets", { major = 1 })) do if ref.providerID == PROVIDER then listed = ref end end
    Check(listed ~= nil, "Core lists YiboCrafting:targets")
    Roster(hub)
    SetStates(hub, CURRENT, { [RECIPE] = true, [OTHER_RECIPE] = false })
    SetStates(hub, ALT, { [RECIPE] = true })
    Actions:SetOptions({ mode = "middle" })

    -- Direct Normalize: one-click defaults are complete for a learned cell.
    local normalized = crafting.GoalTargets:Normalize({ intent = { providerID = PROVIDER, objectID = RECIPE,
        scope = { mode = "character", characterID = CURRENT }, conditions = { professionID = 129, executorMode = "character", quantity = 1, mode = "craft-times" } } })
    Check(normalized and normalized.intent and not normalized.needsConfiguration, "learned cell normalizes without configuration")
    Check(normalized.intent.conditions.outputItemID == PRODUCT and normalized.title:find("Linen Bandage", 1, true), "single Forever product resolved; title uses the spell name")
    local unlearned = crafting.GoalTargets:Normalize({ intent = { providerID = PROVIDER, objectID = OTHER_RECIPE,
        scope = { mode = "character", characterID = CURRENT }, conditions = { professionID = 129, executorMode = "character" } } })
    Check(unlearned == nil, "unlearned recipe cannot become a character need")
    local qty
    for _, field in ipairs(normalized.fields) do if field.id == "quantity" then qty = field end end
    Check(qty and qty.default == 1 and qty.min == 1 and qty.step == 1, "quantity field has default 1 and stepper bounds")

    -- Page: the matrix binds learned cells and the product icon.
    local row = RecipeRow(hub, RECIPE)
    Check(row ~= nil, "recipe row rendered on the Forever page")
    local characters = row.goalHits and #row.goalHits or 0
    local cellHit, altHit
    for index, hit in ipairs(row.goalHits or {}) do
        local binding = Actions.bindings[hit]
        local intent = binding and binding.GetIntent and binding.GetIntent()
        if intent and intent.scope.characterID == CURRENT then cellHit = hit end
        if intent and intent.scope.characterID == ALT then altHit = hit end
    end
    Check(characters >= 2 and cellHit and altHit, "learned character cells carry an Action Center intent")
    local otherRow = RecipeRow(hub, OTHER_RECIPE)
    local anyBound = false
    for _, hit in ipairs(otherRow and otherRow.goalHits or {}) do if Actions.bindings[hit] then anyBound = true end end
    Check(otherRow and not anyBound, "unlearned / unknown cells are not bound")
    row = RecipeRow(hub, RECIPE)
    for _, hit in ipairs(row.goalHits) do
        local binding = Actions.bindings[hit]
        if binding and binding.GetIntent().scope.characterID == CURRENT then cellHit = hit end
    end

    -- Middle click -> menu -> 加入行动中心: one-click craft 1 for this character.
    Check(Actions:Handle(cellHit, "MiddleButton") == true and Menu:IsShown(), "middle click opens the Core menu")
    Check(Has(Texts(Menu), ADD), "menu offers 加入行动中心")
    local configured
    hub.addon.Hooks.ConfigureNeed = function() configured = true; return true end
    Click(Menu, ADD)
    local list = Needs:List({ providerID = PROVIDER })
    Check(#list == 1 and not configured, "one need created with defaults, no Configure")
    local need = list[1]
    local c = need.intent.conditions
    Check(need.intent.scope.mode == "character" and need.intent.scope.characterID == CURRENT and c.mode == "craft-times"
        and c.quantity == 1 and c.professionID == 129, "default: this character crafts 1")
    Check(env.TEST_MESSAGES[#env.TEST_MESSAGES]:find("Linen Bandage", 1, true), "chat confirms the add with the recipe")

    -- Marker (LookupItems) on the bound cell.
    Actions:RefreshMarkers()
    Check(cellHit.yiboGoalMarkerH and cellHit.yiboGoalMarkerH:IsShown(), "LookupItems marker shown on the added cell")
    local items = core.Contracts:Call("YiboCrafting", core.Contracts:Resolve("action.demands", { major = 1, minMinor = 1 }), "LookupItems",
        { intents = { Actions.bindings[cellHit].GetIntent(), Actions.bindings[altHit].GetIntent() } })
    Check(items.items[1].count == 1 and items.items[2].count == 0, "LookupItems counts per character")

    -- Evaluate: active / readiness preparation until a cast is observed.
    local evaluations = crafting.GoalTargets:Evaluate({ goals = { { id = need.id, intent = need.intent, revision = 1 } } }).evaluations
    local task = evaluations[need.id].task
    Check(task and task.state == "active" and task.freshness.state == "known", "fresh need is active with known zero progress")
    -- A craft by this character completes it.
    for _, frame in ipairs(env.TEST_FRAMES) do
        if frame.events and frame.events.UNIT_SPELLCAST_SUCCEEDED then frame.scripts.OnEvent(frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", RECIPE) end
    end
    task = crafting.GoalTargets:Evaluate({ goals = { { id = need.id, intent = need.intent, revision = 1 } } }).evaluations[need.id].task
    Check(task.state == "completed", "observed cast completes the need")
    hub.run(2); Needs:Evaluate()
    Check(Needs:Get(need.id).state == "completed", "TaskHub records the completion")

    -- The alt (offline) cannot prove casts: never completed.
    Menu:Hide()
    Actions:Handle(altHit, "MiddleButton"); Click(Menu, ADD)
    local altNeed
    for _, item in ipairs(Needs:List({ providerID = PROVIDER })) do if item.intent.scope.characterID == ALT then altNeed = item end end
    task = crafting.GoalTargets:Evaluate({ goals = { { id = altNeed.id, intent = altNeed.intent, revision = 1 } } }).evaluations[altNeed.id].task
    Check(altNeed and task.state == "active" and task.freshness.state == "partial" and task.readiness == "unknown",
        "offline character progress stays unknown, never completed")

    -- Product icon: hold 1, any profession character (realm default).
    local icon = row.iconHit
    Check(icon and icon:IsShown() and Actions.bindings[icon], "product icon bound")
    local iconIntent = Actions.bindings[icon].GetIntent()
    Check(iconIntent.conditions.mode == "holding" and iconIntent.conditions.outputItemID == PRODUCT, "product icon intent is hold the product")
    Menu:Hide()
    Actions:Handle(icon, "MiddleButton"); Click(Menu, ADD)
    local hold
    for _, item in ipairs(Needs:List({ providerID = PROVIDER })) do if item.intent.conditions.mode == "holding" then hold = item end end
    Check(hold and hold.intent.scope.mode == "account" and hold.intent.conditions.quantity == 1 and hold.intent.conditions.realmScope ~= nil and not configured,
        "product add: any profession character holds 1, realm scope defaulted")
    task = crafting.GoalTargets:Evaluate({ goals = { { id = hold.id, intent = hold.intent, revision = 1 } } }).evaluations[hold.id].task
    Check(task.state == "active", "holding without Vault evidence is not completed")
    hub.addon.Hooks.ConfigureNeed = nil
end

-- Gate: API15 Core keeps Crafting running and binds nothing.
do
    local hub = Boot({ beforeCrafting = function(_, core) core.API_VERSION = 15 end })
    Check(hub.crafting.initialized and hub.crafting.GoalTargets.ref == nil, "API15: Crafting runs without the targets provider")
    local upgrade = 0
    for _, message in ipairs(hub.env.TEST_MESSAGES) do
        if message:find(hub.core.Locale:Get("YiboCrafting", "UPGRADE_CORE_FOREVER"), 1, true) then upgrade = upgrade + 1 end
    end
    Check(upgrade == 1, "API15: one upgrade line")
    Roster(hub)
    SetStates(hub, CURRENT, { [RECIPE] = true })
    local row = RecipeRow(hub, RECIPE)
    local bound = false
    for _, hit in ipairs(row and row.goalHits or {}) do if hub.core.BusinessItemActions.bindings[hit] then bound = true end end
    Check(row and not bound, "API15: matrix renders without bindings")
end

C.Done()
