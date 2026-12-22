-- Crafting cast-safe completion chain against the TaskHub 1.0 needs store:
-- actual Core events/contracts, real Crafting source, Needs evaluation cache.
-- A successful cast (castBarID payload) -> correct recipe count -> source
-- change notification -> Needs cache invalidation -> once needs completed ->
-- markers cleared. Then the product button gestures (middle, Ctrl+left,
-- menu) against the normal item link / chat link click.
-- Run from workspace root with Lua 5.1: lua _NonRelease/TaskGoalIntegration/CraftingCastSpec.lua
local F = dofile("_NonRelease/TaskGoalIntegration/Fixture.lua")
local Core, Needs, Actions, Equal = F.Core, F.Needs, F.Actions, F.Equal
local character = { id = "enchanter", name = "Enchanter", realm = "Test Realm" }
F.characters = { character }
F.currentID = character.id
Core.DataDomains.Get = function() return { state = "known", data = { professions = { { id = 333 } } } } end
F.Register("YiboCrafting", 13)
YiboCrafting = { NAME = "YiboCrafting", Store = {
    db = {}, GetRecipeState = function() return "learned" end,
} }
dofile("YiboCrafting/Locales/Interface.lua")
dofile("YiboCrafting/Locales/Targets.lua")
dofile("YiboCrafting/Mists/RecipeCatalog.lua")
dofile("YiboCrafting/Common/GoalTargets.lua")
local targets, db = YiboCrafting.GoalTargets, YiboCrafting.Store.db
assert(targets:Initialize())
local ids = {}
for _, executor in ipairs({ "any", "character" }) do
    local intent = { providerID = targets.PROVIDER, objectID = 104389,
        scope = executor == "any" and { mode = "account" } or { mode = "character", characterID = character.id },
        conditions = { professionID = 333, executorMode = executor, realmScope = "realm:Test Realm", mode = "craft-times", quantity = 1 },
    }
    local saved = assert(Needs:Add(intent))
    Equal(saved.existing, nil, executor .. " craft need added")
    ids[#ids + 1] = assert(saved.id)
end
Equal(Needs:Evaluate(), 1, "one Crafting batch for both needs")
for _, id in ipairs(ids) do Equal(Needs:GetEvaluation(id).task.state, "active", "need starts active") end
Equal(Needs.cache[targets.PROVIDER] ~= nil, true, "prime the Needs source cache before crafting")
local controls = {}
for _, scope in ipairs({ {}, { characterID = character.id } }) do
    local control = CreateFrame("Button")
    Actions:Bind(control, { owner = "YiboCrafting", GetIntent = function()
        return { providerID = targets.PROVIDER, objectID = 104389, scope = scope }
    end })
    controls[#controls + 1] = control
end
Actions:RefreshMarkers()
for _, control in ipairs(controls) do Equal(control.yiboGoalMarkerH.shown, true, "unfinished needs mark recipe and character controls") end
local before = db.goalRevision or 0
targets.frame.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-enchant", 104389, 7)
Equal(db.goalCraftCounts[character.id][104389], 1, "castBarID payload counts the correct recipe")
Equal(db.goalRevision, before + 1, "source revision advanced")
Equal(Needs.cache[targets.PROVIDER], nil, "Core change event invalidates the Needs source cache")
Equal(Needs:Evaluate(), 1, "changed source evaluated again")
for _, id in ipairs(ids) do
    Equal(Needs:Get(id).state, "completed", "finished need moves to completed")
    Equal(Needs:GetEvaluation(id).task.state, "completed")
end
Equal(Needs:Evaluate(), 0, "completed needs are not evaluated again")
Equal(#Needs:List({ state = "active" }), 0, "no active needs remain")
Actions:RefreshMarkers()
for _, control in ipairs(controls) do
    Equal(control.yiboGoalMarkerH.shown or control.yiboGoalMarkerV.shown, false,
        "completed needs clear both recipe and character markers")
    local status = Actions.bindings[control].itemStatus
    Equal(status.completed == 2 and status.active == 0, true, "completed needs remain queryable")
end
assert(Needs:Resume(ids[1]))
Equal(Needs:Get(ids[1]).state, "active", "explicit reopen")
Actions:RefreshMarkers()
Equal(controls[1].yiboGoalMarkerH.shown, true, "an unfinished need keeps the marker alongside completed ones")
assert(Needs:Pause(ids[1]))
Actions:RefreshMarkers()
Equal(controls[1].yiboGoalMarkerH.shown, true, "paused unfinished needs retain membership feedback")
assert(Needs:Remove(ids[1]))
Actions:RefreshMarkers()
Equal(controls[1].yiboGoalMarkerH.shown, false, "completed needs alone do not restore a cleared marker")
for _, control in ipairs(controls) do Actions:Unbind(control) end
print("CraftingCastSpec: castBarID payload -> correct recipe -> Core change -> Needs cache invalidation -> completed needs -> markers cleared")

-- The actual MoP product button wrapper sits on top of the shared product
-- button. Core arbitrates its gestures before the client receives a regular
-- item click; every gesture opens the menu, "加入行动中心…" performs Invoke.
dofile("YiboCrafting/Common/RecipeProduct.lua")
GameTooltip = CreateFrame("GameTooltip")
local product = YiboCrafting.RecipeProduct
-- 74703 is the shipped Mists catalog output of recipe 104389, so the real
-- Normalize accepts it when the menu add reaches the needs store.
local entry = { id = 104389, professionID = 333, name = "Enchant", outputItemID = 74703 }
local row = CreateFrame("Button")
row.icon = row:CreateTexture()
local itemLink = "|Hitem:74703:0|h[Enchanting Scroll]|h"
Core.Client.ReadItemInfo = function(_, id)
    if id ~= entry.outputItemID then return nil, "unknown" end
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
local realInvoke = Actions.Invoke
Actions.Invoke = function(self, control, options)
    local intent = self.bindings[control].GetIntent()
    Equal(intent.conditions.mode == "holding" and intent.conditions.outputItemID == entry.outputItemID, true, "product intent is holding")
    invoked = invoked + 1
    return realInvoke(self, control, options)
end
-- Each add now completes with defaults; clear it so the next gesture
-- offers "加入行动中心…" again.
local lastAdded
local function MenuAdd()
    F.MenuClick(F.ADD)
    lastAdded = Needs:List({ state = "active" })
    for _, need in ipairs(lastAdded) do assert(Needs:Remove(need.id)) end
    F.Menu:Hide()
end
F.configuring = nil
assert(Actions:SetOptions({ mode = "middle" }))
hit.scripts.OnClick(hit, "MiddleButton")
Equal(invoked == 0 and selected == 0 and not itemRef, true, "middle opens the menu only")
MenuAdd()
Equal(invoked == 1 and selected == 0 and not itemRef, true, "menu add invokes the Action Center")
Equal(F.configuring, nil, "shared product menu add opens no form (current realm default)")
Equal(#lastAdded, 1, "shared product stored with defaults")
Equal(lastAdded[1].intent.conditions.realmScope ~= nil, true, "default server scope applied")
hit.scripts.OnClick(hit, "LeftButton")
Equal(selected == 1 and itemRef == itemLink and invoked == 1, true, "plain left keeps item link")
itemRef = nil
shift = true
hit.scripts.OnClick(hit, "LeftButton")
Equal(chatLink == itemLink and selected == 1 and not itemRef and invoked == 1, true, "shift left keeps chat link")
shift, ctrl = false, true
assert(Actions:SetOptions({ mode = "ctrlLeft" }))
hit.scripts.OnClick(hit, "LeftButton")
MenuAdd()
Equal(invoked == 2 and selected == 1 and not itemRef, true, "Ctrl+left is cast-safe: menu only, no item click")
ctrl = false
assert(Actions:SetOptions({ mode = "menu" }))
Actions.bindings[hit].menu.scripts.OnClick()
MenuAdd()
Equal(invoked == 3 and selected == 1 and not itemRef, true, "menu button mode")
product:Apply(row, entry.outputItemID, 135994, false, Select)
targets:BindProductHit(hit, entry)
Equal(not hit:IsShown() and not Actions.bindings[hit], true, "hidden product unbinds")
Equal(product:Apply(row, entry.outputItemID, 135994, true, Select), hit, "reused row")
targets:BindProductHit(hit, entry)
hit.scripts.OnClick(hit, "LeftButton")
Equal(selected == 2 and itemRef == itemLink and invoked == 3, true, "rebound product keeps item link")
Actions.Invoke = realInvoke
F.Done("CraftingCastSpec")
