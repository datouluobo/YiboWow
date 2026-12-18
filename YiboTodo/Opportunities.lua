local Addon = _G.YiboTodo

-- `action.opportunities` v1.0 provider for the TaskHub hub (redo plan §4,
-- §7.2 排班, §7.3 防遗忘, §8.1 performance).
--
-- providerID "YiboTodo:opportunities".  Interests (all default on, each at
-- most LIMIT = 3 opportunities per evaluation):
--   YiboTodo:todo-current    the current character's unfinished dailies,
--                            weeklies and special activities (Nomi, farm,
--                            cooking, fishing, Nat Pagle, Darkmoon Faire,
--                            Blingtron ...): one row per item, kind "do",
--                            scope "character", baseKey "todo:<itemID>",
--                            priority 1 when it resets within 3 hours
--                            (expiresAt = reset), else 2.
--   YiboTodo:cooldown-ready  ready profession cooldowns: the current
--                            character one row per cooldown (kind "craft",
--                            scope "character", priority 1, baseKey
--                            "cooldown:<groupID>"); other characters one row
--                            per character listing its ready cooldowns in
--                            detail (scope "account", priority 2).
--   YiboTodo:todo-others     other characters with unfinished items before
--                            reset: one row per character, scope "account",
--                            priority 2 when any item resets within 24 hours
--                            else 3, detail lists the items (at most 6 lines).
-- Nomi and the farm are ordinary Todo monitoring items, so they are folded
-- into todo-current / todo-others instead of having interests of their own.
--
-- Data: the same cached account snapshot (Model/Snapshot.lua) that the
-- account page and the old action.todo v1 adapters project.  It already
-- applies Todo's monitoring settings (a disabled group or item has no
-- project) and Todo's own state rules; this file only selects and formats.
-- Characters: the current character plus the characters Core admits
-- (AccountView:GetVisibleCharacters) that pass Todo's level filter.
-- Unknown is never incomplete: state "unknown", a source that has not yet
-- observed the character ("not-yet-observed") and special activities of a
-- character Todo has never observed produce no row.
--
-- Triggers: login and reset.  No bag or zone trigger: no projection reads
-- bag contents or the current zone.  Todo's own data commits call
-- Opportunities:Changed() (Addon:NotifyChanged), which notifies TaskHub only
-- when the result for the current character actually changed; a one-shot
-- timer re-notifies when a priority boundary (reset - 3 h, reset - 24 h) is
-- crossed without any Todo change.
-- Evaluate never scans: it reads the cached snapshot (rebuilt only when Todo
-- marked it dirty) and never reads the quest log or profession window,
-- observes a provider or writes Todo's SavedVariables itself.
--
-- Optional: needs Core API16 and business-providers:1.  An older Core
-- silently leaves the provider unregistered; Todo's own minimum stays API14.
local Opportunities = {
    PROVIDER = "YiboTodo:opportunities", CONTRACT = "action.opportunities",
    INTEREST = {
        current = "YiboTodo:todo-current",
        cooldown = "YiboTodo:cooldown-ready",
        others = "YiboTodo:todo-others",
    },
    LIMIT = 3, DETAIL_LINES = 6,
    URGENT_WINDOW = 3 * 3600, SOON_WINDOW = 24 * 3600,
    TRIGGERS = { "login", "reset" },
}
Addon.Opportunities = Opportunities

local PROFESSION_GROUP = "profession-cooldown"
local OPEN = { actionable = true, ["in-progress"] = true, ["ready-to-turn-in"] = true }
local TURN_IN = { ["in-progress"] = true, ["ready-to-turn-in"] = true }
local COOLDOWN_READY = { actionable = true, estimated = true }

local function T(...) return Addon:T(...) end
local function Core() return Addon.Core end

local function Encode(value)
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    local keys, parts = {}, {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do parts[#parts + 1] = Encode(key) .. "=" .. Encode(value[key]) end
    return "{" .. table.concat(parts, ";") .. "}"
end

---------------------------------------------------------------------------
-- Selection from the cached snapshot
---------------------------------------------------------------------------
local function Title(project)
    local title = project.label or project.groupID
    if project.dailyTaskLabel then title = title .. "·" .. project.dailyTaskLabel end
    return title
end

local function ResetAt(project)
    return tonumber(project.nextResetAt) or tonumber(project.nextChangeAt)
end

-- The account view deliberately shows some dailies as available without an
-- observation of that item (legacy and Halfhill dailies on the logged-in
-- character, Nat Pagle on every observed character, an unobserved special
-- activity).  For the hub "unknown is not incomplete": an item counts only
-- with evidence that this character does it.  Records are read directly
-- (Database:GetProvider also prunes history).
local function Record(characterID, providerID)
    local character = Addon.db and Addon.db.byCharacter and Addon.db.byCharacter[characterID]
    local record = character and character.providers and character.providers[providerID]
    return type(record) == "table" and record or nil
end

local function SourceObserved(characterID, providerID)
    local record = Record(characterID, providerID)
    return record ~= nil and (tonumber(record.lastSuccessAt) or 0) > 0
end

-- Some day of this item had the quest in the log (with its quest ID) or
-- completed.  A bare "actionable" day without a quest ID is the source's
-- default for an observed character, not evidence.
local function HasEvidence(days, inLog)
    for _, day in pairs(type(days) == "table" and days or {}) do
        if type(day) == "table" and (day.state == "completed" or day.state == "in-progress"
            or day.state == "ready-to-turn-in" or (inLog and day.state == "actionable" and day.questID ~= nil)) then
            return true
        end
    end
    return false
end

local function Observed(project, characterID, memberKind)
    if project.state == "unknown" or project.providerState == "not-yet-observed" then return false end
    local id = project.groupID
    if memberKind == "daily-activity" then
        if id == "mop.nomi" then return true end -- eligibility-based; unknown already filtered
        local record = Record(characterID, "daily-quest")
        if not record then return false end
        if id == "mop.halfhill.cooking-daily" then return HasEvidence(record.cookingDays, true) end
        return HasEvidence(record.activityDays and record.activityDays[id], true)
    elseif memberKind == "special-activity" then
        local definition = Addon.Catalog.specialActivities and Addon.Catalog.specialActivities[id]
        if definition and definition.scope == "account" then
            -- An account-wide daily counts once the account has claimed it.
            local account = Addon.db and Addon.db.byAccount and Addon.db.byAccount.specialActivities
            return type(account) == "table" and type(account[id]) == "table"
        end
        if not SourceObserved(characterID, "special-activity") then return false end
        if definition and definition.scheduleKind == "daily-07" then
            -- ObserveCharacter writes "actionable" for every observed
            -- character; only an in-log completion or a hand-in counts.
            local record = Record(characterID, "special-activity")
            return HasEvidence(record.days and record.days[id], false)
        end
        return true
    end
    return true -- farm: projected only from observed operations
end

-- Unfinished, observed, non-cooldown items of one character:
-- { project, groupID, resetAt } sorted by reset (soonest first), then order.
local function OpenItems(snapshotCharacter, characterID, includeAccount)
    local items, seen = {}, {}
    local groups = {}
    for groupID in pairs(snapshotCharacter and snapshotCharacter.monitoringProjects or {}) do
        if groupID ~= PROFESSION_GROUP then groups[#groups + 1] = groupID end
    end
    table.sort(groups)
    local catalog = Addon.Catalog.monitoringGroups or {}
    for _, groupID in ipairs(groups) do
        local memberKind = catalog[groupID] and catalog[groupID].memberKind
        for _, project in ipairs(snapshotCharacter.monitoringProjects[groupID]) do
            local id = project.groupID
            if id and not seen[id] and OPEN[project.state] and (includeAccount or project.scope ~= "account")
                and Observed(project, characterID, memberKind) then
                seen[id] = true
                items[#items + 1] = { project = project, groupID = groupID, itemID = id, resetAt = ResetAt(project) }
            end
        end
    end
    table.sort(items, function(a, b)
        local ra, rb = a.resetAt or math.huge, b.resetAt or math.huge
        if ra ~= rb then return ra < rb end
        if (a.project.order or 999) ~= (b.project.order or 999) then return (a.project.order or 999) < (b.project.order or 999) end
        return a.itemID < b.itemID
    end)
    return items
end

local function ReadyCooldowns(snapshotCharacter)
    local list = {}
    for _, activity in ipairs(snapshotCharacter and snapshotCharacter.professionProjects or {}) do
        if activity.groupID and COOLDOWN_READY[activity.state] then list[#list + 1] = activity end
    end
    table.sort(list, function(a, b)
        if (a.order or 999) ~= (b.order or 999) then return (a.order or 999) < (b.order or 999) end
        return a.groupID < b.groupID
    end)
    return list
end

local function CooldownReason(activity)
    if activity.state == "estimated" then return T("ACTION.ESTIMATED_CONFIRM") end
    if activity.confidence == "confirmed" then return T("ACTION.COOLDOWN_MATERIALS") end
    return T("ACTION.RECIPE_CONFIRM")
end

-- Absolute reset time: the cached row never shows a stale countdown.
local function ResetText(resetAt, now)
    if not resetAt or resetAt <= now or type(date) ~= "function" then return nil end
    local ok, text = pcall(date, resetAt - now <= 86400 and "%H:%M" or "%m-%d %H:%M", resetAt)
    if not ok or type(text) ~= "string" then return nil end
    return T("OPPORTUNITIES.RESETS_AT", text)
end

-- Characters: current first (when it has a Todo snapshot), then the
-- characters Core admits on account pages, filtered by Todo's level rule.
local function OtherCharacters(currentID)
    local core = Core()
    local view = core and core.AccountView
    local roster = view and type(view.GetVisibleCharacters) == "function" and view:GetVisibleCharacters({ identityOnly = true })
        or core.Characters:GetAllCached({ identityOnly = true }) or {}
    local expression = Addon.db and Addon.db.settings and Addon.db.settings.levelExpr
    local matcher
    if type(expression) == "string" and expression ~= "" and core.LevelFilter and type(core.LevelFilter.Compile) == "function" then
        matcher = core.LevelFilter:Compile(expression)
    end
    local result = {}
    for _, character in ipairs(roster) do
        if character.id ~= currentID and (not matcher or matcher:Matches(character.level)) then result[#result + 1] = character end
    end
    return result
end

---------------------------------------------------------------------------
-- Opportunity builders
---------------------------------------------------------------------------
local function CurrentTodo(characterID, item, now)
    local project = item.project
    local resetAt = item.resetAt
    local urgent = resetAt and resetAt > now and resetAt - now <= Opportunities.URGENT_WINDOW
    local detail = {}
    if type(project.statusText) == "string" and project.statusText ~= "" then detail[#detail + 1] = project.statusText end
    detail[#detail + 1] = ResetText(resetAt, now)
    return {
        id = Opportunities.PROVIDER .. ":todo:" .. characterID .. ":" .. item.itemID,
        baseKey = "todo:" .. item.itemID,
        kind = "do", interestID = Opportunities.INTEREST.current,
        title = T(TURN_IN[project.state] and "OPPORTUNITIES.TURN_IN" or "OPPORTUNITIES.DO", Title(project)),
        priority = urgent and 1 or 2, expiresAt = urgent and resetAt or nil,
        scope = "character", who = { characterID }, forWhom = { characterID },
        detail = detail, actions = { "openSource" },
    }
end

local function CurrentCooldown(characterID, activity)
    return {
        id = Opportunities.PROVIDER .. ":cooldown:" .. characterID .. ":" .. activity.groupID,
        baseKey = "cooldown:" .. activity.groupID,
        kind = "craft", interestID = Opportunities.INTEREST.cooldown,
        title = T("OPPORTUNITIES.CRAFT", activity.label or activity.groupID),
        priority = 1, scope = "character", who = { characterID }, forWhom = { characterID },
        detail = { CooldownReason(activity) }, actions = { "openSource" },
    }
end

local function Lines(labels)
    local detail = {}
    for index, label in ipairs(labels) do
        if #detail >= Opportunities.DETAIL_LINES - 1 and #labels > Opportunities.DETAIL_LINES then
            detail[#detail + 1] = T("OPPORTUNITIES.MORE", #labels - index + 1)
            break
        end
        detail[#detail + 1] = label
    end
    return detail
end

local function OtherCooldowns(characterID, list)
    local labels, ids = {}, {}
    for _, activity in ipairs(list) do
        labels[#labels + 1] = activity.label or activity.groupID
        ids[#ids + 1] = activity.groupID
    end
    local first = labels[1]
    return {
        id = Opportunities.PROVIDER .. ":cooldowns:" .. characterID,
        baseKey = "cooldowns:" .. characterID,
        kind = "craft", interestID = Opportunities.INTEREST.cooldown,
        title = #list == 1 and T("OPPORTUNITIES.CRAFT", first) or T("OPPORTUNITIES.COOLDOWNS_MANY", first, #list),
        priority = 2, scope = "account", who = { characterID }, forWhom = { characterID },
        detail = Lines(labels), actions = { "openSource" },
    }, ids[1]
end

local function OtherTodo(characterID, items, now)
    local labels, soon = {}, false
    for _, item in ipairs(items) do
        labels[#labels + 1] = Title(item.project)
        if item.resetAt and item.resetAt > now and item.resetAt - now <= Opportunities.SOON_WINDOW then soon = true end
    end
    return {
        id = Opportunities.PROVIDER .. ":others:" .. characterID,
        baseKey = "todo-others:" .. characterID,
        kind = "do", interestID = Opportunities.INTEREST.others,
        title = #items == 1 and T("OPPORTUNITIES.DO", labels[1]) or T("OPPORTUNITIES.MANY", labels[1], #items),
        priority = soon and 2 or 3, scope = "account", who = { characterID }, forWhom = { characterID },
        detail = Lines(labels), actions = { "openSource" },
    }
end

---------------------------------------------------------------------------
-- Collect: the opportunities of the requested interests for one current
-- character.  Returns list, nextBoundary (time a priority changes), or nil
-- when the snapshot is unavailable.
---------------------------------------------------------------------------
function Opportunities:Collect(currentID, enabled)
    local ok, snapshot = pcall(Addon.Snapshot.Build, Addon.Snapshot)
    if not ok or type(snapshot) ~= "table" or type(snapshot.characters) ~= "table" then return nil end
    local now = Addon:Now()
    local result, boundary = {}, nil
    local function Boundary(at) if at and at > now and (not boundary or at < boundary) then boundary = at end end
    local current = currentID and snapshot.characters[currentID]
    local others
    local function Others()
        if not others then
            others = {}
            for _, character in ipairs(OtherCharacters(currentID)) do
                local data = snapshot.characters[character.id]
                if data then others[#others + 1] = { id = character.id, data = data } end
            end
            table.sort(others, function(a, b) return a.id < b.id end)
        end
        return others
    end
    if enabled[self.INTEREST.current] and current then
        local items, list = OpenItems(current, currentID, true), {}
        for index, item in ipairs(items) do
            list[#list + 1] = { opportunity = CurrentTodo(currentID, item, now), item = item, index = index }
            if item.resetAt then Boundary(item.resetAt - self.URGENT_WINDOW) end
        end
        table.sort(list, function(a, b)
            if a.opportunity.priority ~= b.opportunity.priority then return a.opportunity.priority < b.opportunity.priority end
            return a.index < b.index
        end)
        for index = 1, math.min(self.LIMIT, #list) do result[#result + 1] = { opportunity = list[index].opportunity,
            target = { characterID = currentID, itemID = list[index].item.itemID, groupID = list[index].item.groupID } } end
    end
    if enabled[self.INTEREST.cooldown] then
        local count = 0
        if current then
            for _, activity in ipairs(ReadyCooldowns(current)) do
                if count >= self.LIMIT then break end
                count = count + 1
                result[#result + 1] = { opportunity = CurrentCooldown(currentID, activity),
                    target = { characterID = currentID, itemID = activity.groupID, groupID = PROFESSION_GROUP } }
            end
        end
        for _, other in ipairs(Others()) do
            if count >= self.LIMIT then break end
            local list = ReadyCooldowns(other.data)
            if #list > 0 then
                count = count + 1
                local opportunity, first = OtherCooldowns(other.id, list)
                result[#result + 1] = { opportunity = opportunity, target = { characterID = other.id, itemID = first, groupID = PROFESSION_GROUP } }
            end
        end
    end
    if enabled[self.INTEREST.others] then
        local rows = {}
        for _, other in ipairs(Others()) do
            local items = OpenItems(other.data, other.id, false)
            if #items > 0 then
                local opportunity = OtherTodo(other.id, items, now)
                rows[#rows + 1] = { opportunity = opportunity, count = #items,
                    target = { characterID = other.id, itemID = items[1].itemID, groupID = items[1].groupID } }
                if items[1].resetAt then Boundary(items[1].resetAt - self.SOON_WINDOW) end
            end
        end
        table.sort(rows, function(a, b)
            if a.opportunity.priority ~= b.opportunity.priority then return a.opportunity.priority < b.opportunity.priority end
            if a.count ~= b.count then return a.count > b.count end
            return a.target.characterID < b.target.characterID
        end)
        for index = 1, math.min(self.LIMIT, #rows) do result[#result + 1] = rows[index] end
    end
    return result, boundary
end

local function EnabledSet(request)
    local enabled = {}
    for _, interest in ipairs(type(request) == "table" and type(request.interests) == "table" and request.interests or {}) do
        if type(interest) == "table" and type(interest.id) == "string" then enabled[interest.id] = true end
    end
    return enabled
end

local function AllInterests()
    local I = Opportunities.INTEREST
    return { [I.current] = true, [I.cooldown] = true, [I.others] = true }
end

local function CurrentID(context)
    if type(context) == "table" and type(context.characterID) == "string" and context.characterID ~= "" then return context.characterID end
    local core = Core()
    return core and core.Characters and core.Characters:GetCurrentID()
end

---------------------------------------------------------------------------
-- Contract methods
---------------------------------------------------------------------------
function Opportunities:GetInterestTypes()
    local I = self.INTEREST
    return { types = {
        { id = I.current, title = T("OPPORTUNITIES.CURRENT_TYPE"), description = T("OPPORTUNITIES.CURRENT_TYPE_DESC"), defaultEnabled = true, priority = 2 },
        { id = I.cooldown, title = T("OPPORTUNITIES.COOLDOWN_TYPE"), description = T("OPPORTUNITIES.COOLDOWN_TYPE_DESC"), defaultEnabled = true, priority = 1 },
        { id = I.others, title = T("OPPORTUNITIES.OTHERS_TYPE"), description = T("OPPORTUNITIES.OTHERS_TYPE_DESC"), defaultEnabled = true, priority = 2 },
    } }
end

function Opportunities:GetTriggers()
    local triggers = {}
    for index, trigger in ipairs(self.TRIGGERS) do triggers[index] = trigger end
    return { triggers = triggers }
end

function Opportunities:Evaluate(request)
    local focus = self.focus or {}
    self.focus = focus
    local enabled = EnabledSet(request)
    if not next(enabled) then return { opportunities = {}, complete = true } end
    local list, boundary = self:Collect(CurrentID(type(request) == "table" and request.context), enabled)
    if not list then return { opportunities = {}, complete = false } end
    local opportunities = {}
    for _, entry in ipairs(list) do
        opportunities[#opportunities + 1] = entry.opportunity
        focus[entry.opportunity.id] = entry.target
    end
    self:ScheduleBoundary(boundary)
    return { opportunities = opportunities, complete = true }
end

-- openSource: the Todo page on that character's row and item column.  The
-- target comes from the stable ID; a per-character row focuses the item
-- Evaluate listed first (remembered), else just the character.
local function Target(opportunityID)
    if type(opportunityID) ~= "string" then return nil end
    local prefix = Opportunities.PROVIDER .. ":"
    if opportunityID:sub(1, #prefix) ~= prefix then return nil end
    local rest = opportunityID:sub(#prefix + 1)
    local kind, tail = rest:match("^([%a%-]+):(.+)$")
    if not kind then return nil end
    local known = Opportunities.focus and Opportunities.focus[opportunityID]
    if kind == "todo" or kind == "cooldown" then
        local characterID, itemID = tail:match("^(.+):([^:]+)$")
        if not characterID then return nil end
        return { characterID = characterID, itemID = itemID,
            groupID = known and known.groupID or (kind == "cooldown" and PROFESSION_GROUP or nil) }
    elseif kind == "others" or kind == "cooldowns" then
        return { characterID = tail, itemID = known and known.itemID or nil,
            groupID = known and known.groupID or (kind == "cooldowns" and PROFESSION_GROUP or nil) }
    end
end

function Opportunities:Activate(request)
    if type(request) ~= "table" or (request.action ~= nil and request.action ~= "openSource") then return nil, "unsupported-action" end
    local target = Target(request.opportunityID)
    if not target then return nil, "not-found" end
    if not Addon.FocusTodoPage then return nil, "unavailable" end
    if Addon:FocusTodoPage(target.characterID, target.itemID, target.groupID) == false then return nil, "unavailable" end
    return { opened = true }
end

---------------------------------------------------------------------------
-- Registration and change notification
---------------------------------------------------------------------------
function Opportunities:IsSupported()
    local core = Core()
    return core ~= nil and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(16)
        and type(core.HasCapability) == "function" and core:HasCapability("business-providers", 1)
        and type(core.Contracts) == "table" and type(core.Contracts.Register) == "function"
        and type(core.Contracts.NotifyChanged) == "function" or false
end

-- Idempotent; an unsupported Core silently leaves the provider out (the
-- action hub itself needs API16, so there is nothing to tell the player).
function Opportunities:Initialize()
    if self.ref then return true end
    if not self:IsSupported() then return false end
    local ref = Core().Contracts:Register(Addon.NAME, { kind = "provider", name = self.CONTRACT,
        providerID = self.PROVIDER, version = { major = 1, minor = 0 },
        methods = {
            GetInterestTypes = function() return Opportunities:GetInterestTypes() end,
            GetTriggers = function() return Opportunities:GetTriggers() end,
            Evaluate = function(request) return Opportunities:Evaluate(request) end,
            Activate = function(request) return Opportunities:Activate(request) end,
        } })
    if not ref then return false end
    self.ref = ref
    self.fingerprint = nil
    return true
end

function Opportunities:Shutdown()
    self.generation, self.queued = (self.generation or 0) + 1, nil
    self.boundaryGeneration, self.boundaryAt = (self.boundaryGeneration or 0) + 1, nil
    if self.ref then
        local ref = self.ref
        self.ref = nil
        Core().Contracts:Unregister(Addon.NAME, ref)
    end
end

local function Notify(reason)
    local I = Opportunities.INTEREST
    Core().Contracts:NotifyChanged(Addon.NAME, Opportunities.ref,
        { interestIDs = { I.current, I.cooldown, I.others }, reason = reason })
end

-- Fingerprint of everything this provider would publish for the logged-in
-- character; only a different result wakes TaskHub.
function Opportunities:Fingerprint()
    local list = self:Collect(CurrentID(nil), AllInterests())
    if not list then return nil end
    local opportunities = {}
    for index, entry in ipairs(list) do opportunities[index] = entry.opportunity end
    return Encode(opportunities)
end

-- Called by Addon:NotifyChanged after every Todo commit (observation,
-- settings, Core profession domain, character move or cleanup).  Coalesced
-- to one check per frame.
function Opportunities:Changed()
    if not self.ref or self.queued then return end
    self.queued = true
    local generation = self.generation
    local function Flush()
        if generation ~= Opportunities.generation or not Opportunities.ref then return end
        Opportunities.queued = nil
        local fingerprint = Opportunities:Fingerprint()
        if fingerprint and fingerprint == Opportunities.fingerprint then return end
        Opportunities.fingerprint = fingerprint
        Notify("todo-changed")
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Flush) else Flush() end
end

-- One pending timer for the earliest priority boundary; no polling.
function Opportunities:ScheduleBoundary(at)
    if not at or not self.ref then return end
    local now = Addon:Now()
    if at <= now or (self.boundaryAt and self.boundaryAt > now and self.boundaryAt <= at) then return end
    self.boundaryAt = at
    self.boundaryGeneration = (self.boundaryGeneration or 0) + 1
    local generation = self.boundaryGeneration
    local function Fire()
        if generation ~= Opportunities.boundaryGeneration or not Opportunities.ref then return end
        Opportunities.boundaryAt = nil
        if Addon:Now() < at then return end
        Opportunities.fingerprint = nil
        Notify("priority-boundary")
    end
    local delay = math.max(0.1, at - now + 0.1)
    if C_Timer and C_Timer.NewTimer then C_Timer.NewTimer(delay, Fire)
    elseif C_Timer and C_Timer.After then C_Timer.After(delay, Fire) end
end
