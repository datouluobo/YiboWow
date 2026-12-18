-- ForeverActionTargetsSpec: YiboBuilds `action.targets` on Forever
-- (Forever/GoalTargets.lua) with the real Core, the real YiboTaskHub Forever
-- manifest and the real YiboBuilds Forever manifest.
--   * provider registered (API16 + business-item-actions:5);
--   * an Enchanting candidate row (BindCandidate, as RenderEnchantCandidates
--     binds it) -> middle click -> Core menu -> 加入行动中心 adds
--     "apply this enchant to this equipped item" with no Configure;
--   * Evaluate reads the saved equipment snapshot: not applied -> active;
--     link with the recipe's permanent enchant -> completed; item replaced
--     -> invalid; no snapshot -> unknown;
--   * gems / recipes without a known enchantment are refused; LookupItems
--     marker; API15 gate.
-- Run from the workspace root: lua YiboBuilds/_NonRelease/Tests/ForeverActionTargetsSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboBuilds ForeverActionTargetsSpec")
local Check = C.Check
local PROVIDER, CURRENT, ALT = "YiboBuilds:targets", "Player-Hub-1", "Player-Builds-Alt"
local RECIPE, ITEM, SLOT = 7418, 2575, 5 -- 7418 applies permanent enchantment 41 (Forever DB2)

local function Boot(options)
    options = options or {}
    local hub = H.Boot("Forever", { configure = function(env)
        env.GetMouseFocus = function() return env.TEST_FOCUS end
        env.GetMouseFoci = function() return { env.TEST_FOCUS } end
        env.IsControlKeyDown = function() return false end
        env.IsAltKeyDown = function() return false end
        env.IsShiftKeyDown = function() return false end
        env.issecretvalue = function() return false end
    end })
    local env, core = hub.env, hub.core
    env.GetServerTime = function() return hub.server end
    if options.beforeBuilds then options.beforeBuilds(env, core) end
    for line in io.lines("YiboBuilds/YiboBuilds_Forever.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then hub.load("YiboBuilds/" .. line:gsub("\\", "/"), "YiboBuilds") end
    end
    hub.event("ADDON_LOADED", "YiboBuilds"); hub.flush()
    hub.builds = env.YiboBuilds
    return hub
end
local function Snapshot(hub, characterID, link)
    local slots = {}
    for slot = 1, 19 do slots[slot] = { itemID = 0 } end
    if link then slots[SLOT] = { itemID = tonumber(link:match("item:(%d+)")), itemLink = link } end
    hub.builds.Store.db.characters[characterID] = { observedAt = hub.server, slots = slots }
end
local function Texts(menu)
    local list = {}
    for _, row in ipairs(menu:GetRows(1)) do list[#list + 1] = row.text end
    return list
end
local function Has(list, value) for _, v in ipairs(list) do if v == value then return true end end return false end

do
    local hub = Boot()
    local env, core, builds = hub.env, hub.core, hub.builds
    local Actions, Menu, Needs = core.BusinessItemActions, core.ItemActionsMenu, hub.addon.Needs
    local ADD = core:Text("ITEM_ACTIONS.ADD_TO_ACTION_CENTER")
    Check(builds.initialized and builds.GoalTargets.ref ~= nil, "Forever Builds registered action.targets")
    local listed
    for _, ref in ipairs(core.Contracts:List("action.targets", { major = 1 })) do if ref.providerID == PROVIDER then listed = ref end end
    Check(listed ~= nil, "Core lists YiboBuilds:targets")
    Check(builds.ForeverEnchantEffects[RECIPE] == 41, "same-build DB2 maps recipe 7418 to enchantment 41")
    Actions:SetOptions({ mode = "middle" })
    Snapshot(hub, CURRENT, "|cffffffff|Hitem:" .. ITEM .. ":0:::::::|h[Chest]|h|r")

    -- Candidate row as rendered by the slot detail.
    local button = core.UITheme:CreateButton(env.UIParent, 118, "Apply")
    local applied = 0
    button:SetScript("OnClick", function() applied = applied + 1 end)
    button:Show()
    builds.GoalTargets:BindCandidate(button, CURRENT, SLOT, { itemID = ITEM }, { id = RECIPE, name = "Enchant Chest - Minor Health" })
    Check(Actions.bindings[button] and Actions.bindings[button].GetIntent, "candidate row carries an Action Center intent")
    button.scripts.OnClick(button, "LeftButton")
    Check(applied == 1, "left click keeps the row's own apply / open-recipe action")
    local configured
    hub.addon.Hooks.ConfigureNeed = function() configured = true; return true end
    button.scripts.OnClick(button, "MiddleButton")
    Check(Menu:IsShown() and Has(Texts(Menu), ADD) and applied == 1, "middle click opens the Core menu with 加入行动中心")
    local row = Menu:FindRow(ADD, 1); row.scripts.OnClick(row)
    local list = Needs:List({ providerID = PROVIDER })
    Check(#list == 1 and not configured, "need added without Configure")
    local need = list[1]
    Check(need.intent.conditions.enhancementID == 41 and need.intent.conditions.slotID == SLOT and need.intent.repeatPolicy == "once",
        "need is the specific enchant on this slot's item")
    Check(need.title:find("Enchant Chest - Minor Health", 1, true), "title names the enchant")
    Actions:RefreshMarkers()
    Check(button.yiboGoalMarkerH and button.yiboGoalMarkerH:IsShown(), "LookupItems marker on the candidate row")

    local function Eval(target)
        return builds.GoalTargets:Evaluate({ goals = { { id = target.id, intent = target.intent, revision = 1 } } }).evaluations[target.id]
    end
    local evaluation = Eval(need)
    Check(evaluation.task.state == "active" and evaluation.task.freshness.state == "known", "not applied yet: active, known")
    Snapshot(hub, CURRENT, "|cffffffff|Hitem:" .. ITEM .. ":41:::::::|h[Chest]|h|r")
    evaluation = Eval(need)
    Check(evaluation.task.state == "completed", "snapshot link with enchantment 41 completes")
    Snapshot(hub, CURRENT, "|cffffffff|Hitem:9999:0:::::::|h[Other]|h|r")
    evaluation = Eval(need)
    Check(evaluation.invalid == true and evaluation.task.state == "active", "replaced item pauses (invalid), not completed")

    -- No snapshot for another character -> unknown.
    local db = core.Database:GetDB()
    local alt = core.Defaults:Copy(db.characters.byID[CURRENT])
    alt.id, alt.name = ALT, "Alt"
    alt.domains = { identity = core.Defaults:Copy(db.characters.byID[CURRENT].domains.identity) }
    alt.domains.identity.data.id = ALT
    db.characters.byID[ALT] = alt
    core.Characters:InvalidateAllCache()
    local other = builds.GoalTargets:Normalize({ intent = { providerID = PROVIDER, scope = { mode = "character", characterID = ALT },
        conditions = { kind = "enchant", slotID = SLOT, itemID = ITEM, recipeID = RECIPE } } })
    evaluation = builds.GoalTargets:Evaluate({ goals = { { id = "alt", intent = other.intent, revision = 1 } } }).evaluations.alt
    Check(evaluation.task.state == "active" and evaluation.task.readiness == "unknown" and evaluation.task.freshness.state == "partial",
        "no snapshot: unknown, never completed")

    Check(builds.GoalTargets:Normalize({ intent = { providerID = PROVIDER, scope = { mode = "character", characterID = CURRENT },
        conditions = { kind = "gem", slotID = SLOT, itemID = ITEM, recipeID = RECIPE, socketIndex = 1 } } }) == nil, "gems refused on Forever")
    Check(builds.GoalTargets:Normalize({ intent = { providerID = PROVIDER, scope = { mode = "character", characterID = CURRENT },
        conditions = { kind = "enchant", slotID = SLOT, itemID = ITEM, recipeID = 1 } } }) == nil, "recipe without a known enchantment refused")
    local unknownButton = core.UITheme:CreateButton(env.UIParent, 118, "x")
    builds.GoalTargets:BindCandidate(unknownButton, CURRENT, SLOT, { itemID = ITEM }, { id = 1, name = "Unknown" })
    Check(not Actions.bindings[unknownButton], "candidate without a known enchantment is not bound")
    hub.addon.Hooks.ConfigureNeed = nil
end

do
    local hub = Boot({ beforeBuilds = function(_, core) core.API_VERSION = 15 end })
    Check(hub.builds.initialized and hub.builds.GoalTargets.ref == nil, "API15: Builds runs without the targets provider")
    local lines = 0
    for _, message in ipairs(hub.env.TEST_MESSAGES) do
        if message:find(hub.builds:T("FOREVER.GOAL_UPGRADE"), 1, true) then lines = lines + 1 end
    end
    Check(lines == 1, "API15: one upgrade line")
end

C.Done()
