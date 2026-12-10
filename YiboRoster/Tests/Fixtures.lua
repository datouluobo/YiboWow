-- Shared fixtures for the offline specs. Returns a table of builders.
local T = ...
local Addon = T.Addon
local Model = Addon.Model

local F = {}

-- The user's nine-character Forever Alliance roster (无限服角色规划.md).
-- `current` is the levelling-phase state; locks follow the "两格长期固定"
-- column. Keys stand in for Core character ids.
F.NINE = {
    { key = "char:druid", race = "HIGHBORNE", class = "DRUID", build = "DRUID.feral",
        prof1 = "enchanting", prof2 = "leatherworking", lock = { "enchanting", "leatherworking.tribal" } },
    { key = "char:paladin", race = "HUMAN", class = "PALADIN", build = "PALADIN.protection",
        prof1 = "mining", prof2 = "enchanting", lock = { nil, "enchanting" } },
    { key = "char:hunter", race = "NIGHTELF", class = "HUNTER", build = "HUNTER.beastMastery",
        prof1 = "engineering", prof2 = "enchanting", lock = { "engineering.goblin", "enchanting" } },
    { key = "char:mage", race = "HIGHBORNE", class = "MAGE", build = "MAGE.frost",
        prof1 = "tailoring", prof2 = "enchanting", lock = { "tailoring", "enchanting" } },
    { key = "char:rogue", race = "HIGHBORNE", class = "ROGUE", build = "ROGUE.combat",
        prof1 = "mining", prof2 = "engineering", lock = { nil, "engineering.goblin" } },
    { key = "char:shaman", race = "DWARF", class = "SHAMAN", build = "SHAMAN.enhancement",
        prof1 = "leatherworking", prof2 = "skinning", lock = { "leatherworking.dragonscale", nil } },
    { new = true, race = "GNOME", class = "WARLOCK", build = "WARLOCK.affliction",
        lock = { "tailoring", "engineering.gnomish" } },
    { key = "char:priest", race = "HUMAN", class = "PRIEST", build = "PRIEST.holy",
        prof1 = "tailoring", prof2 = "alchemy", lock = { "tailoring", "alchemy" } },
    { key = "char:warrior", race = "HUMAN", class = "WARRIOR", build = "WARRIOR.protection",
        prof1 = "engineering", prof2 = "blacksmithing", lock = { "engineering.gnomish", "blacksmithing.armor" } },
}

-- The document's end state (全员满级), as sorted profession sets.
F.NINE_EXPECTED = {
    ["char:druid"] = { "enchanting", "leatherworking.tribal" },
    ["char:paladin"] = { "enchanting", "herbalism" },
    ["char:hunter"] = { "enchanting", "engineering.goblin" },
    ["char:mage"] = { "enchanting", "tailoring" },
    ["char:rogue"] = { "engineering.goblin", "mining" },
    ["char:shaman"] = { "leatherworking.dragonscale", "skinning" },
    ["new:1"] = { "engineering.gnomish", "tailoring" },
    ["char:priest"] = { "alchemy", "tailoring" },
    ["char:warrior"] = { "blacksmithing.armor", "engineering.gnomish" },
}

function F.NinePlan()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance", { keepExisting = false })
    for _, def in ipairs(F.NINE) do
        local char
        if def.new then
            char = Model.AddNew(plan, { race = def.race, class = def.class, build = def.build })
            for _, field in ipairs({ "race", "class", "build" }) do Model.SetState(plan, char.key, field, "lock") end
        else
            char = Model.AddExisting(plan, def)
        end
        for i = 1, 2 do
            local lock = def.lock[i]
            if lock then
                char.fields["prof" .. i] = lock
                Model.SetState(plan, char.key, "prof" .. i, "lock")
            end
        end
    end
    plan.constraints = {
        { kind = "profession", node = "engineering.gnomish", min = 1 },
        { kind = "profession", node = "engineering.goblin", min = 1 },
        { kind = "feed", from = "mining" },
        { kind = "feed", from = "skinning" },
    }
    plan.preferences = { "fewerChanges", "enchantByArmor", "coverage" }
    -- The player's iteration on the paladin's transitional slot: mining goes
    -- to the rogue, so the paladin's mining is marked "must change".
    Addon.Engine.MarkMust(plan, "char:paladin", "prof1", "mining", catalog)
    return plan, catalog
end

function F.SortedProfs(row)
    local list = { row.prof1, row.prof2 }
    table.sort(list)
    return list
end

return F
