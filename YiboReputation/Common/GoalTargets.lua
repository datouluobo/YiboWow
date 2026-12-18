-- action.targets provider "YiboReputation:targets", shared by Mists and
-- Forever (one implementation of the rank rules, defaults and evaluation).
-- Data adapter `Addon:GetGoalStanding(characterID, factionID)`:
--   nil                     no saved row for this character (unknown);
--   { unconfirmed = true }  a row whose rank cannot be confirmed;
--   { rank, maxRank, friendship, known, observedAt, text }
-- The snapshot-contract default (Mists) is defined below; Forever supplies
-- its own plus `Addon:IsGoalFaction(factionID)` in Forever/MatrixData.lua.
-- Unknown or unconfirmed never counts as complete.
local Addon, Core = _G.YiboReputation, _G.YiboCore
local Targets = { PROVIDER = "YiboReputation:targets" }
Addon.GoalTargets = Targets
local STANDING_MAX = 8
local function RankLabel(rank, friendship, factionID)
    if friendship then
        local key = tonumber(factionID) == 1358 and rank == 2 and "FRIENDSHIP.FALLBACK_2_NAT" or ("FRIENDSHIP.FALLBACK_" .. rank)
        local label = Addon:T(key)
        if label and label ~= key then return label end
        return Addon:T("GOAL.RANK_N", rank)
    end
    local label = Addon.Display and Addon.Display:Standing(rank) or Addon:T("STANDING." .. rank)
    return label or Addon:T("GOAL.RANK_N", rank)
end
-- Rank field: a dropdown of localized level names; the default is the next
-- level above the character's current one (the top level when unknown or
-- already at the top), so a menu add never needs typing.
local function RankField(standing, factionID)
    local current = standing and not standing.unconfirmed and tonumber(standing.rank) or nil
    local friendship = standing and standing.friendship == true or false
    local maxRank = math.min(STANDING_MAX, standing and tonumber(standing.maxRank) or STANDING_MAX)
    local options = {}
    for rank = 1, maxRank do options[#options + 1] = { value = rank, label = RankLabel(rank, friendship, factionID) } end
    local default = current and math.min(maxRank, math.max(1, current + 1)) or maxRank
    return { id = "rank", label = Addon:T("GOAL.RANK"), kind = "select", options = options, default = default,
        description = Addon:T(friendship and "GOAL.RANK_HELP_FRIEND" or "GOAL.RANK_HELP") }, friendship
end
local function DB() return Addon.EnsureDB and Addon:EnsureDB() or Addon.Store.db end
-- Default adapter for the snapshot contract (Mists data layer: GetSnapshot /
-- GetFactionData / GetFriendship / FormatReputation). Friendship ranks when
-- the scanner collected friendship data, otherwise the standing ID (1-8).
-- Known requires a schema-5 contract-1 snapshot in state "known". Forever
-- defines its own adapter in Forever/MatrixData.lua (loaded earlier).
if not Addon.GetGoalStanding then
    function Addon:GetGoalStanding(characterID, factionID)
        local snapshot = characterID and self:GetSnapshot(characterID)
        local data = snapshot and self:GetFactionData(snapshot, factionID)
        if not data then return nil end
        local known = snapshot.state == "known" and (tonumber(snapshot.schemaVersion) or 0) >= 5
            and snapshot.data and snapshot.data.contractVersion == 1
        local friend = self:GetFriendship(data)
        local rank, maxRank
        if friend then rank, maxRank = tonumber(friend.rank), tonumber(friend.maxRank) or 6
        else rank, maxRank = tonumber(data.standingID), STANDING_MAX end
        -- A friendship row without a rank is never read through standingID.
        if not rank then return { unconfirmed = true, maxRank = maxRank, friendship = friend and true or nil, observedAt = snapshot.updatedAt } end
        return { rank = rank, maxRank = maxRank, friendship = friend and true or nil, known = known and true or false,
            observedAt = snapshot.updatedAt, text = self:FormatReputation(data) }
    end
end
function Targets:Normalize(r)
    local intent = r.intent
    if type(intent) ~= "table" or type(intent.objectID) ~= "number" or intent.objectID <= 0 then return nil, Addon:T("GOAL.PICK_FACTION") end
    if Addon.IsGoalFaction and not Addon:IsGoalFaction(intent.objectID) then return nil, Addon:T("GOAL.UNCONFIRMED_RANK") end
    local clean = Core.Defaults:Copy(intent); clean.scope = clean.scope or { mode = "character" }; clean.conditions = clean.conditions or {}
    local standing = clean.scope.characterID and Addon:GetGoalStanding(clean.scope.characterID, clean.objectID)
    local field, friendship = RankField(standing, clean.objectID)
    local fields = { field }
    if not clean.scope.characterID or not clean.conditions.rank then return { needsConfiguration = true, fields = fields, needsCharacter = not clean.scope.characterID } end
    local rank = clean.conditions.rank
    if type(rank) ~= "number" or rank % 1 ~= 0 or rank < 1 or rank > STANDING_MAX then return nil, Addon:T("GOAL.INVALID_RANK") end
    if not Core.Characters:Get(clean.scope.characterID, { identityOnly = true }) then return nil, Addon:T("GOAL.CHARACTER_MISSING") end
    clean.targetType, clean.repeatPolicy, clean.scope.mode = "reputation", "once", "character"
    return { intent = clean, identity = self.PROVIDER .. ":" .. clean.scope.characterID .. ":" .. clean.objectID,
        title = Addon:T("GOAL.TITLE", Addon:GetFactionName(clean.objectID), RankLabel(rank, friendship, clean.objectID)), fields = fields }
end
function Targets:Evaluate(r)
    local db = DB()
    local result = { sourceEpoch = db.goalSourceEpoch, revision = Addon._matrixDataRevision or 0, sourceTitle = Addon:T("GOAL.SOURCE"), evaluations = {} }
    for _, goal in ipairs(r.goals or {}) do
        local clean, err = self:Normalize({ intent = goal.intent })
        if clean and not clean.needsConfiguration then
            local intent, id = clean.intent, clean.intent.scope.characterID
            local standing = Addon:GetGoalStanding(id, intent.objectID)
            local rank = standing and not standing.unconfirmed and tonumber(standing.rank) or nil
            local known = standing and standing.known == true and rank ~= nil
            local done = known and rank >= intent.conditions.rank
            local reason = known and standing.text or Addon:T("GOAL.UNKNOWN")
            result.evaluations[goal.id] = { task = { title = clean.title, reason = reason, summary = reason,
                state = done and "completed" or "active", readiness = not known and "unknown" or (done and "not-applicable" or "actionable"),
                execution = { mode = "self", characterID = id }, beneficiary = { mode = "character", characterID = id },
                temporal = { kind = "persistent" }, freshness = { state = known and "known" or "partial", observedAt = standing and standing.observedAt },
                nextAction = { kind = "open-page", pageID = "reputation" } } }
        else result.evaluations[goal.id] = { reason = err } end
    end
    return result
end
-- Optional Action Center source. Mists keeps its released gate (API12,
-- business-item-actions:1); Forever (new in 0.5.0) needs Core API16 with
-- business-item-actions:5 and business-providers:1 (TaskHub 1.0 baseline).
-- Below the gate only this provider stops; the plugin minimum is unchanged.
function Targets:Initialize()
    if self.ref then return true end
    local forever = Addon.TARGET == "Forever"
    local actions = Core.BusinessItemActions
    local ready = (forever and Core:CheckAPIVersion(16) and Core:HasCapability("business-item-actions", 5)
            or not forever and Core:CheckAPIVersion(12) and Core:HasCapability("business-item-actions", 1))
        and Core:HasCapability("business-providers", 1)
        and Core:HasCapability("character-identity", 1)
        and actions and type(actions.Bind)=="function"
        and type(actions.Handle)=="function"
        and type(actions.Unbind)=="function"
        and type(actions.TooltipLines)=="function"
        and Core.Contracts and type(Core.Contracts.Register)=="function"
        and Core.Characters and type(Core.Characters.Get)=="function"
        and Core.Defaults and type(Core.Defaults.Copy)=="function"
    if not ready then
        if not self.upgradeShown then
            self.upgradeShown = true
            Core:Print(Addon:T(forever and "ERROR.GOAL_CAPABILITY_FOREVER" or "ERROR.GOAL_CAPABILITY"))
        end
        return
    end
    local db = DB(); db.goalSourceEpoch = db.goalSourceEpoch or ("reputation:" .. GetServerTime() .. ":" .. math.random(100000,999999))
    self.definition = { name = "action.targets", kind = "provider", providerID = self.PROVIDER, version = { major = 1, minor = 1 },
        methods = { GetEntry = function() return { title = Addon:T("MATRIX.REPUTATION"), pageID = "reputation" } end, Normalize = function(r) return Targets:Normalize(r) end, Evaluate = function(r) return Targets:Evaluate(r) end } }
    self.ref = Core.Contracts:Register("YiboReputation", self.definition)
    return self.ref ~= nil
end
function Targets:NotifyChanged(reason)
    if self.ref then Core.Contracts:NotifyChanged("YiboReputation", self.ref, { reason = reason or "reputation-changed" }) end
end
function Targets:Intent(node, character)
    return { providerID = self.PROVIDER, objectID = node.factionID, scope = { mode = "character", characterID = character.id }, conditions = {} }
end
-- The cell hit frames are shared with 固定到屏幕 (Common/DisplayReadings.lua):
-- the goal intent is added only while the action.targets provider is
-- registered and the faction can be a goal on this target.
function Targets:BindRow(row, node, characters)
    local goal = self.ref and node.kind == "faction" and (not Addon.IsGoalFaction or Addon:IsGoalFaction(node.factionID))
    local intentFor = goal and function(character) return Targets:Intent(node, character) end or nil
    if Addon.DisplayReadings then Addon.DisplayReadings:BindCells(row, node, characters, intentFor) end
end
