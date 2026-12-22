-- Forever action.targets provider "YiboBuilds:targets" (same providerID as
-- Mists; the two targets never load together). Forever's equipment snapshot
-- stores the item ID and item link per slot of the active build; the link
-- carries the permanent enchantment ID. Supported here: "apply this
-- Enchanting recipe to the equipped item in this slot" for recipes whose
-- permanent enchantment is known from same-build DB2
-- (Forever/Data/EnchantEffects.lua). Not supported on Forever: gems/sockets
-- (no socket data in the Forever snapshot), armor kits / other professions'
-- enhancements (no recipe candidates in the Forever detail), backup builds.
-- Unknown (no snapshot / unreadable link) never counts as complete.
local Addon = _G.YiboBuilds
local Targets = { PROVIDER = "YiboBuilds:targets" }
Addon.GoalTargets = Targets
local function Core() return Addon.Core end

local function ObjectID(c)
    return "current:" .. tostring(c.slotID) .. ":" .. tostring(c.itemID) .. ":enchant:" .. tostring(c.enhancementID)
end
local function Effect(recipeID) return Addon.ForeverEnchantEffects and Addon.ForeverEnchantEffects[recipeID] end
local function DB()
    local db = Addon.Store.db
    db.goalSource = db.goalSource or { sourceEpoch = "builds-forever:" .. GetServerTime() .. ":" .. math.random(100000, 999999), revision = 0 }
    return db.goalSource
end

function Targets:Normalize(r)
    local intent = r.intent
    if type(intent) ~= "table" or type(intent.conditions) ~= "table" or type(intent.scope) ~= "table" then return nil, Addon:T("FOREVER.GOAL_INVALID") end
    local c, id = intent.conditions, intent.scope.characterID
    if not id then return { needsConfiguration = true, fields = {}, needsCharacter = true } end
    if not Core().Characters:Get(id, { identityOnly = true }) then return nil, Addon:T("FOREVER.GOAL_INVALID") end
    if c.kind ~= "enchant" or type(c.slotID) ~= "number" or c.slotID < 1 or c.slotID > 19 or type(c.itemID) ~= "number" or c.itemID < 1
        or type(c.recipeID) ~= "number" or not Effect(c.recipeID) then return nil, Addon:T("FOREVER.GOAL_INVALID") end
    local clean = Core().Defaults:Copy(intent)
    clean.conditions.enhancementID = Effect(c.recipeID)
    clean.conditions.buildSlot = "current"
    clean.targetType, clean.repeatPolicy, clean.scope.mode = "enhancement", "once", "character"
    clean.objectID = ObjectID(clean.conditions)
    local name = type(c.recipeName) == "string" and c.recipeName ~= "" and c.recipeName or Addon:T("FOREVER.GOAL_RECIPE", c.recipeID)
    local info = Core().ItemResolver:GetInfo(c.itemID)
    return { intent = clean, fields = {}, identity = self.PROVIDER .. ":" .. id .. ":" .. clean.objectID,
        title = Addon:T("FOREVER.GOAL_TITLE", name, info and info.name or Addon:T("FOREVER.UNCACHED", c.itemID)) }
end

function Targets:Evaluate(r)
    local meta = DB()
    local result = { sourceEpoch = meta.sourceEpoch, revision = meta.revision, sourceTitle = Addon:T("FOREVER.TITLE"), evaluations = {} }
    for _, goal in ipairs(r.goals or {}) do
        local clean, err = self:Normalize({ intent = goal.intent })
        if clean and not clean.needsConfiguration then
            local c, id = clean.intent.conditions, clean.intent.scope.characterID
            local row = Addon.Store:ReadSnapshot(id, "equipment")
            local item = row and row.slots and row.slots[c.slotID]
            local enchantID = item and item.itemID == c.itemID and Addon.Enhancements:Read(item) or nil
            local replaced = item ~= nil and item.itemID ~= c.itemID
            local known = enchantID ~= nil or replaced
            local done = enchantID == c.enhancementID
            local reason = replaced and Addon:T("FOREVER.GOAL_REPLACED") or (not known and Addon:T("FOREVER.GOAL_UNKNOWN"))
                or (done and Addon:T("FOREVER.GOAL_APPLIED") or Addon:T("FOREVER.GOAL_NOT_APPLIED"))
            result.evaluations[goal.id] = { invalid = replaced, reason = reason, task = { title = clean.title, reason = reason, summary = reason,
                state = done and "completed" or "active",
                readiness = done and "not-applicable" or ((known and not replaced) and "actionable" or "unknown"),
                execution = { mode = "self", characterID = id }, beneficiary = { mode = "character", characterID = id },
                temporal = { kind = "persistent" }, freshness = { state = known and "known" or "partial", observedAt = row and row.observedAt },
                nextAction = { kind = "open-page", pageID = "builds" } } }
        else result.evaluations[goal.id] = { reason = err } end
    end
    return result
end

-- Optional: Core API16 with business-item-actions:5 and business-providers:1.
-- The Builds Forever minimum (API15) is unchanged; below the gate only the
-- Action Center entry stops, with one upgrade line.
function Targets:Initialize()
    if self.ref then return true end
    local core = Core()
    if not (core:CheckAPIVersion(16) and core:HasCapability("business-item-actions", 5) and core:HasCapability("business-providers", 1)
        and core.Contracts and core.BusinessItemActions) then
        if not self.upgradeShown then self.upgradeShown = true; Addon:Print(Addon:T("FOREVER.GOAL_UPGRADE")) end
        return
    end
    DB()
    self.ref = core.Contracts:Register(Addon.NAME, { name = "action.targets", kind = "provider", providerID = self.PROVIDER,
        version = { major = 1, minor = 1 }, methods = {
            GetEntry = function() return { title = Addon:T("FOREVER.TITLE"), pageID = "builds" } end,
            Normalize = function(r) return Targets:Normalize(r) end,
            Evaluate = function(r) return Targets:Evaluate(r) end } })
    return self.ref ~= nil
end

function Targets:NotifyChanged()
    if not self.ref then return end
    local meta = DB()
    meta.revision = meta.revision + 1
    Core().Contracts:NotifyChanged(Addon.NAME, self.ref, { reason = "equipment-changed" })
end

-- Enchant candidate row in the current build's slot detail. Left click keeps
-- the row's own action (apply / open recipe); the gesture opens the menu.
function Targets:BindCandidate(control, characterID, slot, item, candidate)
    local actions = Core().BusinessItemActions
    if not self.ref or not characterID or not item or not candidate or not Effect(candidate.id) then
        if actions then actions:Unbind(control) end
        return
    end
    local intent = { providerID = self.PROVIDER, scope = { mode = "character", characterID = characterID },
        conditions = { kind = "enchant", slotID = slot, itemID = item.itemID, recipeID = candidate.id, recipeName = candidate.name } }
    intent.objectID = ObjectID({ slotID = slot, itemID = item.itemID, enhancementID = Effect(candidate.id) })
    actions:Bind(control, { owner = Addon.NAME, GetIntent = function() return intent end, ctrlLeftSafe = true,
        reservedButtons = { LeftButton = true }, label = candidate.name })
    if not control.yiboGoalClick then
        control.yiboGoalClick = control:GetScript("OnClick")
        control:RegisterForClicks("AnyUp")
        control:SetScript("OnClick", function(self, button)
            if actions:Handle(self, button) then return end
            if button == "LeftButton" and self.yiboGoalClick then self.yiboGoalClick(self, button) end
        end)
    end
end
