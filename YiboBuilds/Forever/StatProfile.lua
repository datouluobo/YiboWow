local Addon = _G.YiboBuilds
local Monitor = Addon.StatMonitor
Monitor.profileEvents = { "TRAIT_CONFIG_UPDATED", "PLAYER_REGEN_DISABLED" }

-- A combat sample is for display only. Never seed it from SavedVariables.
function Monitor:PrepareDisplay(row, previous)
    if not self.inCombat and not (InCombatLockdown and InCombatLockdown()) then
        for field in pairs(row.values) do if field ~= "level" then return true end end
        return false
    end
    if previous and previous.key == row.key and previous.profile == row.profile then
        local stale, skip = {}, {}
        -- Live rating or conversion takes precedence over old percentages.
        -- A pinned raw rating is independent of the automatic percentage.
        for _, key in ipairs({ "hit", "spellHit", "rangedHit" }) do
            if row.values[key] or row.values[key .. "Bonus"] then
                skip[key .. "Bonus"], skip[key .. "Total"] = true, true
            end
        end
        for field, value in pairs(previous.values) do
            if row.values[field] == nil and not skip[field] then
                row.values[field] = value
                stale[field] = previous.stale and previous.stale[field] or previous.observedAt
            end
        end
        if next(stale) then row.stale = stale end
    end
    return false
end
local fixed = { MAGE = "caster", WARLOCK = "caster", HUNTER = "ranged", ROGUE = "melee", WARRIOR = "melee" }
local branches = {
    DRUID = { "caster", "melee", "healer" }, SHAMAN = { "caster", "melee", "healer" },
    PRIEST = { "healer", "healer", "caster" }, PALADIN = { "healer", "melee", "melee" },
}

-- Only on a committed talent scan. Recognize the three observed four-column
-- bands; don't extrapolate the winning branch to an unfamiliar layout.
local function Dominant(tree)
    local columns, ranks = {}, { 0, 0, 0 }
    for _, node in ipairs(tree.graph or {}) do
        local x = node.x
        if x >= 1020 and x <= 2820 then columns[node.id] = 1
        elseif x >= 5020 and x <= 6820 then columns[node.id] = 2
        elseif x >= 9080 and x <= 10880 then columns[node.id] = 3
        else return end
    end
    for _, node in ipairs(tree.nodes) do
        local branch = columns[node.id]
        if not branch then return end
        ranks[branch] = ranks[branch] + node.rank
    end
    local best = math.max(unpack(ranks))
    local winner
    for index, rank in ipairs(ranks) do
        if rank == best then
            if winner then return end
            winner = index
        end
    end
    return winner
end

function Monitor:OnTalents(id, config, trees)
    self.talentID, self.config = id, config
    self.branch = #trees == 1 and Dominant(trees[1]) or nil
    self:Request()
end

function Monitor:Profile(character)
    local config = Addon.Talents:GetActiveConfig()
    if not config then return end
    local options = branches[character.class]
    local branch = self.talentID == character.id and self.config == config and Addon.Talents.freshID == character.id and self.branch
    return config, fixed[character.class] or (options and options[branch]) or "mixed"
end
