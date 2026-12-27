local owner, A = ...
local T = A.Text
A.modes = { "once", "daily", "weekly", "fixed", "after" }
A.presets = {
    { "mail", "daily", 133469 }, { "train", "once", 134400 },
    { "dungeon", "weekly", 132341 }, { "supplies", "after", 134829 },
}
A.recipes = { 17187, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 18560 }
local stamp = "%Y-%m-%d %H:%M"
function A.Draft(index)
    local p = A.presets[index]
    local id = A.core.Characters:GetCurrentID()
    local selected = {}
    if type(id) == "string" and id ~= "" then selected[id] = true end
    return { preset = p and p[1], name = p and T(p[1]) or "", note = "", icon = p and p[3] or 134400,
        mode = p and p[2] or "once", anchor = date("%Y-%m-%d 00:00"), minutes = 1440,
        level = 1, profession = 0, remind = true, limited = true, selected = selected, done = {} }
end
function A.Title(plan)
    if plan.name ~= "" then return plan.name end
    return T(plan.preset)
end
local function Integer(value, min, max)
    local n = tonumber(value)
    if n and n >= min and n <= max and n == math.floor(n) then return n end
end
local function Anchor(value)
    local y, m, d, h, minute = value:match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$")
    if not y or tonumber(y) < 2000 or tonumber(y) > 2037 then return end
    local ok, at = pcall(time, { year = tonumber(y), month = tonumber(m), day = tonumber(d),
        hour = tonumber(h), min = tonumber(minute), sec = 0 })
    if ok and at and date(stamp, at) == value then return at end
end
function A.EligibleCount(plan, roster)
    local count = 0
    local level = Integer(plan.level, 1, 255)
    if not level then return 0 end
    local criteria = { level = level, profession = plan.profession, limited = plan.limited, selected = plan.selected }
    for _, c in ipairs(roster) do
        if A.Eligible(criteria, c) then count = count + 1 end
    end
    return count
end
function A.Save(plan, index, roster)
    local name = plan.name:gsub("^%s+", ""):gsub("%s+$", "")
    if name:gsub("　", ""):match("^%s*$") then return false, "name", "required" end
    if name:find("|") then return false, "name", "badName" end
    if plan.note:find("|") then return false, "note", "badNote" end
    local level, profession = Integer(plan.level, 1, 255), Integer(plan.profession, 0, 2147483647)
    local icon, minutes = Integer(plan.icon, 1, 2147483647), Integer(plan.minutes, 1, 5256000)
    local fixed = plan.mode ~= "once" and plan.mode ~= "after"
    local at = fixed and Anchor(plan.anchor) or nil
    if not icon then return false, "icon", "badIcon" end
    if not level then return false, "level", "badLevel" end
    if not profession then return false, "profession", "badProfession" end
    if (plan.mode == "fixed" or plan.mode == "after") and not minutes then return false, "minutes", "badMinutes" end
    if fixed and not at then return false, "anchor", "badAnchor" end
    if plan.limited and not next(plan.selected) then return false, "selected", "badSelection" end
    -- Keep untouched preset titles language-neutral in schema 1.
    local previous = index and A.db.plans[index]
    local unchangedCustom = previous and previous.name ~= "" and previous.name == name
    plan.name = plan.preset and not unchangedCustom and name == T(plan.preset) and "" or name
    plan.level, plan.profession, plan.icon, plan.minutes = level, profession, icon, minutes or 1440
    plan.at = at
    if not index and roster and A.EligibleCount(plan, roster) == 0 then
        return false, "selected", "noneEligible"
    end
    if not index then
        A.db.serial = A.db.serial + 1
        plan.id, index = A.db.serial, #A.db.plans + 1
    end
    A.db.plans[index] = plan
    A.Changed()
    return true
end
function A.HasProfession(id, skill)
    local profile = A.core.DataDomains:Get(id, "professions")
    if profile and profile.state == "known" then
        for _, row in ipairs(profile.data.professions or {}) do if row.id == skill then return true end end
    end
    return false
end
function A.Eligible(plan, c)
    return (not plan.limited or plan.selected[c.id] == true) and (c.level or 0) >= plan.level
        and (plan.profession == 0 or A.HasProfession(c.id, plan.profession))
end
-- Fixed cycles extend in both directions from the player's phase reference.
function A.NextBoundary(plan, reference)
    if plan.mode == "once" or not reference then return end
    local period = plan.mode == "daily" and 86400 or plan.mode == "weekly" and 604800 or plan.minutes * 60
    if plan.mode == "after" then return reference + period end
    return reference + period - (reference - plan.at) % period
end
function A.State(plan, c, now)
    if not A.Eligible(plan, c) then return nil end
    local key = plan.shared and "account" or c.id
    local last = plan.done[key]
    if plan.mode == "once" then return last ~= nil, nil, key end
    local expiry = A.NextBoundary(plan, last)
    local done = expiry ~= nil and last <= now and now < expiry
    if plan.mode == "after" then return done, expiry, key end
    return done, A.NextBoundary(plan, now), key
end
function A.Toggle(plan, c)
    local now = time()
    local done, _, key = A.State(plan, c, now)
    if not key then return end
    if done then plan.done[key] = nil else plan.done[key] = now end
    A.Changed()
end
function A.CharacterData(id, remove, dest)
    local found = false
    local function Visit(map)
        if map[id] == nil then return end
        found = true
        if not remove then return end
        if dest and dest ~= id then
            if type(map[id]) == "table" then
                map[dest] = map[dest] or {}
                for k, v in pairs(map[id]) do
                    if not map[dest][k] or map[dest][k].seen < v.seen then map[dest][k] = v end
                end
            elseif not map[dest] or (type(map[id]) == "number" and map[id] > map[dest]) then map[dest] = map[id] end
        end
        map[id] = nil
    end
    Visit(A.db.samples)
    for _, p in ipairs(A.db.plans) do Visit(p.selected); Visit(p.done) end
    if remove and found then A.Changed() end
    return found
end

-- Stage a complete read; never commit from a foreign or changing source.
local function Sample(api, id)
    local function Context()
        if not ProfessionsFrame or not ProfessionsFrame:IsShown() or api.IsTradeSkillReady() ~= true then return end
        if api.IsTradeSkillLinked() ~= false or api.IsTradeSkillGuild() ~= false
            or api.IsTradeSkillGuildMember() ~= false or api.IsNPCCrafting() ~= false then return end
        local base = api.GetBaseProfessionInfo()
        local skill = base.parentProfessionID or base.professionID
        if base.sourceCounter and A.HasProfession(id, skill) then return skill, base.sourceCounter end
    end
    local skill, source = Context()
    if not skill then return end
    local rows, now = {}, time()
    for _, recipe in ipairs(A.recipes) do
        local info = api.GetRecipeInfo(recipe)
        if info and info.learned == true and not info.isDummyRecipe and info.recipeID == recipe then
            local prof = api.GetProfessionInfoByRecipeID(recipe)
            if prof and (prof.parentProfessionID or prof.professionID) == skill then
                local seconds = api.GetRecipeCooldown(recipe)
                local positive = type(seconds) == "number" and seconds > 0 and seconds < 31536000
                rows[recipe] = { seen = now, name = info.name, untilAt = positive and now + seconds or nil }
            end
        end
    end
    local final, counter = Context()
    if skill == final and counter == source and next(rows) then return rows end
end
function A.Scan()
    local id = A.core.Characters:GetCurrentID()
    if not id or not A.open then return end
    local ok, rows = pcall(Sample, C_TradeSkillUI, id)
    if not ok or not rows or id ~= A.core.Characters:GetCurrentID() then return end
    local samples = A.db.samples[id] or {}
    for recipe, row in pairs(rows) do samples[recipe] = row end
    A.db.samples[id] = samples
    A.core.AccountView:NotifyPageChanged("todo")
end

A.interest = owner .. ":plans"
local provider = owner .. ":opportunities"
function A.Evaluate(request)
    local result = { opportunities = {}, complete = true }
    local enabled
    for _, interest in ipairs(request.interests or {}) do if interest.id == A.interest then enabled = true end end
    if not enabled or A.db.alerts == false then return result end
    local roster = A.core.AccountView:GetVisibleCharacters({ identityOnly = true })
    local filter = A.core.LevelFilter:Compile(A.db.levelExpr)
    local current = request.context and request.context.characterID or A.core.Characters:GetCurrentID()
    local now = time()
    local shared = {}
    for pass = 1, 2 do
        for _, c in ipairs(roster) do
            if (c.id == current) == (pass == 1) and filter:Matches(c.level) then
                for _, p in ipairs(A.db.plans) do
                    if p.remind and not shared[p.id] and A.State(p, c, now) == false then
                        shared[p.id] = p.shared
                        local key = "plan:" .. p.id
                        table.insert(result.opportunities, { id = provider .. ":" .. key .. ":" .. c.id, baseKey = key,
                            title = A.Title(p), interestID = A.interest, priority = pass + 1, kind = "do",
                            scope = "character", who = { c.id }, forWhom = { c.id }, actions = { "openSource" },
                            detail = { T(p.mode), p.note ~= "" and p.note or nil } })
                    end
                end
            end
        end
    end
    return result
end
function A.Provider()
    return { kind = "provider", name = "action.opportunities", providerID = provider,
        version = { major = 1, minor = 0 }, methods = {
            GetInterestTypes = function() return { types = { { id = A.interest, title = T("interest"),
                description = T("description"), defaultEnabled = true, priority = 2 } } } end,
            GetTriggers = function() return { triggers = { "login", "reset" } } end,
            Evaluate = A.Evaluate,
            Activate = function(request)
                if request.action and request.action ~= "openSource" then return nil, "unsupported-action" end
                for _, row in ipairs(A.Evaluate({ interests = { { id = A.interest } } }).opportunities) do
                    if row.id == request.opportunityID then
                        A.focus = { id = tonumber(row.baseKey:match("%d+")), character = row.who[1] }
                        if A.core.AccountView:Toggle("todo") == false then A.focus = nil; return nil, "unavailable" end
                        return { opened = true }
                    end
                end
                return nil, "not-found"
            end,
        } }
end
