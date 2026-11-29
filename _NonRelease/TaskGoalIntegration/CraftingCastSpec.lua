-- Actual Core event bus/contracts and Hub cached snapshot completion chain.
dofile("_NonRelease/TaskGoalIntegration/GoalsSpec.lua")
local Core, Hub = YiboCore, YiboTaskHub
local character = { id = "enchanter", name = "Enchanter", realm = "Test Realm" }
Core.Characters.GetAll = function() return { Core.Defaults:Copy(character) } end
Core.Characters.GetCurrent = function() return Core.Defaults:Copy(character) end
Core.Characters.Get = function(_, id) if id == character.id then return Core.Defaults:Copy(character) end end
Core.DataDomains.Get = function() return { state = "known", data = { professions = { { id = 333 } } } } end
Hub.db.goals = { byID = {}, nextID = 0, revision = 0 }
Hub.Goals.ref = assert(Core.Contracts:Register(Hub.NAME, Hub.Goals.definition))
Hub.Contracts:Invalidate()
assert(Core:RegisterAddon("YiboCrafting", { version = "test", requiredAPI = 13 }))
YiboCrafting = { NAME = "YiboCrafting", Store = {
    db = {}, GetRecipeState = function() return "learned" end,
} }
dofile("YiboCrafting/Locales/Interface.lua")
dofile("YiboCrafting/Locales/Targets.lua")
dofile("YiboCrafting/Mists/RecipeCatalog.lua")
dofile("YiboCrafting/Mists/GoalTargets.lua")
local targets, db = YiboCrafting.GoalTargets, YiboCrafting.Store.db
assert(targets:Initialize())
local ids = {}
for _, executor in ipairs({ "any", "character" }) do
    local intent = { providerID = targets.PROVIDER, objectID = 104389,
        scope = executor == "any" and { mode = "account" } or { mode = "character", characterID = character.id },
        conditions = { professionID = 333, executorMode = executor, realmScope = "realm:Test Realm", mode = "craft-times", quantity = 1 },
    }
    local saved = assert(Hub.Goals:Add(intent))
    ids[#ids + 1] = assert(saved.id)
end
assert(Hub.Snapshot:Build({ character }).uniqueCount == 2)
assert(Hub.Contracts.goalCache[targets.PROVIDER], "prime the real source cache before crafting")
local actions, controls = Core.BusinessItemActions, {}
for _, scope in ipairs({ {}, { characterID = character.id } }) do
    local control = CreateFrame("Button")
    actions:Bind(control, { owner = "YiboCrafting", GetIntent = function()
        return { providerID = targets.PROVIDER, objectID = 104389, scope = scope }
    end })
    controls[#controls + 1] = control
end
actions:RefreshMarkers()
for _, control in ipairs(controls) do assert(control.yiboGoalMarkerH.shown, "unfinished goals mark recipe and character controls") end
local before = db.goalRevision or 0
targets.frame.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-enchant", 104389, 7)
assert(db.goalCraftCounts[character.id][104389] == 1 and db.goalRevision == before + 1)
assert(not Hub.Contracts.goalCache[targets.PROVIDER], "Core change event must invalidate Hub's source cache")
local snapshot = Hub.Snapshot:Build({ character })
assert(snapshot.uniqueCount == 0 and not snapshot.byCharacter[character.id], "finished goals leave the actual Hub view")
for _, id in ipairs(ids) do
    local goal = Hub.db.goals.byID[id]
    assert(goal.state == "completed" and #goal.history == 1)
end
assert(Hub.Snapshot:Build({ character }).uniqueCount == 0, "re-reading cannot restore completed tasks")
actions:RefreshMarkers()
for _, control in ipairs(controls) do
    assert(not control.yiboGoalMarkerH.shown and not control.yiboGoalMarkerV.shown,
        "completed goals must clear both recipe and character goal markers")
    local status = actions.bindings[control].itemStatus
    assert(status.completed == 2 and status.active == 0, "completed history remains queryable")
end
local reopened = Hub.db.goals.byID[ids[1]]
assert(Hub.Goals:Update(reopened.id, reopened.revision, { state = "active", reopen = true }))
actions:RefreshMarkers()
assert(controls[1].yiboGoalMarkerH.shown, "an unfinished goal keeps the marker even alongside completed history")
reopened = Hub.db.goals.byID[ids[1]]
assert(Hub.Goals:Update(reopened.id, reopened.revision, { state = "paused" }))
actions:RefreshMarkers()
assert(controls[1].yiboGoalMarkerH.shown, "paused unfinished goals retain membership feedback")
reopened = Hub.db.goals.byID[ids[1]]
assert(Hub.Goals:Update(reopened.id, reopened.revision, { state = "removed" }))
actions:RefreshMarkers()
assert(not controls[1].yiboGoalMarkerH.shown, "completed history alone does not restore a cleared marker")
print("CraftingCastSpec OK: castBarID payload -> correct recipe -> Core change -> Hub cache invalidation -> completion history -> no task rows")

-- The actual MoP goal wrapper sits on top of the shared product button. Core
-- arbitrates its gestures before the client receives a regular item click.
dofile("YiboCrafting/Common/RecipeProduct.lua")
GameTooltip = CreateFrame("GameTooltip")
local product = YiboCrafting.RecipeProduct
local entry = { id = 104389, professionID = 333, name = "Enchant", outputItemID = 74700 }
local row = CreateFrame("Button")
row.icon = row:CreateTexture()
local itemLink = "|Hitem:74700:0|h[Enchanting Scroll]|h"
Core.Client.ReadItemInfo = function(_, id)
    assert(id == entry.outputItemID)
    return { name = "Enchanting Scroll", link = itemLink }, "known"
end
local selected, itemRef, chatLink = 0
local ctrl, shift = false, false
IsControlKeyDown = function() return ctrl end
IsShiftKeyDown = function() return shift end
SetItemRef = function(_, link) itemRef = link end
HandleModifiedItemClick = function(link)
    if shift then chatLink = link; return true end
    return false
end
local function Select() selected = selected + 1 end
local hit = product:Apply(row, entry.outputItemID, 135994, true, Select)
targets:BindProductHit(hit, entry)
local invoked = 0
actions.Invoke = function(self, control)
    local intent = self.bindings[control].GetIntent()
    assert(intent.conditions.mode == "holding" and intent.conditions.outputItemID == entry.outputItemID)
    invoked = invoked + 1
end

assert(actions:SetOptions({mode="middle"}))
hit.scripts.OnClick(hit, "MiddleButton")
assert(invoked == 1 and selected == 0 and not itemRef)
hit.scripts.OnClick(hit, "LeftButton")
assert(selected == 1 and itemRef == itemLink and invoked == 1)
itemRef = nil
shift = true
hit.scripts.OnClick(hit, "LeftButton")
assert(chatLink == itemLink and selected == 1 and not itemRef and invoked == 1)
shift, ctrl = false, true
assert(actions:SetOptions({mode="ctrlLeft"}))
hit.scripts.OnClick(hit, "LeftButton")
assert(invoked == 2 and selected == 1 and not itemRef)
ctrl = false
assert(actions:SetOptions({mode="menu"}))
actions.bindings[hit].menu.scripts.OnClick()
assert(invoked == 3 and selected == 1 and not itemRef)

product:Apply(row, entry.outputItemID, 135994, false, Select)
targets:BindProductHit(hit, entry)
assert(not hit:IsShown() and not actions.bindings[hit])
assert(product:Apply(row, entry.outputItemID, 135994, true, Select) == hit)
targets:BindProductHit(hit, entry)
hit.scripts.OnClick(hit, "LeftButton")
assert(selected == 2 and itemRef == itemLink and invoked == 3)
print("Crafting product gestures OK: middle, Ctrl+left, menu, normal item link, chat link and reused row")
