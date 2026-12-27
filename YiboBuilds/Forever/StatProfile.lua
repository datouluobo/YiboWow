local Addon = _G.YiboBuilds
local Monitor = Addon.StatMonitor
Monitor.profileEvents = { "TRAIT_CONFIG_UPDATED" }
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
