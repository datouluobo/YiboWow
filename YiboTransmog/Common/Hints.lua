local _, Addon = ...

-- Item hints shared by every target: the appearance line on item tooltips,
-- the 「可放心卖」 line for carried bag items, merchant badges and the quest
-- reward summary. Pure logic over the data layer: native reads go through
-- Addon.Collection, target rules through Addon.Rules, frame hooks live in
-- Common/ItemHooks.lua. Results are cached per item and data revision, so a
-- tooltip render costs one table lookup after the first resolve.
local Hints = {}
Addon.Hints = Hints

Hints.CACHE_CAP = 256
Hints.QUEST_LIST_LIMIT = 8

local Model, Collection, Rules, Catalog, Settings

local function Bind()
    Model, Collection, Rules, Catalog, Settings = Addon.Model, Addon.Collection, Addon.Rules, Addon.Catalog, Addon.Settings
end

-- Tooltip wording: the account-level state, plus "(other source)" for the
-- same-appearance case (the product wording of 物品与奖励提示).
local LINE_KEY = {
    uncollected = "HINT.NEW",
    sameAppearanceOwned = "HINT.SAME_APPEARANCE",
    sourceOwned = "HINT.OWNED",
    temporary = "STATE.TEMPORARY",
    notCollectable = "HINT.NOT_COLLECTABLE_NOTE",
    unknown = "STATE.UNKNOWN",
}
-- Core theme color token per state; uncollected stands out, settled states are muted.
local COLOR_TOKEN = {
    uncollected = "accent", sameAppearanceOwned = "text", sourceOwned = "muted",
    temporary = "warning", notCollectable = "muted", unknown = "muted",
}

function Hints:IsActive(key)
    Bind()
    return Addon.initialized == true and Settings ~= nil and Settings:IsEnabled(key)
end

local function Revision()
    return tostring(Addon:GetRevision()) .. ":" .. tostring(Addon.Index and Addon.Index.revision or 0)
end

-- Stable cache key of an item reference: the item string of a link (keeps
-- bonus / modifier IDs, drops the display name and color), or the ID.
function Hints:Key(item)
    if type(item) == "number" then return "id:" .. item end
    if type(item) ~= "string" then return nil end
    return item:match("item:[%-%d:]+") or item
end

local function CurrentCharacter()
    local core = Addon.Core
    local characters = core and core.Characters
    return characters and characters:GetCurrent() or nil
end

-- Character restrictions affect presentation separately from account ownership.
local function CollectRule(details)
    if not Rules.checkCharacterArmor then return end
    local info = details.sourceID and Collection:GetSourceInfo(details.sourceID) or nil
    local facts = { kind = info and info.categoryID and Catalog:GetKind(info.categoryID) or nil }
    if facts.kind == "armorTyped" and details.itemID then
        local class = Collection:GetItemClass(details.itemID)
        facts.armorSubclass = class and class.classID == 4 and class.subclassID or nil
    end
    local character = CurrentCharacter()
    if character then facts.class, facts.level = character.class, character.level end
    return Rules:CanCollect(facts)
end

local function Resolve(item)
    local state, details = Addon.Index:ResolveItem(item)
    details = details or {}
    local result = { state = state, accountState = state, details = details }
    if state == Model.STATE.NO_APPEARANCE then return result end
    local sale = Collection:GetItemSaleFacts(item)
    result.quality, result.bindType, result.sellPrice = sale.quality, sale.bindType, sale.sellPrice
    if Rules.SupportsQuality then
        local eligible = Rules:SupportsQuality(sale.quality)
        if eligible ~= true then
            if eligible == nil and details.itemID then Collection:GetItemDisplay(details.itemID) end
            result.state = eligible == false and Model.STATE.NO_APPEARANCE or Model.STATE.UNKNOWN
            result.accountState, result.skipSources = result.state, true
            return result
        end
    end
    if (state == Model.STATE.UNCOLLECTED or state == Model.STATE.SOURCE_OWNED)
        and CollectRule(details) == false then
        result.restricted = true
        if state == Model.STATE.UNCOLLECTED and sale.bindType == 1 then
            result.state = Model.STATE.NOT_COLLECTABLE
        end
    end
    return result
end

-- { state, details, quality, bindType, sellPrice } for an item link or ID,
-- or nil for an unreadable reference. Cached per data revision.
function Hints:Describe(item)
    Bind()
    local key = self:Key(item)
    if not key then return nil end
    self.cache = self.cache or Addon:NewBoundedSet(self.CACHE_CAP)
    local revision = Revision()
    local cached = self.cache:Get(key)
    if cached and cached.revision == revision then return cached.result end
    local result = Resolve(item)
    -- A cache miss may refresh one appearance (Index revision moves): store
    -- under the revision after the resolve so the next render hits.
    if result.state ~= Model.STATE.UNKNOWN and result.bindType ~= nil then self.cache:Set(key, { revision = Revision(), result = result }) end
    return result
end

function Hints:Invalidate() if self.cache then self.cache:Clear() end end
function Hints:OnSettingsChanged() self:Invalidate() end

-- The appearance would be new to the account under the target binding rules.
function Hints:IsNewAppearance(result)
    Bind()
    return type(result) == "table" and result.state == Model.STATE.UNCOLLECTED
end

-- Selling keeps the appearance: already permanently collected, or a Forever
-- grey / white item (unlocked on loot, T2). Items without a sell price are
-- never marked.
function Hints:IsSafeToSell(result, state)
    Bind()
    if type(result) ~= "table" or result.state == Model.STATE.NO_APPEARANCE then return false end
    if result.sellPrice == 0 then return false end
    state = state or result.state
    if Rules:IsSafeToSell(state) then return true end
    return state ~= Model.STATE.UNKNOWN and state ~= Model.STATE.TEMPORARY
        and Rules:UnlocksOnLoot(result.quality) == true
end

local function Color(token)
    local theme = Addon.Core and Addon.Core.UITheme
    local color = theme and theme.Colors and theme.Colors[token]
    if type(color) ~= "table" then return 1, 1, 1 end
    return color[1], color[2], color[3]
end

-- Collection notifications can precede the index refresh;
-- use the same native flags for the headline and progress, never the row limit.
local function SourceSummary(result, badge)
    if result.skipSources then return end
    local details = result.details
    if not details or not details.visualID or not details.sourceID then return end
    local now, revision, limit = Collection:Now(), Revision(), Settings:SourceLimit()
    local cached = result.sources
    if cached and now and (badge or cached.at == now) and cached.revision == revision and cached.limit == limit then
        return cached
    end
    result.sources = nil
    local current = details.sourceID
    local ids = Collection:GetAppearanceSourceIDs(details.visualID)
    local summary = { at = now, revision = revision, limit = limit, owned = 0, unknown = 0, rows = {} }
    local visual, found = Model.VISUAL.NONE, false
    local currentOwned = Collection:HasSource(current)
    local source = Collection:ClassifySource(current, currentOwned)
    local function Row(id, state)
        local owned
        if state == Model.SOURCE.PERMANENT then owned = true
        elseif state == Model.SOURCE.NONE then owned = false end
        return { id = id, owned = owned, temporary = state == Model.SOURCE.CONDITIONAL }
    end
    if limit > 0 then summary.rows[1] = Row(current, source) end
    for _, id in ipairs(ids or {}) do
        local state = source
        if id == current then
            found = true
        else
            state = Collection:ClassifySource(id, Collection:HasSource(id))
            if #summary.rows < limit then summary.rows[#summary.rows + 1] = Row(id, state) end
            if state == Model.SOURCE.PERMANENT then visual = Model.VISUAL.OWNED
            elseif not state and visual ~= Model.VISUAL.OWNED then visual = Model.VISUAL.UNKNOWN end
        end
        if state == Model.SOURCE.PERMANENT then summary.owned = summary.owned + 1
        elseif not state then summary.unknown = summary.unknown + 1 end
    end
    if not found then visual = Model.VISUAL.UNKNOWN end
    summary.total = found and #ids or 0
    summary.state = Model:Resolve({ hasAppearance = true, source = source, visual = visual })
    summary.accountState = summary.state
    if summary.state == Model.STATE.UNCOLLECTED and result.bindType == 1 and CollectRule(details) == false then
        summary.state = Model.STATE.NOT_COLLECTABLE
    end
    if found and summary.unknown == 0 and summary.state ~= Model.STATE.UNKNOWN then result.sources = summary end
    return summary
end

-- Keep partial and complete apart even when the tooltip shows zero rows.
function Hints:BadgeState(result, account)
    local state = account and result.accountState or result.state
    if state == Model.STATE.UNKNOWN or state == Model.STATE.NO_APPEARANCE then return state end
    local summary = SourceSummary(result, true)
    if not summary or summary.total == 0 then return Model.STATE.UNKNOWN end
    state = account and summary.accountState or summary.state
    if state == Model.STATE.SOURCE_OWNED then
        if summary.unknown > 0 then return Model.STATE.UNKNOWN end
        return state, summary.owned < summary.total
    end
    return state
end

local function LocalName(name)
    return name and not name:lower():match("^%s*art template ") and name:find("[\228-\233][\128-\191][\128-\191]")
end

-- Only presentation changes: keep the native source and item IDs intact.
local function SourceName(row, currentItem)
    if row.name then return row.name end
    local info = Collection:GetSourceInfo(row.id, true)
    local itemID = info and info.itemID or currentItem
    local source = info and info.name
    local zh = Addon.Core.Locale:GetLanguage() == "zh"
    local display
    if itemID and (not source or (zh and not LocalName(source)) or not info.quality) then
        display = Collection:GetItemDisplay(itemID)
    end
    row.quality = (info and info.quality) or (display and display.quality)
    local item = display and display.name
    local name = source or item
    if zh and not LocalName(name) then
        local template = (source or ""):lower():match("^%s*art template (.+)")
            or (item or ""):lower():match("^%s*art template (.+)")
        if LocalName(item) then name = item
        elseif template and template:match("%f[%a]chest%f[%A]") then name = Addon:T("HINT.TEMPLATE_CHEST")
        elseif template and template:match("%f[%a]belt%f[%A]") then name = Addon:T("HINT.TEMPLATE_BELT")
        else name = nil end
    end
    name = name or (itemID and Addon:T("HINT.ITEM_ID", itemID)) or Addon:T("HINT.SOURCE_ID", row.id)
    if display and not item and not display.failed then return name, itemID end
    row.name = name
    return name
end

local function AppendSources(lines, result, summary)
    if not summary or summary.total < 2 then return end
    local key = summary.unknown > 0 and "HINT.INCOMPLETE" or "HINT.SOURCES"
    local progress = Addon:T(key, summary.owned, summary.total, summary.unknown)
    local extra = summary.total - #summary.rows
    if summary.limit > 0 and extra > 0 then progress = progress .. Addon:T("HINT.MORE", extra) end
    lines[1].text = lines[1].text .. "    " .. progress
    local names, counts = {}, {}
    for index, row in ipairs(summary.rows) do
        local name, pending = SourceName(row, index == 1 and result.details.itemID)
        names[index] = { name = name, pending = pending }
        counts[name] = (counts[name] or 0) + 1
    end
    for index, row in ipairs(summary.rows) do
        local name = names[index].name
        if counts[name] > 1 then name = name .. " · #" .. row.id end
        if index == 1 then name = Addon:T("HINT.CURRENT", name) end
        local icon = row.owned and Addon.ItemHooks.OWNED_ICON or Addon.ItemHooks.BADGE_ICON
        local right = row.temporary and Addon:T("STATE.TEMPORARY") or row.owned == nil and Addon:T("STATE.UNKNOWN") or ("|A:" .. icon .. ":14:14|a")
        local r, g, b = Collection:GetQualityColor(row.quality)
        if not r then r, g, b = Color("text") end
        lines[#lines + 1] = { text = name, right = right, r = r, g = g, b = b, wrap = true,
            pending = names[index].pending, sourceIndex = index }
    end
end

-- Recompute duplicate suffixes across the visible rows, never rescan ownership.
function Hints:RefreshSourceLines(mark, items)
    for _, line in pairs(mark.labels) do
        if line.pending and items[line.pending] then
            local lines = { { text = "" } }
            AppendSources(lines, mark.result, mark.summary)
            return lines
        end
    end
end

-- Tooltip lines for a result: { { text, r, g, b, wrap }, ... }.
-- context.bag (carried bag item) adds the sell line when enabled.
function Hints:TooltipLines(result, options)
    Bind()
    options = options or {}
    local lines = {}
    if type(result) ~= "table" or result.state == Model.STATE.NO_APPEARANCE then return lines end
    local summary = options.summary or (options.main ~= false and SourceSummary(result))
    local state = summary and summary.state or result.state
    if options.main ~= false then
        local r, g, b = Color(COLOR_TOKEN[state] or "muted")
        lines[#lines + 1] = { text = Addon:T("HINT.LINE", Addon:T(LINE_KEY[state] or "STATE.UNKNOWN")), r = r, g = g, b = b }
        local mr, mg, mb = Color("muted")
        if state == Model.STATE.TEMPORARY then
            lines[#lines + 1] = { text = Addon:T("STATE.TEMPORARY_NOTE"), r = mr, g = mg, b = mb, wrap = true }
        elseif state == Model.STATE.UNCOLLECTED then
            local noteKey = Rules:LearnNoteKey(result.bindType, result.restricted)
            if noteKey then lines[#lines + 1] = { text = Addon:T(noteKey), r = mr, g = mg, b = mb, wrap = true } end
        end
        AppendSources(lines, result, summary)
    end
    if options.sell and self:IsSafeToSell(result, state) then
        local r, g, b = Color("accent")
        lines[#lines + 1] = { text = Addon:T("HINT.SAFE_TO_SELL"), r = r, g = g, b = b }
    end
    return lines
end

-- Per-tooltip render marks: { key, main, sell }. Cleared by ItemHooks on
-- OnTooltipCleared / OnHide, so each render gets each line exactly once even
-- when several hook paths (data post-call, OnTooltipSetItem, SetBagItem)
-- report the same item.
Hints.marks = setmetatable({}, { __mode = "k" })

function Hints:ClearMark(tooltip) if tooltip then self.marks[tooltip] = nil end end

-- Adds the hint lines for item to tooltip. context = { bag = bagID } for a
-- carried bag slot. Returns the number of lines added.
function Hints:ApplyTooltip(tooltip, item, context)
    if type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" then return 0 end
    local wantMain, wantSell = self:IsActive("tooltip"), context and context.bag ~= nil and self:IsActive("sellHint")
    if not wantMain and not wantSell then return 0 end
    local key = self:Key(item)
    if not key then return 0 end
    local mark = self.marks[tooltip]
    if not mark or mark.key ~= key then
        mark = { key = key }
        self.marks[tooltip] = mark
    end
    local main = wantMain and not mark.main
    local sell = wantSell and not mark.sell and Collection:IsCarriedBag(context.bag)
    if not main and not sell then return 0 end
    local result = self:Describe(item)
    if not result then return 0 end
    if main then
        mark.main = true
        mark.summary = SourceSummary(result)
    end
    if sell then mark.sell = true end
    local lines = self:TooltipLines(result, { main = main, sell = sell, summary = mark.summary })
    for _, line in ipairs(lines) do
        local double = line.right and type(tooltip.AddDoubleLine) == "function"
        if double then
            tooltip:AddDoubleLine(line.text, line.right, line.r, line.g, line.b, 1, 1, 1)
        else
            if line.right then line.text = line.text .. "  " .. line.right end
            tooltip:AddLine(line.text, line.r, line.g, line.b, line.wrap == true)
        end
        if line.sourceIndex and tooltip.NumLines and tooltip.GetName then
            local name = tooltip:GetName()
            if name then
                mark.labels = mark.labels or {}
                mark.result, mark.double = result, double
                mark.labels[name .. "TextLeft" .. tooltip:NumLines()] = line
            end
        end
    end
    return #lines
end

-- Quest reward summary. links = { rewards = { link|false, … }, choices = { … } }.
-- Fixed rewards always unlock; choices unlock all together where the target
-- rule says so (Forever T3, Retail official), otherwise only the chosen one
-- (Mists: at most one new appearance from the choices). Appearances are
-- counted once even when two rewards share them.
-- Returns { count, entries = { { link, choice, state } }, unknown, choicesAllUnlock, choiceNew }.
function Hints:SummarizeQuest(links)
    Bind()
    local summary = { count = 0, entries = {}, unknown = 0, choicesAllUnlock = Rules:QuestChoicesAllUnlock() == true,
        choiceNew = 0 }
    if type(links) ~= "table" then return summary end
    local seen, choiceVisuals = {}, {}
    local function Visit(list, choice)
        for _, link in ipairs(list or {}) do
            local result = link and self:Describe(link) or nil
            if not result or result.state == Model.STATE.UNKNOWN then
                summary.unknown = summary.unknown + 1
            elseif self:IsNewAppearance(result) then
                local visualID = result.details and result.details.visualID or link
                if not seen[visualID] then
                    seen[visualID] = true
                    summary.entries[#summary.entries + 1] = { link = link, choice = choice, state = result.state }
                    if choice then choiceVisuals[#choiceVisuals + 1] = visualID
                    else summary.count = summary.count + 1 end
                end
            end
        end
    end
    Visit(links.rewards, false)
    Visit(links.choices, true)
    summary.choiceNew = #choiceVisuals
    if summary.choicesAllUnlock then summary.count = summary.count + #choiceVisuals
    elseif #choiceVisuals > 0 then summary.count = summary.count + 1 end
    return summary
end

-- Text lines of a summary for the quest panel: title, items, notes.
function Hints:QuestLines(summary)
    local lines = {}
    if type(summary) ~= "table" or (summary.count == 0 and summary.unknown == 0) then return lines end
    lines[#lines + 1] = { kind = "title", text = Addon:T("QUEST.SUMMARY", summary.count) }
    for index, entry in ipairs(summary.entries) do
        if index > self.QUEST_LIST_LIMIT then
            lines[#lines + 1] = { kind = "more", text = Addon:T("QUEST.MORE", #summary.entries - self.QUEST_LIST_LIMIT) }
            break
        end
        lines[#lines + 1] = { kind = "item", text = entry.choice and Addon:T("QUEST.CHOICE_ITEM", entry.link) or entry.link }
    end
    if not summary.choicesAllUnlock and summary.choiceNew > 0 then
        lines[#lines + 1] = { kind = "note", text = Addon:T("QUEST.CHOSEN_ONLY") }
    end
    if summary.unknown > 0 then lines[#lines + 1] = { kind = "note", text = Addon:T("QUEST.UNKNOWN", summary.unknown) } end
    return lines
end
