-- Suggested routes (redo plan §2.3, decision §11): for each need, an ordered
-- list of steps built on demand from the opportunities sources return with
-- that needID. Sources supply the segments ("who has", "who can craft",
-- "where to buy"); TaskHub only orders and links them. Nothing here is
-- persisted or cached across calls: every call recomputes from the current
-- opportunity set, so a finished step simply stops being returned and the
-- route starts from the next one. No stock is reserved between needs; when
-- two active needs reference the same item, the step is marked as shared
-- ("与需求 X 共用") and the player decides.
--
-- Ordering inside a route:
--   1. kind: buy -> learn -> craft -> collect -> send (do, info after);
--   2. the source-provided `step` number (lower first; missing last);
--   3. providerID, then opportunity id (stable).
local Addon = _G.YiboTaskHub
local Routes = {
    KIND_ORDER = { buy = 1, learn = 2, craft = 3, collect = 4, send = 5, ["do"] = 6, info = 7 },
}
Addon.Routes = Routes

local function T(...) return Addon:T(...) end

local function Rank(kind) return Routes.KIND_ORDER[kind] or 8 end

local function StepBefore(a, b)
    local ka, kb = Rank(a.kind), Rank(b.kind)
    if ka ~= kb then return ka < kb end
    if a.step ~= b.step then
        if a.step == nil then return false end
        if b.step == nil then return true end
        return a.step < b.step
    end
    if a.providerID ~= b.providerID then return a.providerID < b.providerID end
    return a.id < b.id
end
Routes.StepBefore = StepBefore

-- Items a need references: its own item target and the items its steps move.
local function NeedItems(need, steps)
    local items = {}
    local intent = need.intent or {}
    if intent.targetType == "item" and type(intent.objectID) == "number" then items[intent.objectID] = true end
    local conditions = type(intent.conditions) == "table" and intent.conditions or {}
    if type(conditions.outputItemID) == "number" then items[conditions.outputItemID] = true end
    for _, step in ipairs(steps or {}) do
        for _, itemID in ipairs(step.items or {}) do items[itemID] = true end
    end
    return items
end

local function ActiveNeeds()
    local list = {}
    for _, need in ipairs(Addon.Needs:List({ state = "active" })) do list[#list + 1] = need end
    return list
end

-- BuildAll() -> { [needID] = route } for every active need.
-- route = { needID, title, steps = { step }, shared = { [itemID] = { needIDs } } }
-- step  = { index, id, kind, title, providerID, who, forWhom, where, step?,
--           items, here (scope == "here"), shared = { { needID, title, itemID } } }
function Routes:BuildAll(byNeed)
    byNeed = byNeed or (Addon.Opportunities and Addon.Opportunities:ListByNeed()) or {}
    local needs, routes, users = ActiveNeeds(), {}, {}
    for _, need in ipairs(needs) do
        local steps = {}
        for _, opportunity in ipairs(byNeed[need.id] or {}) do
            steps[#steps + 1] = { id = opportunity.id, kind = opportunity.kind, title = opportunity.title,
                providerID = opportunity.providerID, who = opportunity.who or {}, forWhom = opportunity.forWhom or {},
                where = opportunity.where, step = opportunity.step, items = opportunity.items or {},
                here = opportunity.scope == "here", priority = opportunity.priority, shared = {} }
        end
        table.sort(steps, StepBefore)
        for index, step in ipairs(steps) do step.index = index end
        local route = { needID = need.id, title = need.title, steps = steps, shared = {} }
        routes[need.id] = route
        for itemID in pairs(NeedItems(need, steps)) do
            users[itemID] = users[itemID] or {}
            table.insert(users[itemID], need)
        end
    end
    -- Shared materials: any item referenced by two or more active needs.
    for itemID, list in pairs(users) do
        if #list > 1 then
            for _, need in ipairs(list) do
                local route, others = routes[need.id], {}
                for _, other in ipairs(list) do if other.id ~= need.id then others[#others + 1] = other.id end end
                route.shared[itemID] = others
                for _, step in ipairs(route.steps) do
                    for _, stepItem in ipairs(step.items) do
                        if stepItem == itemID then
                            for _, other in ipairs(list) do
                                if other.id ~= need.id then step.shared[#step.shared + 1] = { needID = other.id, title = other.title, itemID = itemID } end
                            end
                        end
                    end
                end
            end
        end
    end
    return routes
end

-- Build(needID) -> route or nil (inactive / unknown need).
function Routes:Build(needID, byNeed)
    return self:BuildAll(byNeed)[needID]
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
local function Names(ids)
    if Addon.HubFeed then return Addon.HubFeed.Names(ids) end
    return table.concat(ids or {}, ", ")
end

-- "1. 闪光 可做：制作 3 个 · 暴风城（与需求「X」共用）"
function Routes:StepText(step)
    local verb = (step.kind == "send" or step.kind == "collect") and "PANEL.WHO_HAS" or "PANEL.WHO_CAN"
    local who = #step.who > 0 and Names(step.who) or T("HUB.SECTION.here")
    local text = T("ROUTE.STEP", step.index, T(verb, who, step.title))
    if step.where and step.where.label then text = text .. " · " .. step.where.label end
    local seen, titles = {}, {}
    for _, shared in ipairs(step.shared or {}) do
        if not seen[shared.needID] then seen[shared.needID] = true; titles[#titles + 1] = shared.title end
    end
    if #titles > 0 then text = text .. " " .. T("ROUTE.SHARED", table.concat(titles, T("HUB.NAME_SEPARATOR"))) end
    return text
end

-- Detail lines for a hub row of an opportunity serving a need: the whole
-- route in order, the row's own step marked, at most `limit` lines.
function Routes:DetailLines(route, currentOpportunityID, limit)
    local lines = {}
    if not route or #route.steps == 0 then return lines end
    lines[1] = T("ROUTE.TITLE", #route.steps)
    for _, step in ipairs(route.steps) do
        if limit and #lines >= limit then break end
        local text = self:StepText(step)
        if step.id == currentOpportunityID then text = T("ROUTE.CURRENT", text) end
        lines[#lines + 1] = text
    end
    return lines
end
