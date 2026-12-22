local _, Addon = ...
-- Page view models. Pure functions over Addon.account, Core characters and the
-- per-character snapshots; no frames, so the replay can assert every state.
local View = {}
Addon.View = View
local function T(...) return Addon.Text(...) end

-- 挑战·全部 lists at most this many pending challenges per category (closest
-- first) and ends the group with a "另有 N 项" row that opens the category.
-- Listing every pending challenge would repeat the category pages as one
-- ~70-row scroll; searching lifts the cap.
View.OVERVIEW_LIMIT = 5
-- Official per-character spend cap. The client read (GetMaxAvailableTraitCurrency)
-- takes precedence whenever it is available.
View.CHARACTER_CAP_RULE = 16
View.subTabs = { "all", "class", "profession", "adventure", "dungeon", "raid", "pvp" }
-- Challenge kinds whose per-character progress comes from the character's own data.
local comparable = { class = true, profession = true }

-- Render context: one per page / hover refresh. The clock, each character's
-- Core profession profile (a deep copy per DataDomains:Get), the reward model
-- and the category counts are read once and shared by every builder of that
-- refresh. Outside a refresh nothing is cached.
function View.Render(account, fn, ...)
    local outer = View.render
    View.render = { account = account, now = GetServerTime and GetServerTime() or time(), skills = {} }
    local results = { pcall(fn, ...) }
    View.render = outer
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2, table.maxn(results))
end

local function Cached(key, account, build)
    local render = View.render
    if not (render and render.account == account) then return build() end
    if render[key] == nil then render[key] = build() end
    return render[key]
end

function View.Now()
    if View.render then return View.render.now end
    return GetServerTime and GetServerTime() or time()
end

function View.FormatTime(timestamp, now)
    if not timestamp then return nil end
    now = now or View.Now()
    local day, clock = date("*t", timestamp), date("%H:%M", timestamp)
    local today, yesterday = date("*t", now), date("*t", now - 86400)
    if day.year == today.year and day.yday == today.yday then return T("today", clock) end
    if day.year == yesterday.year and day.yday == yesterday.yday then return T("yesterday", clock) end
    return date("%m-%d %H:%M", timestamp)
end

-- Core `character-display-name:1`: always a non-empty label, also for
-- realmless Forever records (build 71139+) and partial snapshots.
function View.Name(character)
    return Addon.core.Characters:DisplayName(character, { nameMode = "short" })
end

function View.ClassName(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[class] or class or ""
end

local function Cell(state, text, extra)
    local cell = extra or {}
    cell.state, cell.text = state, text or T("state_" .. state)
    return cell
end
View.Cell = Cell

function View.AccountCell(challenge)
    return Cell(challenge.completed and "earned" or "pending")
end

function View.Query(text)
    return ((text or ""):match("^%s*(.-)%s*$") or ""):lower()
end

local function Has(text, query)
    return type(text) == "string" and text:lower():find(query, 1, true) ~= nil
end

function View.MatchRegion(region, query)
    return query == "" or Has(region.name, query) or Has(region.parentName, query)
end

function View.MatchChallenge(challenge, query)
    if query == "" or Has(challenge.title, query) or Has(challenge.description, query) then return true end
    for _, region in ipairs(challenge.regions or {}) do
        if View.MatchRegion(region, query) then return true end
    end
    for _, criterion in ipairs(challenge.criteria) do
        if Has(criterion.name, query) then return true end
    end
    return false
end

-- `unknown` places (no reading in this character's snapshot) count as
-- remaining and are named in the summary; they are never listed as missing.
local function ExplorationCell(done, total, missing, _, _, unknown)
    if done == nil then return Cell("unscanned") end
    local complete = done >= total
    return Cell(complete and "done" or "progress", T("progress", done, total),
        { ratio = complete and 1 or done / total, remaining = total - done, unit = "places",
            missing = missing, done = done, total = total, unknown = unknown or 0 })
end

function View.ExplorationSummary(cell)
    if cell.remaining > 0 then
        if (cell.unknown or 0) > 0 then
            return T("explorationRemainingUnknown", cell.done, cell.total, cell.remaining, cell.unknown)
        end
        return T("explorationRemaining", cell.done, cell.total, cell.remaining)
    end
    return T("explorationComplete", cell.done, cell.total)
end

function View.ExplorationDate(completedOn)
    if completedOn then return T("explorationDate", completedOn.year, completedOn.month, completedOn.day) end
end

-- One character's own progress on one challenge. Kinds whose attribution has
-- not been verified in the client return "unconfirmed", never a guess.
function View.ChallengeCell(challenge, character)
    if challenge.group == "raid" then return Cell("unconfirmed") end
    local rule = Addon.ClassRule(challenge.id)
    if not (comparable[challenge.group] or rule or challenge.areas) then return Cell("unconfirmed") end
    local snapshot = Addon.CharacterSnapshot(character.id)
    local class = character.class or (snapshot and snapshot.class)
    -- Another class's milestone is not applicable: leave the cell empty
    -- instead of filling most of the row with dashes.
    if rule and class and class ~= rule.class then return Cell("na", "") end
    local current, goal, missing, timestamp, state, unknown = Addon.CharacterProgress(challenge, character.id)
    if challenge.areas then return ExplorationCell(current, goal, missing, nil, nil, unknown) end
    if state == "unlearned" then return Cell("unlearned") end
    if not current then return Cell("unscanned") end
    local unit = rule and "level" or "skill"
    if current >= goal then return Cell("done", nil, { ratio = 1, at = timestamp }) end
    local extra = { ratio = current / goal, remaining = goal - current, unit = unit, at = timestamp }
    return Cell("progress", T("progress", current, goal), extra)
end

-- Flags the most advanced unfinished cells of one comparable row.
function View.MarkNearest(cells)
    local best
    for _, cell in pairs(cells) do
        if cell.state == "progress" then best = math.max(best or cell.ratio, cell.ratio) end
    end
    if not best then return end
    for _, cell in pairs(cells) do
        if cell.state == "progress" and cell.ratio == best then cell.nearest = true end
    end
    return best
end

function View.CategoryCounts(account)
    return Cached("counts", account, function() return View.CountCategories(account) end)
end

function View.CountCategories(account)
    local counts = { all = { earned = 0, total = 0, pending = 0 } }
    for _, group in ipairs(Addon.challengeGroups) do counts[group] = { earned = 0, total = 0, pending = 0 } end
    for _, challenge in ipairs(account.challenges) do
        for _, key in ipairs({ "all", challenge.group }) do
            local entry = counts[key]
            entry.total = entry.total + challenge.points
            if challenge.completed then entry.earned = entry.earned + challenge.points
            else entry.pending = entry.pending + 1 end
        end
    end
    return counts
end

function View.SubTabList(account)
    local list = {}
    for _, key in ipairs(View.subTabs) do list[#list + 1] = key end
    if View.CategoryCounts(account).other.total > 0 then list[#list + 1] = "other" end
    return list
end

local function HasCharacterProgress(challenge)
    return comparable[challenge.group] or Addon.ClassRule(challenge.id) ~= nil or challenge.areas ~= nil
end

-- A category's icon is the native icon of its first challenge in catalog
-- order, so the 全部 bands use the game's own art without a local table.
function View.GroupIcon(account, group)
    for _, challenge in ipairs(account.challenges) do
        if challenge.group == group and challenge.icon then return challenge.icon end
    end
end

-- Challenge label. Pending rows are the default view, so the account state is
-- not a column; in 全部 mode an earned challenge carries a text suffix.
function View.ChallengeLabel(challenge)
    return challenge.completed and T("earnedSuffix", challenge.title) or challenge.title
end

local function ChallengeRow(challenge, characters)
    local row = { kind = "row", label = View.ChallengeLabel(challenge), challenge = challenge, earned = challenge.completed,
        icon = challenge.icon }
    if HasCharacterProgress(challenge) then
        row.cells = {}
        for _, character in ipairs(characters) do row.cells[character.id] = View.ChallengeCell(challenge, character) end
        row.best = View.MarkNearest(row.cells)
    else
        -- No per-character attribution: one merged cell states what the
        -- account reading does show (criteria count) or why nothing is shown.
        local merged = View.ChallengeCell(challenge, characters[1] or {})
        local total, done = #challenge.criteria, 0
        for _, criterion in ipairs(challenge.criteria) do if criterion.done then done = done + 1 end end
        if merged.state == "unconfirmed" and total > 1 then
            merged = Cell("conditionOpen", T("accountCriteria", done, total))
        end
        row.merged = merged
    end
    return row
end

-- 挑战·全部: pending challenges grouped by category, the most advanced first.
-- Each category header and its "另有 N 项" row open that category.
function View.Overview(account, characters, state)
    local rows, hidden = {}, 0
    local limit = state.query == "" and View.OVERVIEW_LIMIT or math.huge
    for _, group in ipairs(Addon.challengeGroups) do
        local items, pending = {}, 0
        for index, challenge in ipairs(account.challenges) do
            if challenge.group == group then
                if not challenge.completed then pending = pending + 1 end
                if (state.showAll or not challenge.completed) and View.MatchChallenge(challenge, state.query) then
                    local row = ChallengeRow(challenge, characters)
                    row.order = index
                    items[#items + 1] = row
                end
            end
        end
        if #items > 0 then
            rows[#rows + 1] = { kind = "band", link = group, icon = View.GroupIcon(account, group),
                text = T("bandPending", T(group), pending) }
            table.sort(items, function(a, b)
                if a.challenge.completed ~= b.challenge.completed then return not a.challenge.completed end
                if (a.best or -1) ~= (b.best or -1) then return (a.best or -1) > (b.best or -1) end
                return a.order < b.order
            end)
            local more = 0
            for index, row in ipairs(items) do
                if index <= limit then rows[#rows + 1] = row else more = more + 1 end
            end
            if more > 0 then
                hidden = hidden + more
                rows[#rows + 1] = { kind = "more", link = group, text = T("moreInCategory", more, T(group)) }
            end
        end
    end
    return { labelTitle = T("colChallenge"), characters = characters,
        rows = rows, hidden = hidden, footer = T("legendNearest") }
end

-- 挑战·职业: class × level milestone grid; milestones come from each
-- character's own class and level. Classes without a character stay visible.
function View.Classes(account, characters, state)
    local byClass, rows, milestoneCells, goals = {}, {}, { {}, {}, {} }, {}
    for index, id in ipairs(Addon.classChallenges.WARRIOR) do goals[index] = Addon.ClassRule(id).goal end
    for _, character in ipairs(characters) do
        if character.class then
            byClass[character.class] = byClass[character.class] or {}
            table.insert(byClass[character.class], character)
        end
    end
    for _, class in ipairs(Addon.classOrder) do
        local challenges, allEarned = {}, true
        local matches = state.query == "" or Has(View.ClassName(class), state.query)
        for index, id in ipairs(Addon.classChallenges[class]) do
            local challenge = account.byID[id]
            challenges[index] = challenge
            if challenge and not challenge.completed then allEarned = false end
            if challenge and View.MatchChallenge(challenge, state.query) then matches = true end
        end
        if (state.showAll or not allEarned) and matches then
            local members, best, bestLevel = byClass[class] or {}, nil, nil
            for _, character in ipairs(members) do
                local snapshot = Addon.CharacterSnapshot(character.id)
                if snapshot and (not bestLevel or snapshot.level > bestLevel) then best, bestLevel = character, snapshot.level end
            end
            local who
            if #members == 0 then who = Cell("noCharacter")
            elseif best then
                who = Cell("text", T("characterLevel", View.Name(best), bestLevel), { class = class })
                if #members > 1 then who.text = T("moreCharacters", who.text, #members - 1) end
            else who = Cell("unscanned", T("characterUnscanned", View.Name(members[1]))) end
            local row = { kind = "row", label = View.ClassName(class), classIcon = class, fixed = { who } }
            for index = 1, 3 do
                local challenge, goal, cell = challenges[index], goals[index], nil
                if not challenge then cell = Cell("na")
                elseif challenge.completed then cell = Cell("earned")
                elseif bestLevel and bestLevel >= goal then cell = Cell("done")
                elseif bestLevel then
                    cell = Cell("progress", T("progress", bestLevel, goal),
                        { ratio = bestLevel / goal, remaining = goal - bestLevel, unit = "level" })
                    milestoneCells[index][#milestoneCells[index] + 1] = cell
                elseif #members > 0 then cell = Cell("unscanned")
                else cell = Cell("pending") end
                row.fixed[index + 1] = cell
            end
            rows[#rows + 1] = row
        end
    end
    for _, cells in ipairs(milestoneCells) do View.MarkNearest(cells) end
    local columns = { T("colCharacters") }
    for index = 1, 3 do columns[index + 1] = T("milestone", goals[index]) end
    return { labelTitle = T("colClass"), columns = columns, rows = rows, stretch = true, footer = T("classFooter") }
end

-- 挑战·专业: one row per profession; account tiers plus each character's own skill.
function View.Professions(account, characters, state)
    local ladders, rows = {}, {}
    for _, challenge in ipairs(account.challenges) do
        local criterion = challenge.group == "profession" and challenge.criteria[1]
        if criterion and criterion.kind == 7 then
            ladders[criterion.asset] = ladders[criterion.asset] or {}
            table.insert(ladders[criterion.asset], challenge)
        end
    end
    for _, line in ipairs(Addon.professionLines) do
        local tiers = ladders[line]
        if tiers then
            table.sort(tiers, function(a, b) return a.criteria[1].goal < b.criteria[1].goal end)
            local name = T("prof" .. line)
            local matches, nextTier, pips = state.query == "" or Has(name, state.query), nil, {}
            for index, challenge in ipairs(tiers) do
                if View.MatchChallenge(challenge, state.query) then matches = true end
                if challenge.completed then pips[index] = "earned"
                elseif not nextTier then nextTier = challenge; pips[index] = "next"
                else pips[index] = "pending" end
            end
            if matches and (state.showAll or nextTier) then
                local goal = nextTier and nextTier.criteria[1].goal
                local cells = {}
                for _, character in ipairs(characters) do
                    local skill, skillState, observedAt = Addon.CharacterSkill(character.id, line)
                    if skillState ~= "known" then cells[character.id] = Cell(skillState)
                    elseif goal and skill < goal then
                        cells[character.id] = Cell("progress", T("progress", skill, goal),
                            { ratio = skill / goal, remaining = goal - skill, unit = "skill", at = observedAt })
                    else cells[character.id] = Cell("done", tostring(skill), { at = observedAt }) end
                end
                View.MarkNearest(cells)
                -- The ladder's own native achievement icon (next tier, else the last).
                rows[#rows + 1] = { kind = "row", label = name, challenge = nextTier, cells = cells,
                    icon = (nextTier or tiers[#tiers]).icon,
                    fixed = { Cell("text", goal and T("nextTier", goal) or T("state_earned"), { pips = pips }) } }
            end
        end
    end
    return { labelTitle = T("colProfession"), columns = { T("colTiers") }, characters = characters,
        rows = rows, footer = T("professionFooter") }
end

local function RegionCell(explorer, region, character)
    return ExplorationCell(Addon.CharacterProgress(explorer, character.id, region))
end

-- 挑战·冒险: explorer region comparison with inline missing locations for one
-- character, followed by the other adventure challenges.
function View.Adventure(account, characters, state)
    local rows, others = {}, {}
    local explorer = account.byID[62382]
    local explorerOpen = explorer and explorer.regions and (state.showAll or not explorer.completed)
    if explorerOpen then
        local titleMatch = state.query ~= "" and Has(explorer.title, state.query)
        local continent, regionRows = nil, {}
        for _, region in ipairs(explorer.regions) do
            if titleMatch or View.MatchRegion(region, state.query) then
                local cells, open = {}, false
                for _, character in ipairs(characters) do
                    local cell = RegionCell(explorer, region, character)
                    cells[character.id] = cell
                    if cell.state ~= "done" then open = true end
                end
                if state.showAll or open then
                    View.MarkNearest(cells)
                    if region.parentName ~= continent then
                        continent = region.parentName
                        if continent then regionRows[#regionRows + 1] = { kind = "subband", text = continent } end
                    end
                    regionRows[#regionRows + 1] = { kind = "row", region = region, cells = cells, earned = region.completed,
                        label = T("regionLabel", region.name, #region.areas) }
                    for _, character in ipairs(characters) do
                        local cell = cells[character.id]
                        if cell.missing then
                            cell.expandKey = { region = region.id, character = character.id }
                            local expanded = state.expanded
                            if expanded and expanded.region == region.id and expanded.character == character.id then
                                cell.selected = true
                                local names = {}
                                for _, area in ipairs(cell.missing) do names[#names + 1] = area.name end
                                regionRows[#regionRows + 1] = { kind = "detail",
                                    text = T("explorationDetail", region.name, View.Name(character)),
                                    summary = View.ExplorationSummary(cell),
                                    locations = table.concat(names, T("listSeparator")),
                                    completedOn = cell.state == "done" and View.ExplorationDate(region.completedOn) or nil,
                                    mapArt = Addon.ExplorationMapArt(region.mapID) }
                            end
                        end
                    end
                end
            end
        end
        if #regionRows > 0 then
            rows[#rows + 1] = { kind = "band", text = T("explorerBand", explorer.title,
                T(explorer.completed and "state_earned" or "state_pending")) }
            for _, row in ipairs(regionRows) do rows[#rows + 1] = row end
        end
        if View.MatchChallenge(explorer, state.query) then others[1] = ChallengeRow(explorer, characters) end
    end
    for _, challenge in ipairs(account.challenges) do
        if challenge.group == "adventure" and challenge ~= explorer and (state.showAll or not challenge.completed)
            and View.MatchChallenge(challenge, state.query) then
            others[#others + 1] = ChallengeRow(challenge, characters)
        end
    end
    if #others > 0 then
        rows[#rows + 1] = { kind = "band", text = T("otherAdventure") }
        for _, row in ipairs(others) do rows[#rows + 1] = row end
    end
    return { labelTitle = T("colRegion"), characters = characters, rows = rows, footer = T("adventureFooter") }
end

-- 地下城 / 团本: account status and account-read conditions. Per-character
-- attribution is unverified, so these pages carry no character columns at all
-- (a column of "进度待确认" per character only repeated one fact).
local function Checklist(account, _, state, group)
    local rows = {}
    for _, challenge in ipairs(account.challenges) do
        if challenge.group == group and (state.showAll or not challenge.completed) and View.MatchChallenge(challenge, state.query) then
            local done = 0
            for _, criterion in ipairs(challenge.criteria) do if criterion.done then done = done + 1 end end
            local status = T(challenge.completed and "state_earned" or "state_pending")
            rows[#rows + 1] = { kind = "band", challenge = challenge,
                text = #challenge.criteria > 0
                    and T("checklistBand", challenge.title, status, done, #challenge.criteria)
                    or T("checklistBandShort", challenge.title, status) }
            if #challenge.criteria == 0 then
                rows[#rows + 1] = { kind = "row", label = challenge.title, indent = true,
                    fixed = { View.AccountCell(challenge) } }
            end
            for _, criterion in ipairs(challenge.criteria) do
                rows[#rows + 1] = { kind = "row", label = criterion.name, indent = true,
                    fixed = { Cell(criterion.done and "conditionDone" or "conditionOpen") } }
            end
        end
    end
    return { labelTitle = T(group == "raid" and "colRaid" or "colDungeon"), columns = { T("colCondition") },
        characters = {}, rows = rows, footer = T(group == "raid" and "raidFooter" or "dungeonFooter") }
end

function View.Dungeons(account, characters, state) return Checklist(account, characters, state, "dungeon") end
function View.Raids(account, characters, state) return Checklist(account, characters, state, "raid") end

-- PvP: rank, battleground reputation and Honor Field season challenges. The
-- "reading" column is the native criterion value as read, not attribution.
local pvpKinds = { [243] = "pvpReputation", [27] = "pvpSeason" }
function View.PvP(account, characters, state)
    local rows, sections = {}, {}
    for _, challenge in ipairs(account.challenges) do
        if challenge.group == "pvp" and (state.showAll or not challenge.completed) and View.MatchChallenge(challenge, state.query) then
            local criterion = challenge.criteria[1]
            local key = criterion and pvpKinds[criterion.kind] or "pvpRank"
            sections[key] = sections[key] or {}
            local reading = Cell("na")
            if criterion and type(criterion.goal) == "number" and criterion.goal > 1 then
                reading = Cell("text", T("progress", criterion.amount or 0, criterion.goal))
            end
            table.insert(sections[key], { kind = "row", label = View.ChallengeLabel(challenge), challenge = challenge,
                earned = challenge.completed, icon = challenge.icon, fixed = { reading } })
        end
    end
    for _, key in ipairs({ "pvpRank", "pvpReputation", "pvpSeason" }) do
        if sections[key] then
            rows[#rows + 1] = { kind = "band", text = T(key) }
            for _, row in ipairs(sections[key]) do rows[#rows + 1] = row end
        end
    end
    return { labelTitle = T("colPvp"), columns = { T("colReading") }, characters = {}, rows = rows, footer = T("pvpFooter") }
end

-- 其他: catalog challenges outside the known root categories. Character
-- columns appear only when at least one row has per-character progress.
function View.Other(account, characters, state)
    local rows, compares = {}, false
    for _, challenge in ipairs(account.challenges) do
        if challenge.group == "other" and (state.showAll or not challenge.completed) and View.MatchChallenge(challenge, state.query) then
            local row = ChallengeRow(challenge, characters)
            compares = compares or row.cells ~= nil
            rows[#rows + 1] = row
        end
    end
    return { labelTitle = T("colChallenge"), characters = compares and characters or {}, rows = rows }
end

View.builders = { all = View.Overview, class = View.Classes, profession = View.Professions, adventure = View.Adventure,
    dungeon = View.Dungeons, raid = View.Raids, pvp = View.PvP, other = View.Other }

-- Per-character rows shared by 配点 and the hover (scan state and traits).
function View.CharacterRows(account, characters)
    local currentID = Addon.core.Characters:GetCurrentID()
    local cap = account and account.characterCap or View.CHARACTER_CAP_RULE
    local rows = {}
    for _, character in ipairs(characters) do
        local snapshot = account and Addon.CharacterSnapshot(character.id)
        local traits = snapshot and snapshot.traits
        rows[#rows + 1] = { id = character.id, character = character, name = View.Name(character), class = character.class,
            current = character.id == currentID, scanned = snapshot ~= nil, traits = traits,
            stale = Addon.TraitsStale(traits, account),
            full = traits and (traits.spent or 0) >= cap or false }
    end
    return { earned = account and account.earned, total = account and account.totalPoints, cap = cap, rows = rows }
end

-- An offline snapshot is out of date when the account state is newer than
-- it: the traits were read while Legacy was locked, or before the account
-- earned its latest points. The logged-in character is re-read on events.
function View.TraitsState(row)
    if not row.traits then return "unscanned" end
    if row.traits.locked then return row.stale and "staleLocked" or "locked" end
    return "scanned"
end

-- Page summary on the header line, where sibling pages put theirs:
-- account points, the per-character cap and the next reward. `short` drops
-- the cap (it is in the 奖励 footer) for narrow windows.
function View.Summary(account, short)
    if not account then return "" end
    local rewards = View.Rewards(account)
    if short then
        return rewards.nextRemaining and T("pageSummaryShort", account.earned, account.totalPoints or 0, rewards.nextRemaining)
            or T("pageSummaryShortDone", account.earned, account.totalPoints or 0)
    end
    return T("pageSummary", account.earned, account.totalPoints or 0, rewards.cap,
        rewards.nextRemaining and T("nextReward", rewards.nextRemaining) or T("allRewardsReached"))
end

-- 配点: committed traits per character; unscanned characters carry no nodes.
function View.Traits(account, characters)
    local roster, now = View.CharacterRows(account, characters), View.Now()
    for _, row in ipairs(roster.rows) do
        local traits = row.traits
        row.state = View.TraitsState(row)
        if row.state == "scanned" then
            row.trees = {}
            row.at = View.FormatTime(traits.capturedAt, now)
            for _, tree in ipairs(traits.trees) do
                local nodes = {}
                for _, node in ipairs(tree.nodes) do
                    local name = node.spell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(node.spell)
                    local icon = node.spell and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(node.spell)
                    nodes[#nodes + 1] = { name = name or T("node", node.id), rank = node.rank, maxRanks = node.maxRanks,
                        icon = icon, spell = node.spell }
                end
                row.trees[#row.trees + 1] = { key = tree.key, spent = tree.spent or 0, nodes = nodes }
            end
        end
    end
    return roster
end

-- 奖励: account reward track, kept separate from the per-character cap.
-- Every reward keeps its native item (icon, itemID, description) so the page
-- can draw the item icon and its game tooltip; nothing is filled in locally.
function View.Rewards(account)
    return Cached("rewards", account, function() return View.BuildRewards(account) end)
end

function View.BuildRewards(account)
    local rows, marks, nextReward, items = {}, {}, nil, {}
    for _, reward in ipairs(account.rewards) do
        local reached = reward.locked == false or account.earned >= reward.level
        local state = reward.collected and "collected" or (reached and "claimAt" or "pending")
        marks[#marks + 1] = { level = reward.level, reached = reached, icon = reward.icon, state = state }
        if not reached and not nextReward then nextReward = reward end
        local claim = Cell("na")
        if reward.collected then claim = Cell("collected") elseif reached then claim = Cell("claimAt") end
        local status = reached and Cell("reached")
            or Cell("progress", T("pointsLeft", reward.level - account.earned),
                { ratio = math.min(1, account.earned / math.max(1, reward.level)), remaining = reward.level - account.earned })
        if reward == nextReward then status.nearest = true end
        items[#items + 1] = { name = reward.name, level = reward.level, icon = reward.icon, itemID = reward.itemID,
            description = reward.description, state = state, reached = reached, next = reward == nextReward,
            remaining = math.max(0, reward.level - account.earned) }
        local mark = marks[#marks]
        mark.next = reward == nextReward
        mark.tooltip = { title = reward.name, lines = { T("pointCount", reward.level),
            state == "pending" and T("pointsLeft", reward.level - account.earned) or T("state_" .. state) } }
        rows[#rows + 1] = { kind = "row", label = reward.name, icon = reward.icon, itemID = reward.itemID,
            fixed = { Cell("text", T("pointCount", reward.level)), status, claim } }
    end
    local cap = account.characterCap or View.CHARACTER_CAP_RULE
    return { earned = account.earned, total = account.totalPoints, cap = cap, items = items,
        marks = marks, nextRemaining = nextReward and (nextReward.level - account.earned),
        table = { labelTitle = T("colReward"), columns = { T("colThreshold"), T("colStatus"), T("colClaim") },
            rows = rows, emptyText = T("unavailable"), footer = T("rewardFooter", cap) } }
end

-- Hover preview: one compact row per character plus the account summary.
function View.Hover(account, characters)
    local roster = View.CharacterRows(account, characters)
    local explorer = account.byID[62382]
    for _, row in ipairs(roster.rows) do
        local best
        local function Consider(ratio, text)
            if not best or ratio > best.ratio then best = { ratio = ratio, text = text } end
        end
        if Addon.CharacterSnapshot(row.id) then
            for _, challenge in ipairs(account.challenges) do
                if not challenge.completed and (Addon.ClassRule(challenge.id) or challenge.group == "profession") then
                    local cell = View.ChallengeCell(challenge, row.character)
                    if cell.state == "progress" then
                        Consider(cell.ratio, T("closest", challenge.title, T(cell.unit .. "Left", cell.remaining)))
                    end
                end
            end
            if explorer and not explorer.completed then
                for _, region in ipairs(explorer.regions or {}) do
                    local cell = RegionCell(explorer, region, row.character)
                    if cell.state == "progress" then
                        Consider(cell.ratio, T("closest", region.name, T("placesLeft", cell.remaining)))
                    end
                end
            end
        end
        row.closest = best and best.text or T("state_na")
        local traitsState = View.TraitsState(row)
        if traitsState == "scanned" then
            row.traitsText = T("hoverTraits", row.traits.spent or 0, roster.cap, row.traits.available or 0)
        elseif traitsState == "staleLocked" then row.traitsText = T("state_staleLocked")
        elseif traitsState == "locked" then row.traitsText = T("spentOfCap", 0, roster.cap)
        else row.traitsText = T("state_unscanned") end
    end
    local counts, parts = View.CategoryCounts(account), {}
    for _, group in ipairs(Addon.challengeGroups) do
        if counts[group].pending > 0 then parts[#parts + 1] = T("countPair", T(group), counts[group].pending) end
    end
    local rewards = View.Rewards(account)
    roster.title = rewards.nextRemaining and T("hoverTitleNext", account.earned, account.totalPoints, rewards.nextRemaining)
        or T("hoverTitle", account.earned, account.totalPoints)
    roster.marks = rewards.marks
    roster.pending = #parts > 0 and T("pendingLine", table.concat(parts, T("dotSeparator"))) or T("nonePending")
    return roster
end
