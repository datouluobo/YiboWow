-- Hub panel (redo plan §5.3, §5.4): a standalone lightweight window in the
-- Core visual style with three tabs.
--   现在  all opportunities grouped here / current / others, filter by
--         source plugin, restore ignored / snoozed / blocked items.
--   需求  needs: pending configuration (from the item menu), list with
--         pause / resume / remove, quantity and character edits through
--         Needs:Update (the source re-normalizes), expandable evaluation
--         (suggested route from Routes: who has / who can do, in order);
--         notes add / edit / done / delete. `action.targets` v1 has no search
--         method, so adding happens on business pages (guidance text).
--   关注  interest types per provider: enable, simple params (enum / bool),
--         notify mode hub / chat / both, priority; plus the hub settings.
-- Each tab is built as a list of row descriptors (BuildRows) and drawn by
-- one pooled renderer, so specs can drive the same actions the buttons run.
local Addon = _G.YiboTaskHub
local HubPanel = { tab = "now", filter = nil, expanded = {}, noteEdit = nil, WIDTH = 560, HEIGHT = 520 }
Addon.HubPanel = HubPanel

HubPanel.TABS = { "now", "needs", "interests" }
local GROUPS = { "here", "current", "others" }
local PRIORITY = { [1] = "high", [2] = "normal", [3] = "low" }

local function Core() return Addon.Core end
local function T(...) return Addon:T(...) end
local function Theme() return Core().UITheme end
local function Copy(value) return Core().Defaults:Copy(value) end

local function ShortName(id)
    if Addon.HubFeed then return Addon.HubFeed.ShortName(id) end
    return tostring(id)
end
local function Names(ids)
    local names = {}
    for index, id in ipairs(ids or {}) do names[index] = ShortName(id) end
    return table.concat(names, T("HUB.NAME_SEPARATOR"))
end

local function Report(ok, err)
    if not ok and err then Addon:Print(err) end
    HubPanel:Refresh()
    return ok, err
end

---------------------------------------------------------------------------
-- 现在
---------------------------------------------------------------------------
-- An opportunity belongs to a character when the character is a doer; one
-- without doers (here / current-character scope) belongs to the logged-in
-- character. Shared with the account summary.
function HubPanel.ServesCharacter(opportunity, characterID)
    for _, id in ipairs(opportunity.who or {}) do if id == characterID then return true end end
    if #(opportunity.who or {}) == 0 and opportunity.scope ~= "account" then
        return characterID == Core().Characters:GetCurrentID()
    end
    return false
end
function HubPanel:ProviderOptions()
    local options = { { value = "", label = T("PANEL.FILTER_ALL") } }
    for _, providerID in ipairs(Addon.Opportunities.order or {}) do
        local provider = Addon.Opportunities.providers[providerID]
        local owner = provider and provider.descriptor.owner or providerID
        options[#options + 1] = { value = providerID, label = owner }
    end
    return options
end

function HubPanel:OpportunityRow(opportunity)
    local parts = {}
    if #opportunity.who > 0 then parts[#parts + 1] = Names(opportunity.who) end
    if #opportunity.forWhom > 0 then parts[#parts + 1] = T("HUB.FOR", Names(opportunity.forWhom)) end
    if opportunity.where and opportunity.where.label then parts[#parts + 1] = opportunity.where.label end
    local actions = {}
    if opportunity.where then
        actions[#actions + 1] = { id = "pin", label = T("PANEL.PIN"), run = function()
            return Addon.MapPin:Place(opportunity.where, opportunity.title) end }
    end
    actions[#actions + 1] = { id = "source", label = T("PANEL.SOURCE"), run = function() return Addon.HubFeed:OpenSource(opportunity) end }
    actions[#actions + 1] = { id = "snooze", label = T("PANEL.SNOOZE"), run = function()
        return Report(Addon.Snooze:Snooze(opportunity, "session")) end }
    actions[#actions + 1] = { id = "ignore", label = T("PANEL.IGNORE"), run = function() return Report(Addon.Snooze:Ignore(opportunity)) end }
    return { kind = "item", id = "opp:" .. opportunity.id, text = opportunity.title, sub = table.concat(parts, " · "),
        tone = opportunity.priority == 1 and "warning" or opportunity.priority == 3 and "muted" or nil, actions = actions }
end

function HubPanel:HiddenRows(rows)
    local list = Addon.Snooze:List()
    local function Restore(kind, key)
        return function() return Report(Addon.Snooze:Restore(kind, key)) end
    end
    local count = #list.ignored + #list.snoozed + #list.zones + #list.interests
    rows[#rows + 1] = { kind = "section", text = T("PANEL.HIDDEN", count) }
    if count == 0 then rows[#rows + 1] = { kind = "text", muted = true, text = T("PANEL.HIDDEN_EMPTY") }; return end
    local action = function(kind, key) return { { id = "restore", label = T("PANEL.RESTORE"), run = Restore(kind, key) } } end
    for _, entry in ipairs(list.ignored) do
        rows[#rows + 1] = { kind = "item", id = "ignored:" .. entry.key, text = entry.title or entry.key, sub = T("PANEL.HIDDEN_IGNORED"),
            actions = action("ignored", entry.key) }
    end
    for _, entry in ipairs(list.snoozed) do
        local sub = entry.duration == "session" and T("PANEL.HIDDEN_SESSION")
            or T("PANEL.HIDDEN_UNTIL", date and date("%m-%d %H:%M", entry.untilAt) or tostring(entry.untilAt))
        rows[#rows + 1] = { kind = "item", id = "snoozed:" .. entry.key, text = entry.title or entry.key, sub = sub, actions = action("snoozed", entry.key) }
    end
    for _, entry in ipairs(list.zones) do
        rows[#rows + 1] = { kind = "item", id = "zone:" .. entry.uiMapID, text = entry.label or T("PANEL.ZONE", entry.uiMapID),
            sub = entry.permanent and T("PANEL.HIDDEN_ZONE_BLOCK") or T("PANEL.HIDDEN_ZONE_SKIP"), actions = action("zone", entry.uiMapID) }
    end
    for _, entry in ipairs(list.interests) do
        rows[#rows + 1] = { kind = "item", id = "interest:" .. entry.interestID, text = entry.title, sub = T("PANEL.HIDDEN_INTEREST"),
            actions = action("interest", entry.interestID) }
    end
end

function HubPanel:NowRows()
    local rows = {}
    rows[#rows + 1] = { kind = "choice", id = "filter", label = T("PANEL.FILTER"), options = self:ProviderOptions(), value = self.filter or "",
        onChange = function(value) HubPanel.filter = value ~= "" and value or nil; HubPanel:Refresh() end }
    -- Character focus from the account summary (全部角色 row click).
    local characterID = self.characterFilter
    if characterID then
        rows[#rows + 1] = { kind = "item", id = "character-filter", text = T("PANEL.CHARACTER_FILTER", ShortName(characterID)),
            highlight = true, actions = { { id = "clear", label = T("PANEL.CLEAR_FILTER"),
                run = function() HubPanel.characterFilter = nil; HubPanel:Refresh() end } } }
    end
    local snapshot = Addon.Opportunities.started and Addon.Opportunities:GetSnapshot() or { groups = {} }
    if characterID and Addon.Opportunities.started then
        -- A character focus lists all of that character's items, not the
        -- display snapshot that keeps 3 per interest across all characters.
        local groups = { here = {}, current = {}, others = {} }
        local map = { here = "here", character = "current", account = "others" }
        for _, opportunity in ipairs(Addon.Opportunities:Collect()) do
            table.insert(groups[map[opportunity.scope] or "current"], opportunity)
        end
        snapshot = { groups = groups, overflowTotal = 0 }
    end
    local shown = 0
    for _, group in ipairs(GROUPS) do
        local list = {}
        for _, opportunity in ipairs(snapshot.groups[group] or {}) do
            if (not self.filter or opportunity.providerID == self.filter)
                and (not characterID or HubPanel.ServesCharacter(opportunity, characterID)) then list[#list + 1] = opportunity end
        end
        if #list > 0 then
            rows[#rows + 1] = { kind = "section", text = T("HUB.SECTION." .. group) }
            for _, opportunity in ipairs(list) do rows[#rows + 1] = self:OpportunityRow(opportunity); shown = shown + 1 end
        end
    end
    if shown == 0 then rows[#rows + 1] = { kind = "text", muted = true, text = T("PANEL.NOW_EMPTY") } end
    if (snapshot.overflowTotal or 0) > 0 then rows[#rows + 1] = { kind = "text", muted = true, text = T("PANEL.OVERFLOW", snapshot.overflowTotal) } end
    self:HiddenRows(rows)
    return rows
end

---------------------------------------------------------------------------
-- 需求
---------------------------------------------------------------------------
local function QuantityKey(intent)
    local conditions = type(intent.conditions) == "table" and intent.conditions or {}
    for _, key in ipairs({ "quantity", "count" }) do if type(conditions[key]) == "number" then return key end end
end

local function CharacterOptions()
    local options = {}
    for _, character in ipairs(Core().Characters:GetAll({ identityOnly = true }) or {}) do
        options[#options + 1] = { value = character.id, label = ShortName(character.id), class = character.class }
    end
    return options
end

-- SetQuantity / SetCharacter re-normalize through the source (Needs:Update).
function HubPanel:SetQuantity(needID, value)
    local need = Addon.Needs:Get(needID)
    if not need then return Report(nil, T("NEEDS.NOT_FOUND")) end
    local key, amount = QuantityKey(need.intent), tonumber(value)
    if not key or not amount or amount < 1 or amount % 1 ~= 0 then return Report(nil, T("PANEL.QUANTITY_INVALID")) end
    local intent = Copy(need.intent)
    intent.conditions[key] = amount
    return Report(Addon.Needs:Update(needID, need.revision, { intent = intent }))
end
function HubPanel:SetCharacter(needID, characterID)
    local need = Addon.Needs:Get(needID)
    if not need then return Report(nil, T("NEEDS.NOT_FOUND")) end
    if need.intent.scope.mode ~= "character" then return Report(nil, "invalid-scope") end
    local intent = Copy(need.intent)
    intent.scope.characterID = characterID
    return Report(Addon.Needs:Update(needID, need.revision, { intent = intent }))
end

function HubPanel:NeedDetailRows(rows, need)
    local intent = need.intent
    local key = QuantityKey(intent)
    if key then
        -- Stepper, not a text field: each step re-normalizes through the source.
        local amount = intent.conditions[key]
        rows[#rows + 1] = { kind = "stepper", id = "qty:" .. need.id, label = T("PANEL.QUANTITY"), value = amount, min = 1, indent = 1,
            onStep = function(delta) return HubPanel:SetQuantity(need.id, math.max(1, amount + delta)) end,
            onSubmit = function(value) return HubPanel:SetQuantity(need.id, value) end }
    end
    if intent.scope.mode == "character" then
        rows[#rows + 1] = { kind = "choice", id = "char:" .. need.id, label = T("PANEL.CHARACTER"), options = CharacterOptions(),
            value = intent.scope.characterID, character = true, indent = 1,
            onChange = function(value) HubPanel:SetCharacter(need.id, value) end }
    else
        rows[#rows + 1] = { kind = "text", muted = true, indent = 1, text = T("PANEL.ACCOUNT_SCOPE", Names(intent.scope.characterIDs)) }
    end
    local evaluation = need.evaluation or Addon.Needs:GetEvaluation(need.id)
    local task = evaluation and evaluation.task
    if task then
        local summary = task.summary or task.reason or T("NEEDS.STATE." .. need.state)
        rows[#rows + 1] = { kind = "text", indent = 1, text = T("PANEL.EVALUATION", tostring(summary)) }
    elseif evaluation and evaluation.unavailable then
        rows[#rows + 1] = { kind = "text", muted = true, indent = 1, text = T("PANEL.EVALUATION_UNAVAILABLE") }
    end
    -- Suggested route (Routes, recomputed on every render, never saved).
    local route = Addon.Routes:Build(need.id)
    if not route or #route.steps == 0 then
        rows[#rows + 1] = { kind = "text", muted = true, indent = 1, text = T("PANEL.NEED_NO_OPPORTUNITY") }
        return
    end
    rows[#rows + 1] = { kind = "text", indent = 1, text = T("ROUTE.TITLE", #route.steps) }
    for _, step in ipairs(route.steps) do
        rows[#rows + 1] = { kind = "text", indent = 1, id = "route:" .. need.id .. ":" .. step.index, text = Addon.Routes:StepText(step) }
    end
end

-- Configure form (redo plan §5.4). Opened only when the source still lacks
-- a choice after defaults (Hooks.ConfigureNeed) or when the player picks
-- 调整… on a need row (Adjust). Every field is a choice: enum -> dropdown,
-- boolean -> toggle, number -> stepper (- value +) prefilled with the
-- source default; free text never appears. Each field shows its one-line
-- explanation (field.description).
local function ScopeCharacter(intent)
    local scope = type(intent.scope) == "table" and intent.scope or {}
    return scope.characterID
end

local function FieldKind(field)
    if field.kind == "character" then return "character" end
    if type(field.options) == "table" and #field.options > 0 then return "select" end
    if field.kind == "boolean" or field.kind == "bool" or type(field.default) == "boolean" then return "boolean" end
    return "number"
end

-- Normalized field list: source descriptors (strings are legacy ids) plus
-- the character picker when the source asks for one.
local function NormalizeFields(spec, intent, includeCharacter)
    local fields = {}
    for _, field in ipairs(type(spec.fields) == "table" and spec.fields or {}) do
        if type(field) == "string" then
            fields[#fields + 1] = field == "character" and { id = "character", kind = "character" } or { id = field, kind = "number" }
        elseif type(field) == "table" and type(field.id) == "string" and field.kind ~= "multiselect" then
            local copy = Copy(field)
            copy.kind = FieldKind(copy)
            fields[#fields + 1] = copy
        end
    end
    local scope = type(intent.scope) == "table" and intent.scope or {}
    local wantsCharacter = includeCharacter or spec.needsCharacter
        or (scope.mode ~= "account" and not scope.characterID and #fields == 0)
    if wantsCharacter and scope.mode ~= "account" then
        local has
        for _, field in ipairs(fields) do if field.kind == "character" then has = true end end
        if not has then table.insert(fields, 1, { id = "character", kind = "character", options = spec.characterOptions }) end
    end
    return fields
end

function HubPanel:Configure(intent)
    self.pending = { intent = Copy(intent), values = {} }
    local normalized = Addon.Needs:Normalize(intent)
    if type(normalized) == "table" and normalized.needsConfiguration then self.pending.spec = normalized end
    self:Open("needs")
    return true
end

-- 调整…: the same form for an existing need, prefilled with its values and
-- saved through Needs:Update (the source re-normalizes).
function HubPanel:Adjust(needID)
    local need = Addon.Needs:Get(needID)
    if not need then return Report(nil, T("NEEDS.NOT_FOUND")) end
    local normalized = Addon.Needs:Normalize(need.intent)
    local spec = type(normalized) == "table" and normalized or { fields = {} }
    self.pending = { intent = Copy(need.intent), values = {}, needID = needID, title = need.title,
        spec = { fields = spec.fields, characterOptions = spec.characterOptions, title = need.title } }
    self.expanded[needID] = true
    self:Open("needs")
    return true
end

-- Current value of a field: what the player picked, else the intent's own
-- value, else the source default (prefilled; the player never types).
function HubPanel:PendingValue(field)
    local pending = self.pending
    if not pending then return nil end
    local value = pending.values[field.id]
    if value ~= nil then return value end
    if field.kind == "character" then return ScopeCharacter(pending.intent) end
    local conditions = type(pending.intent.conditions) == "table" and pending.intent.conditions or {}
    if conditions[field.id] ~= nil then return conditions[field.id] end
    if field.id == "repeatPolicy" and pending.intent.repeatPolicy ~= nil then return pending.intent.repeatPolicy end
    return field.default
end

function HubPanel:PendingFields()
    local pending = self.pending
    if not pending then return {} end
    local scope = type(pending.intent.scope) == "table" and pending.intent.scope or {}
    return NormalizeFields(pending.spec or {}, pending.intent, pending.needID ~= nil and scope.mode == "character")
end

function HubPanel:SetPendingValue(fieldID, value)
    if not self.pending then return nil end
    self.pending.values[fieldID] = value
    return true
end

-- Stepper: delta in steps, clamped to the field's min / max.
function HubPanel:StepPending(fieldID, delta)
    for _, field in ipairs(self:PendingFields()) do
        if field.id == fieldID then
            local step = tonumber(field.step) or 1
            local value = (tonumber(self:PendingValue(field)) or tonumber(field.min) or 1) + delta * step
            if field.min ~= nil then value = math.max(tonumber(field.min), value) end
            if field.max ~= nil then value = math.min(tonumber(field.max), value) end
            self.pending.values[fieldID] = value
            self:Refresh()
            return value
        end
    end
end

function HubPanel:PendingTitle()
    local pending = self.pending
    local item = pending.title or (pending.spec and pending.spec.title) or pending.intent.title or T("PANEL.PENDING_ITEM")
    local characterID = pending.values.character or ScopeCharacter(pending.intent)
    if characterID then return T("PANEL.CONFIGURE_TITLE", ShortName(characterID), item) end
    return T("PANEL.CONFIGURE_TITLE_ACCOUNT", item)
end

function HubPanel:SubmitPending()
    local pending = self.pending
    if not pending then return nil, "no-pending" end
    local intent = Copy(pending.intent)
    intent.conditions = type(intent.conditions) == "table" and intent.conditions or {}
    intent.conditions.missing = nil
    for _, field in ipairs(self:PendingFields()) do
        local value = self:PendingValue(field)
        if field.kind == "character" then
            if value ~= nil then intent.scope = { mode = "character", characterID = value } end
        elseif value ~= nil then
            intent.conditions[field.id] = field.kind == "number" and (tonumber(value) or value) or value
        end
    end
    local result, err
    if pending.needID then
        local need = Addon.Needs:Get(pending.needID)
        if not need then self.pending = nil; return Report(nil, T("NEEDS.NOT_FOUND")) end
        result, err = Addon.Needs:Update(pending.needID, need.revision, { intent = intent })
    else
        result, err = Addon.Needs:Add(intent)
    end
    if not result then return Report(nil, err) end
    if result.needsConfiguration then
        pending.intent, pending.spec = intent, result
        return Report(nil, T("NEEDS.NEEDS_DETAILS"))
    end
    self.pending = nil
    self.expanded[result.id] = true
    Report(true)
    return result
end

function HubPanel:PendingRows(rows)
    local pending = self.pending
    if not pending then return end
    rows[#rows + 1] = { kind = "section", id = "pending:title", text = self:PendingTitle() }
    for _, field in ipairs(self:PendingFields()) do
        local value = self:PendingValue(field)
        local label = field.label or (field.kind == "character" and T("PANEL.CHARACTER")) or field.id
        if field.kind == "character" then
            rows[#rows + 1] = { kind = "choice", id = "pending:character", label = T("PANEL.CHARACTER"), indent = 1, character = true,
                options = type(field.options) == "table" and #field.options > 0 and field.options or CharacterOptions(),
                value = value, onChange = function(selected) HubPanel:SetPendingValue("character", selected); HubPanel:Refresh() end }
        elseif field.kind == "select" then
            rows[#rows + 1] = { kind = "choice", id = "pending:" .. field.id, label = label, indent = 1, options = field.options,
                value = value, onChange = function(selected) HubPanel:SetPendingValue(field.id, selected) end }
        elseif field.kind == "boolean" then
            rows[#rows + 1] = { kind = "check", id = "pending:" .. field.id, label = label, indent = 1, checked = value == true,
                onToggle = function(checked) HubPanel:SetPendingValue(field.id, checked == true) end }
        else
            rows[#rows + 1] = { kind = "stepper", id = "pending:" .. field.id, label = label, indent = 1,
                value = tonumber(value) or tonumber(field.min) or 1, min = field.min, max = field.max, step = field.step,
                onStep = function(delta) return HubPanel:StepPending(field.id, delta) end }
        end
        local help = field.description or (field.kind == "character" and T("PANEL.CHARACTER_HELP")) or nil
        if help then rows[#rows + 1] = { kind = "text", id = "pending:help:" .. field.id, muted = true, indent = 2, text = help } end
    end
    rows[#rows + 1] = { kind = "item", id = "pending:actions", text = "", actions = {
        { id = "add", label = pending.needID and T("PANEL.SAVE") or T("PANEL.ADD"), kind = "primary", run = function() return HubPanel:SubmitPending() end },
        { id = "cancel", label = T("PANEL.CANCEL"), run = function() HubPanel.pending = nil; HubPanel:Refresh() end } } }
end

function HubPanel:NeedRows(rows)
    local Needs = Addon.Needs
    rows[#rows + 1] = { kind = "section", text = T("PANEL.NEEDS") }
    rows[#rows + 1] = { kind = "text", muted = true, text = T("PANEL.NEEDS_GUIDE") }
    local list = Needs:List()
    if #list == 0 then rows[#rows + 1] = { kind = "text", muted = true, text = T("PANEL.NEEDS_EMPTY") } end
    for _, need in ipairs(list) do
        local expanded = self.expanded[need.id] == true
        local actions = { { id = "toggle", label = expanded and T("PANEL.COLLAPSE") or T("PANEL.EXPAND"),
            run = function() HubPanel.expanded[need.id] = not expanded or nil; HubPanel:Refresh() end } }
        if need.state == "active" then
            actions[#actions + 1] = { id = "pause", label = T("PANEL.PAUSE"), run = function() return Report(Needs:Pause(need.id)) end }
        else
            actions[#actions + 1] = { id = "resume", label = T("PANEL.RESUME"), run = function() return Report(Needs:Resume(need.id)) end }
        end
        actions[#actions + 1] = { id = "adjust", label = T("PANEL.ADJUST"), run = function() return HubPanel:Adjust(need.id) end }
        actions[#actions + 1] = { id = "remove", label = T("PANEL.REMOVE"), kind = "danger", run = function() return HubPanel:ConfirmRemove(need) end }
        rows[#rows + 1] = { kind = "item", id = "need:" .. need.id, text = need.title, sub = T("NEEDS.STATE." .. need.state),
            tone = need.state == "paused" and "muted" or need.state == "completed" and "success" or nil, actions = actions,
            highlight = self.focusNeed == need.id }
        if expanded then self:NeedDetailRows(rows, need) end
    end
end

function HubPanel:ConfirmRemove(need)
    local confirmation = Core().ItemConfirmation
    local function Remove() return Report(Addon.Needs:Remove(need.id)) end
    if self.confirmDirect or not (confirmation and confirmation.Show) then return Remove() end
    local shown = confirmation:Show({ text = T("PANEL.REMOVE_CONFIRM", need.title), OnAccept = Remove })
    if not shown then return Remove() end
    return true
end

-- Notes: text, manual done, edit in place of the add input.
function HubPanel:SubmitNote(text)
    local Needs = Addon.Needs
    local result, err
    if self.noteEdit then
        result, err = Needs:UpdateNote(self.noteEdit, { text = text })
        if result then self.noteEdit = nil end
    else
        result, err = Needs:AddNote(text)
    end
    return Report(result, err)
end

function HubPanel:NoteRows(rows)
    local Needs = Addon.Needs
    rows[#rows + 1] = { kind = "section", text = T("PANEL.NOTES") }
    local editing = self.noteEdit and Needs:GetNote(self.noteEdit)
    if self.noteEdit and not editing then self.noteEdit = nil end
    rows[#rows + 1] = { kind = "input", id = "note", placeholder = T("PANEL.NOTE_PLACEHOLDER"), value = editing and editing.text or "",
        submitLabel = editing and T("PANEL.SAVE") or T("PANEL.ADD"), maxLetters = Needs.NOTE_MAX, numeric = false, clearOnSubmit = true,
        onSubmit = function(text) return HubPanel:SubmitNote(text) end }
    local notes = Needs:ListNotes()
    if #notes == 0 then rows[#rows + 1] = { kind = "text", muted = true, text = T("PANEL.NOTES_EMPTY") } end
    for _, note in ipairs(notes) do
        rows[#rows + 1] = { kind = "item", id = "note:" .. note.id, text = note.text, check = note.done,
            onToggle = function(checked) return Report(Needs:SetNoteDone(note.id, checked)) end,
            sub = note.characterID and ShortName(note.characterID) or nil, tone = note.done and "muted" or nil,
            highlight = self.focusNote == note.id,
            actions = {
                { id = "edit", label = T("PANEL.EDIT"), run = function() HubPanel.noteEdit = note.id; HubPanel:Refresh() end },
                { id = "delete", label = T("PANEL.DELETE"), kind = "danger", run = function() return Report(Needs:RemoveNote(note.id)) end },
            } }
    end
end

function HubPanel:NeedsRows()
    local rows = {}
    self:PendingRows(rows)
    self:NeedRows(rows)
    self:NoteRows(rows)
    return rows
end

---------------------------------------------------------------------------
-- 关注
---------------------------------------------------------------------------
local function ParamRow(interest, param, value)
    local label = type(param.label) == "string" and param.label or type(param.title) == "string" and param.title or param.id
    local current = value
    if current == nil then current = param.default end
    if type(param.options) == "table" and #param.options > 0 and type(current) ~= "table" then
        local options = {}
        for _, option in ipairs(param.options) do
            if type(option) == "table" and option.value ~= nil then options[#options + 1] = { value = option.value, label = tostring(option.label or option.value) }
            elseif type(option) == "string" or type(option) == "number" then options[#options + 1] = { value = option, label = tostring(option) } end
        end
        return { kind = "choice", id = "param:" .. interest.id .. ":" .. param.id, label = label, options = options, value = current, indent = 1,
            onChange = function(selected) return Report(Addon.Interests:SetParam(interest.id, param.id, selected)) end }
    end
    if type(current) == "boolean" or param.kind == "boolean" or param.type == "boolean" then
        return { kind = "check", id = "param:" .. interest.id .. ":" .. param.id, label = label, checked = current == true, indent = 1,
            onToggle = function(checked) return Report(Addon.Interests:SetParam(interest.id, param.id, checked)) end }
    end
end

function HubPanel:InterestRows()
    local rows, Interests = {}, Addon.Interests
    local list, provider = Interests:List(), nil
    if #list == 0 then rows[#rows + 1] = { kind = "text", muted = true, text = T("PANEL.INTERESTS_EMPTY") } end
    local notifyOptions = {}
    for _, mode in ipairs(Interests.NOTIFY_MODES) do notifyOptions[#notifyOptions + 1] = { value = mode, label = T("PANEL.NOTIFY." .. mode) } end
    for _, interest in ipairs(list) do
        if interest.providerID ~= provider then
            provider = interest.providerID
            local entry = Addon.Opportunities.providers[provider]
            rows[#rows + 1] = { kind = "section", text = entry and entry.descriptor.owner or provider }
        end
        rows[#rows + 1] = { kind = "check", id = "interest:" .. interest.id, label = interest.title, checked = interest.enabled,
            sub = T("PANEL.PRIORITY", T("PANEL.PRIORITY." .. (PRIORITY[interest.priority] or "normal"))),
            tooltip = interest.description,
            onToggle = function(checked) return Report(Interests:SetEnabled(interest.id, checked)) end }
        if interest.enabled then
            rows[#rows + 1] = { kind = "choice", id = "notify:" .. interest.id, label = T("PANEL.NOTIFY"), options = notifyOptions,
                value = interest.notify, indent = 1, onChange = function(mode) return Report(Interests:SetNotify(interest.id, mode)) end }
            for _, param in ipairs(interest.params or {}) do
                local row = ParamRow(interest, param, interest.values[param.id])
                if row then rows[#rows + 1] = row end
            end
        end
    end
    rows[#rows + 1] = { kind = "section", text = T("SETTINGS.TITLE") }
    for _, setting in ipairs(Addon.Settings and Addon.Settings:List() or {}) do
        rows[#rows + 1] = { kind = "check", id = "setting:" .. setting.id, label = setting.label, checked = setting.value,
            onToggle = function(checked) Addon.Settings:Set(setting.id, checked); HubPanel:Refresh() end }
    end
    return rows
end

function HubPanel:BuildRows(tab)
    tab = tab or self.tab
    if tab == "needs" then return self:NeedsRows() end
    if tab == "interests" then return self:InterestRows() end
    return self:NowRows()
end

-- Finds a row and its action by id (specs and keyboard-free automation).
function HubPanel:FindRow(rowID, tab)
    for _, row in ipairs(self.lastRows or self:BuildRows(tab)) do if row.id == rowID then return row end end
end
function HubPanel:Run(rowID, actionID)
    local row = self:FindRow(rowID)
    if not row then return nil, "unknown-row" end
    for _, action in ipairs(row.actions or {}) do if action.id == actionID then return action.run() end end
    return nil, "unknown-action"
end

---------------------------------------------------------------------------
-- Rendering (Core theme)
---------------------------------------------------------------------------
local function CreateCloseButton(parent, onClick)
    local Th = Theme()
    local button = Th:CreateButton(parent, Th.Size.compact, "×")
    button:SetHeight(Th.Size.compact)
    button.SetState = function(control)
        control:SetBackdropColor(0, 0, 0, 0)
        control:SetBackdropBorderColor(0, 0, 0, 0)
        control.label:SetTextColor(unpack(Th.Colors.muted))
    end
    button:SetState()
    button:SetScript("OnEnter", function(control) control.label:SetTextColor(unpack(Th.Colors.text)) end)
    button:SetScript("OnLeave", function(control) control:SetState() end)
    button:SetScript("OnClick", onClick)
    return button
end

function HubPanel:Create()
    if self.frame then return self.frame end
    local Th = Theme()
    local frame = CreateFrame("Frame", "YiboTaskHubPanel", UIParent, "BackdropTemplate")
    frame:SetSize(self.WIDTH, self.HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    Th:ApplyPixelBackdrop(frame)
    frame:SetBackdropColor(unpack(Th.Colors.bg))
    frame:SetBackdropBorderColor(unpack(Th.Colors.line))
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "YiboTaskHubPanel") end

    local titleBar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    titleBar:SetPoint("TOPLEFT"); titleBar:SetPoint("TOPRIGHT")
    titleBar:SetHeight(Th.Size.action)
    titleBar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    titleBar:SetBackdropColor(unpack(Th.Colors.toolbar))
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() frame:StartMoving() end)
    titleBar:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    local rule = Th:CreatePixelRule(titleBar, "horizontal", { color = Th.Colors.lineSoft })
    rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT")
    frame.close = CreateCloseButton(titleBar, function() HubPanel:Close() end)
    frame.close:SetPoint("RIGHT", titleBar, "RIGHT", -Th.Space.xxs, 0)
    frame.title = Th:CreateText(titleBar, Th.Font.section, Th.Colors.text, "LEFT")
    frame.title:SetPoint("LEFT", titleBar, "LEFT", Th.Space.sm, 0)
    frame.title:SetPoint("RIGHT", frame.close, "LEFT", -Th.Space.xxs, 0)
    frame.title:SetText(T("HUB.TITLE"))
    frame.titleBar = titleBar

    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    local definitions = {}
    for _, id in ipairs(self.TABS) do definitions[#definitions + 1] = { id = id, title = T("PANEL.TAB." .. id) } end
    frame.tabs = Th:CreateBusinessTabs(body, definitions, function(id) HubPanel:SelectTab(id) end)
    local inset = Th.Geometry.mainInset
    local scroll = Th:CreateScrollFrame(body)
    scroll:SetPoint("TOPLEFT", frame.tabs, "BOTTOMLEFT", 0, -Th.Space.xs)
    scroll:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -inset, inset)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(self.WIDTH - inset * 2 - 16, 1)
    scroll:SetScrollChild(content)
    frame.scroll, frame.content = scroll, content
    frame.pool = {}
    frame:SetScript("OnHide", function() HubPanel.focusNeed, HubPanel.focusNote, HubPanel.characterFilter = nil, nil, nil end)
    self.frame = frame
    return frame
end

-- One pooled widget per row position and kind.
local function Acquire(frame, index, kind)
    local key = kind .. ":" .. index
    local widget = frame.pool[key]
    if widget then return widget, false end
    widget = CreateFrame("Frame", nil, frame.content)
    widget.kind = kind
    frame.pool[key] = widget
    return widget, true
end

local function ToneColor(tone)
    local colors = Theme().Colors
    return tone and colors[tone] or colors.text
end

function HubPanel:RenderRow(widget, created, row, width)
    local Th = Theme()
    local indent = (row.indent or 0) * Th.Space.md
    local height = Th.Size.standard
    if created then
        widget.text = Th:CreateText(widget, Th.Font.body, Th.Colors.text, "LEFT")
        widget.sub = Th:CreateText(widget, Th.Font.assist, Th.Colors.muted, "LEFT")
        widget.buttons = {}
    end
    widget.row = row
    widget.text:ClearAllPoints(); widget.sub:ClearAllPoints()
    widget.sub:SetText(""); widget.sub:Hide()
    for _, button in ipairs(widget.buttons) do button:Hide() end
    if widget.control then widget.control:Hide() end
    if widget.submit then widget.submit:Hide() end
    if row.kind == "section" then
        widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.section)
        widget.text:SetTextColor(unpack(Th.Colors.muted))
        widget.text:SetPoint("LEFT", widget, "LEFT", 0, 0)
        widget.text:SetText(row.text)
        height = Th.Size.compact
    elseif row.kind == "text" then
        widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.assist)
        widget.text:SetTextColor(unpack(row.muted and Th.Colors.muted or Th.Colors.text))
        widget.text:SetWordWrap(true)
        widget.text:SetPoint("TOPLEFT", widget, "TOPLEFT", indent, -4)
        widget.text:SetWidth(width - indent)
        widget.text:SetText(row.text)
        height = math.max(Th.Size.compact, (widget.text:GetStringHeight() or Th.Font.assist) + 8)
    elseif row.kind == "item" then
        local right = 0
        for index = #(row.actions or {}), 1, -1 do
            local action = row.actions[index]
            local button = widget.buttons[index]
            if not button then
                button = Th:CreateButton(widget, 60, "", "secondary")
                button:SetHeight(Th.Size.compact)
                widget.buttons[index] = button
            end
            local buttonWidth = Th:MeasureText(Th.Font.body, action.label) + Th.Space.md
            button:SetWidth(buttonWidth)
            button.kind = action.kind or "secondary"
            button:SetText(action.label)
            button:SetState("default")
            button:ClearAllPoints()
            button:SetPoint("RIGHT", widget, "RIGHT", -right, 0)
            button.action = action
            button:SetScript("OnClick", function(control) control.action.run() end)
            button:Show()
            right = right + buttonWidth + Th.Space.xxs
        end
        local left = indent
        if row.check ~= nil then
            if not widget.control or widget.control.kind ~= "check" then
                widget.control = Th:CreateCheckbox(widget, "")
                widget.control.kind = "check"
                widget.control:SetWidth(20)
            end
            widget.control:ClearAllPoints()
            widget.control:SetPoint("LEFT", widget, "LEFT", indent, 0)
            widget.control:SetChecked(row.check == true)
            widget.control:SetScript("OnClick", function(control) control.row.onToggle(not control:GetChecked()) end)
            widget.control.row = row
            widget.control:Show()
            left = indent + 24
        end
        widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.body)
        widget.text:SetWordWrap(false)
        widget.text:SetTextColor(unpack(row.highlight and Th.Colors.accent or ToneColor(row.tone)))
        widget.text:SetText(row.text)
        if row.sub and row.sub ~= "" then
            widget.text:SetPoint("TOPLEFT", widget, "TOPLEFT", left, -2)
            widget.text:SetPoint("RIGHT", widget, "RIGHT", -right - Th.Space.xs, 0)
            widget.sub:SetPoint("TOPLEFT", widget.text, "BOTTOMLEFT", 0, -2)
            widget.sub:SetPoint("RIGHT", widget, "RIGHT", -right - Th.Space.xs, 0)
            widget.sub:SetText(row.sub); widget.sub:Show()
            height = Th.Size.double
        else
            widget.text:SetPoint("LEFT", widget, "LEFT", left, 0)
            widget.text:SetPoint("RIGHT", widget, "RIGHT", -right - Th.Space.xs, 0)
        end
    elseif row.kind == "stepper" then
        -- Number choice without typing: label, [-] value [+].
        widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.body)
        widget.text:SetTextColor(unpack(Th.Colors.text))
        widget.text:SetWordWrap(false)
        widget.text:SetPoint("LEFT", widget, "LEFT", indent, 0)
        widget.text:SetText(row.label or "")
        local labelWidth = math.max(96, Th:MeasureText(Th.Font.body, row.label or "") + Th.Space.sm)
        widget.text:SetWidth(labelWidth)
        if not widget.minus then
            widget.minus = Th:CreateButton(widget, Th.Size.standard, "-", "secondary")
            widget.plus = Th:CreateButton(widget, Th.Size.standard, "+", "secondary")
            widget.value = Th:CreateText(widget, Th.Font.body, Th.Colors.text, "CENTER")
        end
        widget.minus:ClearAllPoints(); widget.minus:SetPoint("LEFT", widget, "LEFT", indent + labelWidth, 0)
        widget.value:ClearAllPoints(); widget.value:SetPoint("LEFT", widget.minus, "RIGHT", Th.Space.xxs, 0); widget.value:SetWidth(96)
        widget.plus:ClearAllPoints(); widget.plus:SetPoint("LEFT", widget.value, "RIGHT", Th.Space.xxs, 0)
        widget.value:SetText(tostring(row.value or ""))
        widget.minus.row, widget.plus.row = row, row
        widget.minus:SetScript("OnClick", function(control) control.row.onStep(-1) end)
        widget.plus:SetScript("OnClick", function(control) control.row.onStep(1) end)
        local atMin = row.min ~= nil and tonumber(row.value) ~= nil and tonumber(row.value) <= tonumber(row.min)
        local atMax = row.max ~= nil and tonumber(row.value) ~= nil and tonumber(row.value) >= tonumber(row.max)
        if widget.minus.SetEnabled then widget.minus:SetEnabled(not atMin) end
        if widget.plus.SetEnabled then widget.plus:SetEnabled(not atMax) end
        widget.minus:Show(); widget.plus:Show(); widget.value:Show()
    else
        -- Labeled control rows: choice / check / input.
        local labelWidth = 0
        widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.body)
        widget.text:SetTextColor(unpack(Th.Colors.text))
        widget.text:SetWordWrap(false)
        if row.kind ~= "check" and row.label then
            widget.text:SetPoint("LEFT", widget, "LEFT", indent, 0)
            widget.text:SetText(row.label)
            labelWidth = math.max(96, Th:MeasureText(Th.Font.body, row.label) + Th.Space.sm)
            widget.text:SetWidth(labelWidth)
        else
            widget.text:SetText("")
        end
        if not widget.control or widget.control.kind ~= row.kind or widget.control.character ~= row.character then
            if widget.control then widget.control:Hide() end
            if row.kind == "choice" then
                widget.control = Th:CreateDropdown(widget, 220, {}, row.character and "character" or nil)
                widget.control.character = row.character
            elseif row.kind == "check" then
                widget.control = Th:CreateCheckbox(widget, "")
            else
                local options = { width = 220, numeric = row.numeric, maxLetters = row.maxLetters, placeholder = row.placeholder }
                options.OnChanged = function(text, user, control) if user and control.row.onChange then control.row.onChange(text) end end
                options.OnSubmit = function(text, control)
                    if control.row.onSubmit then control.row.onSubmit(text) end
                end
                widget.control = Th:CreateInput(widget, options)
            end
            widget.control.kind = row.kind
        end
        local control = widget.control
        control.row = row
        control:ClearAllPoints()
        control:SetPoint("LEFT", widget, "LEFT", indent + labelWidth, 0)
        if row.kind == "choice" then
            control:SetOptions(row.options or {})
            control:SetValue(row.value)
            control:SetOnValueChanged(function(value) if control.row.onChange then control.row.onChange(value) end end)
        elseif row.kind == "check" then
            control:SetWidth(width - indent - 140)
            control.label:SetText(row.label)
            control:SetChecked(row.checked == true)
            control:SetScript("OnClick", function(self) self:SetChecked(not self:GetChecked()); self.row.onToggle(self:GetChecked()) end)
            if row.tooltip and Th.BindTooltip then Th:BindTooltip(control, row.label, { row.tooltip }) end
            if row.sub then
                widget.sub:SetPoint("RIGHT", widget, "RIGHT", 0, 0)
                widget.sub:SetText(row.sub); widget.sub:Show()
            end
        else
            -- Pooled inputs are reused by whichever input row lands in this
            -- slot: re-apply every per-row mode, or a numeric field rendered
            -- earlier leaves the notes box digits-only.
            control:SetNumeric(row.numeric == true)
            control:SetMaxLetters(row.maxLetters or 255)
            if control.placeholder then control.placeholder:SetText(row.placeholder or "") end
            local inputWidth = row.submitLabel and (width - indent - labelWidth - 96) or 220
            control:SetWidth(math.max(120, inputWidth))
            control:SetValue(row.value or "")
            if row.submitLabel then
                if not widget.submit then widget.submit = Th:CreateButton(widget, 88, "", "primary") end
                widget.submit:ClearAllPoints()
                widget.submit:SetPoint("LEFT", control, "RIGHT", Th.Space.xs, 0)
                widget.submit:SetText(row.submitLabel)
                widget.submit:SetScript("OnClick", function() control.row.onSubmit(control:GetText()) end)
                widget.submit:Show()
            end
        end
        control:Show()
    end
    return height
end

function HubPanel:Render()
    local frame = self.frame
    if not frame then return end
    local rows = self:BuildRows(self.tab)
    self.lastRows = rows
    frame.tabs:SetActive(self.tab)
    local Th = Theme()
    local width = (frame.content:GetWidth() or self.WIDTH) - Th.Space.xs
    for _, widget in pairs(frame.pool) do widget:Hide() end
    local y, used = 0, {}
    for index, row in ipairs(rows) do
        local kind = (row.kind == "section" or row.kind == "text") and "label" or row.kind
        used[kind] = (used[kind] or 0) + 1
        local widget, created = Acquire(frame, used[kind], kind)
        local height = self:RenderRow(widget, created, row, width)
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -y)
        widget:SetPoint("RIGHT", frame.content, "RIGHT", 0, 0)
        widget:SetHeight(height)
        widget:Show()
        widget.index = index
        y = y + height + Th.Space.xxs
    end
    frame.content:SetHeight(math.max(1, y))
    if frame.scroll.SetContentHeight then frame.scroll:SetContentHeight(y) end
    if frame.scroll.UpdateScrollbar then pcall(frame.scroll.UpdateScrollbar, frame.scroll) end
    self.renderedRows = #rows
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
function HubPanel:IsShown() return self.frame ~= nil and self.frame:IsShown() end

function HubPanel:SelectTab(tab)
    local valid = false
    for _, id in ipairs(self.TABS) do if id == tab then valid = true end end
    if not valid then return nil, "invalid-tab" end
    self.tab = tab
    if self.frame and self.frame.scroll.SetVerticalScroll then self.frame.scroll:SetVerticalScroll(0) end
    self:Render()
    return true
end

function HubPanel:Open(tab)
    if not Addon.initialized then return nil, "not-ready" end
    if not (CreateFrame and UIParent and Core().UITheme) then return nil, "no-ui" end
    self:Create()
    if tab then self.tab = tab end
    self.frame:Show()
    self:Render()
    return true
end

function HubPanel:Close()
    if self.frame then self.frame:Hide() end
end

function HubPanel:Toggle(tab)
    if self:IsShown() and (not tab or tab == self.tab) then self:Close(); return false end
    return self:Open(tab)
end

-- Re-render while shown; data listeners call this.
function HubPanel:Refresh()
    if self:IsShown() then self:Render() end
end

function HubPanel:LocateNeed(needID)
    if not Addon.Needs:Get(needID) then return false end
    self.expanded[needID] = true
    self.focusNeed, self.focusNote = needID, nil
    return self:Open("needs") == true
end

function HubPanel:LocateNote(noteID)
    if not Addon.Needs:GetNote(noteID) then return false end
    self.focusNote, self.focusNeed = noteID, nil
    return self:Open("needs") == true
end

-- 现在 filtered to one character (account summary row click).
function HubPanel:LocateCharacter(characterID)
    if type(characterID) ~= "string" or characterID == "" then return false end
    self.characterFilter = characterID
    return self:Open("now") == true
end

function HubPanel:Start()
    if self.started then return true end
    self.started = true
    Addon.Hooks.ConfigureNeed = function(intent) return HubPanel:Configure(intent) end
    Addon.Hooks.LocateNeed = function(id) return HubPanel:LocateNeed(id) end
    local refresh = function() HubPanel:Refresh() end
    Addon.Opportunities:Subscribe(refresh)
    Addon.Needs:Subscribe(refresh)
    Addon.Snooze:Subscribe(refresh)
    Addon.Interests:Subscribe(refresh)
    return true
end
