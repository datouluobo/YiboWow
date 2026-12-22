local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local root = "YiboHunterPets/"
local name = "YiboHunterPets"

local function LoadAddon(env)
    local addon = {}
    for line in io.lines(root .. name .. "_Forever.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua%s*$") then
            local chunk = assert(loadfile(root .. line:match("^%s*(%S+)")))
            setfenv(chunk, env)(name, addon)
        end
    end
    return addon
end

-- options: saved, core (Core saved variables), class, guid, unitName, project, api, globals(env)
local function Client(options)
    options = options or {}
    local pet = { id = 11, spells = {}, level = 11, points = 22, icon = 132185, family = "Cat", name = "Kitty", slot = 1 }
    local stable = { shown = false, list = {}, fail = false }
    local trainer = { shown = false, rows = {}, kind = 3, filters = { available = true, unavailable = true, used = true } }
    local hunterSpells = {}
    local npc, target, tooltipHook, tooltip = nil, "Creature-0-1-1-2-2042-ABC", nil, {}
    local mapID = 1438
    local env, core, event, flush = Boot("Forever", options.core, nil, function(e)
        e.TEST_GUID = options.guid or "Player-R2-1"
        local class = options.class or "HUNTER"
        e.UnitClass = function() return class, class, class == "HUNTER" and 3 or 11 end
        e.UnitName = function(unit)
            if unit == "target" then return options.targetName end
            return options.unitName or "Hunter"
        end
        e.UnitFullName = function() return options.unitName or "Hunter", "ProbeRealm" end
        e.UnitExists = function(unit) return unit == "pet" and pet.id ~= nil end
        e.UnitLevel = function(unit) return unit == "pet" and pet.level or 12 end
        e.UnitGUID = function(unit)
            if unit == "target" then return target end
            if unit == "npc" then return npc end
            return e.TEST_GUID
        end
        e.Enum = { SpellBookSpellBank = { Pet = 1 }, TooltipDataType = { Unit = 2 } }
        e.C_SpellBook = {
            HasPetSpells = function() return 1 + #pet.spells end,
            GetSpellBookItemInfo = function(index) return { spellID = pet.spells[index - 1] } end,
        }
        e.C_Spell = { GetSpellName = function(id)
            local names = { [1742] = "Cower", [24545] = "Natural Armor", [24549] = "Natural Armor", [16827] = "Claw",
                [16828] = "Claw", [16830] = "Claw", [1265899] = "尘雾之云" }
            return names[id]
        end }
        e.C_Map = {
            GetBestMapForUnit = function() return mapID end,
            GetMapInfo = function(id) return ({ [1438] = { name = "Teldrassil" }, [1439] = { name = "Darkshore" } })[id] end,
        }
        e.IsPlayerSpell = function(id) return hunterSpells[id] == true end
        e.C_PetInfo = { GetPetTrainingPoints = function() return 22, 22 - pet.points end }
        local function ActiveEntry()
            if not pet.id then return {} end
            return { { slotID = 1, petNumber = pet.id, name = pet.name, familyName = pet.family, level = pet.level,
                icon = pet.icon, creatureID = 2042, displayID = 1 } }
        end
        e.C_StableInfo = {
            GetActivePetList = function() return ActiveEntry() end,
            GetStabledPetList = function()
                if stable.fail then error("stable read failed") end
                return stable.list
            end,
        }
        e.C_Trainer = { GetTrainerType = function() return trainer.kind end }
        e.ClassTrainerFrame = { IsShown = function() return trainer.shown end }
        e.GetTrainerServiceTypeFilter = function(filter) return trainer.filters[filter] end
        e.GetNumTrainerServices = function() return #trainer.rows end
        e.GetTrainerServiceInfo = function(index)
            local row = trainer.rows[index]
            return "", row[2], nil, row[3]
        end
        e.GetTrainerServiceCost = function(index) return trainer.rows[index][4] end
        e.C_TooltipInfo = { GetTrainerService = function(index) return { id = trainer.rows[index][1] } end }
        e.UnitAttackSpeed = function() return 2 end
        e.ERR_LEARN_SPELL_S = "You have learned a new spell: %s."
        e.TooltipDataProcessor = { AddTooltipPostCall = function(_, callback) tooltipHook = callback end }
        e.GameTooltip = e.CreateFrame("Frame")
        e.GameTooltip.GetUnit = function() return "", "target" end
        e.GameTooltip.AddLine = function(_, line, r, g, b) tooltip[#tooltip + 1] = { text = line, color = { r, g, b } } end
        for key, value in pairs(options.globals or {}) do e[key] = value end
    end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    env.WOW_PROJECT_ID = options.project or env.WOW_PROJECT_ID
    core.API_VERSION = options.api or core.API_VERSION
    env.YiboHunterPetsForeverDB = options.saved
    local addon = LoadAddon(env)
    event("PLAYER_LOGIN")
    flush()
    local client = { env = env, core = core, event = event, flush = flush, addon = addon, pet = pet,
        trainer = trainer, hunterSpells = hunterSpells, stable = stable }
    function client.setNPC(value) npc = value end
    function client.setTarget(value) target = value end
    function client.setMap(value) mapID = value end
    function client.tooltip()
        for index in pairs(tooltip) do tooltip[index] = nil end
        tooltipHook(env.GameTooltip)
        return tooltip
    end
    function client.hasTooltipHook() return tooltipHook ~= nil end
    function client.id() return core.Characters:GetCurrentID() end
    function client.record() return addon.Record(client.id()) end
    return client
end

local function EachShownText(env, visit)
    local seen = {}
    local function Walk(node)
        if seen[node] then return end
        seen[node] = true
        if type(node.text) == "string" and node:IsShown() and visit(node.text) then return true end
        for _, child in ipairs(node.children or {}) do
            if Walk(child) then return true end
        end
    end
    for _, frame in ipairs(env.TEST_FRAMES) do
        if Walk(frame) then return true end
    end
    return false
end

local function FindText(env, wanted)
    return EachShownText(env, function(text) return text == wanted end)
end

local function FindPrefix(env, prefix)
    return EachShownText(env, function(text) return text:sub(1, #prefix) == prefix end)
end

local function Same(a, b) return math.abs(a[1] - b[1]) < 1e-6 and math.abs(a[2] - b[2]) < 1e-6 and math.abs(a[3] - b[3]) < 1e-6 end

-- 1. Generated catalog: ranks, families, family sets, names and coordinates.
local c = Client()
local addon, env = c.addon, c.env
local count, abilities = 0, {}
for _, id in addon.EachRank() do
    count = count + 1
    abilities[addon.Rank(id).ability] = true
end
local abilityCount = 0
for _ in pairs(abilities) do abilityCount = abilityCount + 1 end
assert(count == 152 and abilityCount == 31, "catalog size " .. count .. "/" .. abilityCount)
local cower, armor = addon.Rank(1742), addon.Rank(24545)
assert(cower.source == "wild" and cower.petLevel == 5 and cower.trainingPoints == 8 and cower.hunterSpellID == 1747)
assert(armor.source == "trainer" and armor.petLevel == 1 and armor.trainingPoints == 1 and armor.hunterSpellID == 24547)
assert(addon.Rank(16828).petLevel == 8 and addon.Rank(16828).trainingPoints == 4)
assert(addon.Rank(2649).trainingPoints == 0)
local familyCount = 0
for _ in addon.EachFamily() do familyCount = familyCount + 1 end
assert(familyCount == 18, "families " .. familyCount)
assert(addon.Family("cat").icon == 132185 and addon.Family("cat").names.zhCN == "豹")
assert(addon.FamilyFromPet(132185) == "cat" and addon.FamilyFromPet(nil, "Wolf") == "wolf")
for _, key in ipairs({ "cat", "bat", "birdofprey" }) do assert(addon.FamilyCanLearn(key, 1742), key .. " learns cower") end
assert(not addon.FamilyCanLearn("wolf", 1742) and not addon.FamilyCanLearn("wolf", 16828))
for _, key in addon.EachFamily() do assert(addon.FamilyCanLearn(key, 24545), key .. " learns natural armor") end
assert(armor.families == true)
local beast2042, beast1997 = addon.Beast(2042), addon.Beast(1997)
assert(beast2042.family == "cat" and beast2042.names.zhCN == "夜刃豹" and beast2042.names.enUS == "Nightsaber")
assert(beast1997.names.zhCN == "巨翼猎枭" and beast1997.names.zhTW == "巨翼獵梟" and beast1997.mapID == 1438)
assert(#beast2042.coords >= 2 and #beast2042.coords <= 16 and #beast2042.coords % 2 == 0)
assert(beast2042.coords[1] > 1 and beast2042.coords[1] < 100, "coordinates use the 0-100 scale")
local named, teachers = 0, {}
for _, id in addon.EachRank() do
    for _, npc in ipairs(addon.Rank(id).teachers) do teachers[npc] = true end
end
for npc in pairs(teachers) do
    local beast = addon.Beast(npc)
    if beast and (beast.names.enUS or beast.names.zhCN) then named = named + 1 end
end
assert(named >= 368, "named teaching beasts " .. named)

-- 2. Account storage keyed by the Core character ID; hunters only.
assert(env.SLASH_YIBOHUNTERPETS1 == "/ypt" and c.core.Registry:Get(name))
local db = env.YiboHunterPetsForeverDB
assert(db.version == 1 and type(db.characters) == "table" and db.characters[c.id()], "hunter record")
for _, key in ipairs(addon.TOOLTIP_KEYS) do assert(db.settings.tooltip[key] == true) end
assert(c.record().pets.active.petNumber == 11 and c.record().pets.active.family == "cat")

-- Learning messages, NPC trainer and Beast Training, as before.
c.event("CHAT_MSG_SYSTEM", "You have learned a new spell: |Hspell:1747:0|h[Cower]|h.")
c.flush()
assert(addon.HunterState(c.record(), 1742) == "known")
c.trainer.shown, c.trainer.kind = true, 0
c.trainer.rows = { { 24545, "used" } }
c.setNPC("Creature-0-1-1-2-10089-ABC")
c.event("TRAINER_SHOW"); c.flush()
assert(addon.HunterState(c.record(), 24545) == "known")
c.trainer.kind = 3
c.setNPC(nil)
c.trainer.filters.used = false
c.trainer.rows = { { 1742, "available", 5, 8 } }
c.event("TRAINER_UPDATE"); c.flush()
assert(not c.record().known.complete and addon.HunterState(c.record(), 4187) == "unknown")
c.trainer.filters.used = true
c.trainer.rows = { { 1742, "available", 5, 8 }, { 24545, "available", 1, 1 }, { 2649, "available", 1, 0 },
    { 16828, "available", 8, 4 }, { 16827, "available", 1, 1 } }
c.event("TRAINER_UPDATE"); c.flush()
local record = c.record()
assert(record.known.complete and addon.HunterState(record, 4187) == "unlearned")
c.trainer.shown = false
c.event("TRAINER_CLOSED"); c.flush()

-- 3. Per-pet status by family, level and points.
local active = record.pets.active
assert(addon.PetStatus(record, active, 1742, c.id(), true) == "trainable")
assert(addon.PetStatus(record, active, 4187, c.id(), true) == "needHunter")
assert(select(1, addon.PetStatus(record, active, 24549, c.id(), true)) == "level")
c.pet.points = 0
c.event("UNIT_PET_TRAINING_POINTS"); c.flush()
local state, detail = addon.PetStatus(record, active, 1742, c.id(), true)
assert(state == "points" and detail == 8)
c.pet.points = 22
c.pet.spells = { 1742, 24545 }
c.event("SPELLS_CHANGED"); c.flush()
assert(addon.PetStatus(record, c.record().pets.active, 1742, c.id(), true) == "known")
assert(addon.PetStatus(record, nil, 1742, c.id(), true) == "empty" and addon.PetStatus(record, nil, 1742, c.id(), false) == "unread")

-- 4. Stable read: ordered by slotID, petAbilities, failure keeps the previous record.
c.stable.list = {
    { slotID = 3, petNumber = 31, name = "Howler", familyName = "Wolf", level = 9, icon = 132203, petAbilities = { 17253, 2649 } },
    { slotID = 2, petNumber = 21, name = "Owl", familyName = "Bird of Prey", level = 10, icon = 132192,
        petAbilities = { 16827, "bad", { spellID = 1742 } } },
}
c.event("PET_STABLE_UPDATE"); c.flush()
assert(c.record().pets.stableAt == nil, "no read while the stable is not confirmed open")
c.event("PET_STABLE_SHOW"); c.flush()
record = c.record()
local stable1, read1 = addon.PetInSlot(record, "stable1")
local stable2 = addon.PetInSlot(record, "stable2")
assert(read1 and stable1.petNumber == 21 and stable1.family == "birdofprey" and stable2.petNumber == 31 and stable2.family == "wolf")
assert(stable1.spells[16827] and stable1.spells[1742] and stable1.spellsComplete == false, "non-number petAbilities entries")
assert(stable2.spells[17253] and stable2.spellsComplete == true)
assert(addon.PetStatus(record, stable2, 1742, c.id(), true) == "family", "wolf cannot learn cower")
assert(addon.PetStatus(record, stable2, 17253, c.id(), true) == "known")
assert(addon.PetStatus(record, stable2, 16828, c.id(), true) == "family")
assert(addon.PetStatus(record, stable1, 1742, c.id(), true) == "known")
assert(addon.PetStatus(record, stable1, 16828, c.id(), true) == "unknown", "incomplete ability list stays unconfirmed")
local stableAt = record.pets.stableAt
c.stable.fail = true
c.event("PET_STABLE_UPDATE"); c.flush()
assert(c.record().pets.stable[2].petNumber == 21 and c.record().pets.stableAt == stableAt, "failed read keeps the record")
c.stable.fail = false
c.event("PET_STABLE_CLOSED"); c.flush()
c.stable.list = {}
c.event("PET_STABLE_UPDATE"); c.flush()
assert(c.record().pets.stable[2], "closed stable is never read as empty")

-- 5. Tracking: hunter goal and pet goal; the pet goal survives a pet swap.
assert(addon.SetTracked(c.id(), 4187, "hunter"))
assert(addon.TrackStep(c.record(), 4187, c.id()) == "hunterLearn")
assert(not addon.SetTracked(c.id(), 1742, 31), "wolf cannot be a cower target")
assert(addon.SetTracked(c.id(), 16828, 11))
assert(addon.TrackStep(c.record(), 16828, c.id()) == "teach")
c.pet.id, c.pet.name, c.pet.icon, c.pet.family = 12, "Other", 132203, "Wolf"
c.event("UNIT_PET", "player"); c.flush()
assert(c.record().tracked[16828].petNumber == 11, "pet goal unchanged after swap")
assert(addon.TrackStep(c.record(), 16828, c.id()) == "summon")
c.pet.id, c.pet.name, c.pet.icon, c.pet.family = 11, "Kitty", 132185, "Cat"
c.pet.level = 7
c.event("UNIT_PET", "player"); c.flush()
local step, need = addon.TrackStep(c.record(), 16828, c.id())
assert(step == "level" and need == 8)
c.pet.level = 11
c.pet.spells = { 1742, 24545, 16828 }
c.event("SPELLS_CHANGED"); c.flush()
assert(select(3, addon.TrackStep(c.record(), 16828, c.id())) == true, "pet goal done")
c.event("CHAT_MSG_SYSTEM", "You have learned a new spell: |Hspell:" .. addon.Rank(4187).hunterSpellID .. ":0|h[x]|h.")
c.flush()
assert(addon.TrackStep(c.record(), 4187, c.id()) == "done")

-- 6. Filters: each alone, combined, empty reason, persistence.
local filters = addon.Filters()
local function Visible() return (addon.FilterRanks(c.record(), c.id())) end
assert(#Visible() == 152)
filters.search = "Cower"
for _, id in ipairs(Visible()) do assert(addon.Rank(id).ability == "cower") end
assert(#Visible() == 6)
filters.search = "夜刃豹"
assert(#Visible() == 1 and Visible()[1] == 1742, "search by beast name")
filters.search = "Darkshore"
assert(#Visible() > 0, "search by zone name")
filters.search = ""
filters.source = "trainer"
for _, id in ipairs(Visible()) do assert(addon.Rank(id).source == "trainer") end
filters.source = "wild"
for _, id in ipairs(Visible()) do assert(addon.Rank(id).source == "wild") end
filters.source = "all"
filters.hunter = "known"
for _, id in ipairs(Visible()) do assert(addon.HunterState(c.record(), id) == "known") end
filters.hunter = "unlearned"
for _, id in ipairs(Visible()) do assert(addon.HunterState(c.record(), id) ~= "known") end
filters.hunter = "all"
filters.pet = "stable2"
for _, id in ipairs(Visible()) do assert(addon.FamilyCanLearn("wolf", id)) end
filters.status = "known"
local known = Visible()
assert(#known == 2, "wolf knows bite 1 and growl 1: " .. #known)
filters.status = "trainable"
for _, id in ipairs(Visible()) do assert(addon.PetStatus(c.record(), stable2, id, c.id(), true) == "trainable") end
filters.status = "all"
filters.level = "pet"
for _, id in ipairs(Visible()) do assert((addon.Requirement(c.record(), id) or 0) <= 9) end
filters.level = "all"
filters.pet = "all"
filters.tracked = true
assert(#Visible() == 2)
-- Combined: both tracked ranks are learned, so tracked + hunter unlearned is empty; the reason names that filter.
filters.hunter = "unlearned"
local ids, reason = addon.FilterRanks(c.record(), c.id())
assert(#ids == 0 and reason == "emptyHunter", tostring(reason))
filters.source = "trainer"; filters.hunter = "all"
assert(#addon.FilterRanks(c.record(), c.id()) == 1, "tracked + trainer")
filters.source = "all"; filters.tracked = false
filters.search = "zzzz"
ids, reason = addon.FilterRanks(c.record(), c.id())
assert(#ids == 0 and reason == "emptySearch")

-- 7. Page: table, empty reason, clear button, expansion listing every beast.
local view = c.core.AccountView
local definition = view._pages[addon.pageID]
env.SlashCmdList.YIBOHUNTERPETS()
c.flush()
assert(view.activePageID == addon.pageID)
assert(definition.lastError == nil, tostring(definition.lastError))
assert(FindText(env, addon.Text("emptySearch", "zzzz")), "empty reason shown")
local instance = view.frame.instances[addon.pageID]
local main = instance.mainFrame
assert(main.empty.clear:IsShown())
main.empty.clear.scripts.OnClick(main.empty.clear)
c.flush()
assert(filters.search == "" and not addon.FiltersActive())
assert(#main.entries > 152, "groups and ranks rendered")
addon.expandedRank = 1742
view:NotifyPageChanged(addon.pageID); c.flush()
assert(definition.lastError == nil, tostring(definition.lastError))
local beastRows = 0
for _, entry in ipairs(main.entries) do if entry.kind == "beast" then beastRows = beastRows + 1 end end
assert(beastRows == #cower.teachers, "every teaching beast listed: " .. beastRows)
main.scroll:SetVerticalScroll(main.entries[1].y)
local expandedFound = false
for _, entry in ipairs(main.entries) do
    if entry.kind == "beast" and entry.beast.id == 2042 then
        expandedFound = true
        main.scroll:SetVerticalScroll(math.max(0, entry.y - 100))
        local line = addon.BeastLine(entry.beast)
        assert(line:find("夜刃豹", 1, true) and line:find("Teldrassil", 1, true) and line:find(addon.Text("beastHere"), 1, true), line)
        assert(FindText(env, entry.beast.name), "beast name rendered in its own cell")
        assert(FindText(env, "Teldrassil · " .. addon.Text("beastHere")), "zone cell rendered")
    end
end
assert(expandedFound)
assert(FindText(env, addon.RankLabel(1742)), "rank row rendered")
assert(not FindText(env, addon.Text("mapMark")), "no Mark button without map add-ons")
assert(not FindText(env, addon.Text("mapTomTom")) and not FindText(env, addon.Text("mapWaypointUI")), "old two-button actions are gone")

-- Beast sub-table: aligned columns, stripes, hover, indented panel.
local colors0 = c.core.UITheme.Colors
local function Point(region)
    local point = region.points[1]
    return point and point[2], point and point[4] or 0
end
local beastRowsShown, stripes = {}, {}
for _, row in ipairs(main.pools.beast) do
    if row:IsShown() then beastRowsShown[#beastRowsShown + 1] = row end
end
assert(#beastRowsShown >= 2, "several beast rows rendered")
local nameX
for _, row in ipairs(beastRowsShown) do
    stripes[row.bgColor] = true
    assert(row.hover and not row.hover:IsShown(), "row hover overlay present and idle")
    assert(row.scripts.OnEnter and row.scripts.OnLeave, "whole row reacts to hover")
    assert(row.rule, "expanded rows carry the left pixel rule")
    local parent, x = Point(row)
    assert(parent == main.content and x == 16, "beast rows are indented under the rank: " .. tostring(x))
    assert(row.width < main.tableWidth, "beast panel is narrower than the table")
    local cellParent, cellX = Point(row.cells.name)
    assert(cellParent == row, "name cell anchored to its row")
    nameX = nameX or cellX
    assert(cellX == nameX, "name column aligned across rows")
    local zoneParent, zoneX = Point(row.cells.zone)
    assert(zoneParent == row and zoneX > cellX, "zone column after the name column")
    assert(not row.mark:IsShown(), "no Mark button without providers")
end
assert(stripes[colors0.row] and stripes[colors0.alternate], "beast rows use the Core zebra tokens")
-- Hover: overlay shown, Core tooltip with coordinate count and other ranks.
local shownTip
local nativeShowTooltip = c.core.UITheme.ShowTooltip
c.core.UITheme.ShowTooltip = function(self, owner, title, lines, anchor)
    local text = { title or "" }
    for _, line in ipairs(lines or {}) do
        if type(line) == "table" then text[#text + 1] = line.text or ((line.label or "") .. "=" .. (line.value or ""))
        else text[#text + 1] = line end
    end
    shownTip = table.concat(text, "\n")
    return nativeShowTooltip(self, owner, title, lines, anchor)
end
local hovered = beastRowsShown[1]
hovered.scripts.OnEnter(hovered)
assert(hovered.hover.shown, "hover overlay shown")
local tip = shownTip or ""
assert(tip:find(hovered.entry.name, 1, true), tip)
assert(tip:find(addon.Text("colBeastCoords") .. "=" .. addon.Text("beastCoordCount", math.floor(#hovered.entry.beast.coords / 2)), 1, true), tip)
hovered.scripts.OnLeave(hovered)
assert(not hovered.hover.shown, "hover overlay hidden on leave")
-- A beast teaching several ranks lists the others in its tooltip.
local multi
for _, row in ipairs(beastRowsShown) do
    if #(addon.TeachesOf(row.entry.id) or {}) > 1 then multi = row end
end
if multi then
    multi.scripts.OnEnter(multi)
    local text = shownTip or ""
    assert(text:find(addon.Text("beastAlsoTeaches"), 1, true), text)
    for _, id in ipairs(addon.TeachesOf(multi.entry.id)) do
        if id ~= 1742 then assert(text:find(addon.RankLabel(id), 1, true), "other rank listed: " .. id) end
    end
    multi.scripts.OnLeave(multi)
end
c.core.UITheme.ShowTooltip = nativeShowTooltip
-- Rank rows: zebra and hover; the track control follows the where column.
local rankStripes = {}
for _, row in ipairs(main.pools.rank) do
    if row:IsShown() then
        rankStripes[row.bgColor] = true
        assert(row.hover and row.scripts.OnEnter, "rank row hover")
        local _, trackX = Point(row.track)
        assert(trackX == main.columns.track.x + 2 and main.columns.track.x == main.columns.where.x + main.columns.where.w,
            "track control adjacent to the where column")
        assert(main.columns.track.x + main.columns.track.w == main.columns.total, "track is the last column")
    end
end
assert(rankStripes[colors0.row] and rankStripes[colors0.alternate], "rank rows use the Core zebra tokens")
assert(main.columns.total >= main.tableWidth - 8, "columns fill the table width")
-- Expanded panel toolbar and sub-table header.
local sortRow
for _, row in ipairs(main.pools.sort) do if row:IsShown() then sortRow = row end end
assert(sortRow and sortRow.rule and Point(sortRow) == main.content, "panel toolbar at the top of the expanded block")
assert(not sortRow.clearNav:IsShown(), "clear navigation hidden when nothing is placed")
assert(FindText(env, addon.Text("colBeastName")) and FindText(env, addon.Text("colBeastClass")), "sub-table header")
-- Pet column headers: two lines, slot then pet name and level, full text on hover.
local activeHeader = main.header.cells.active
assert(activeHeader.title.text == addon.Text("slotActive"))
assert(activeHeader.sub.text == addon.Text("petHeaderName", "Kitty", "11"), tostring(activeHeader.sub.text))
assert(activeHeader.sub.fontSize == c.core.UITheme.Font.assist, "second header line uses the assist font")
assert(activeHeader.tooltipLines and activeHeader.tooltipLines[1]:find("Kitty", 1, true), "full pet text in the header tooltip")
local subWidth = c.core.UITheme:MeasureText(c.core.UITheme.Font.assist, activeHeader.sub.text)
-- With spare width the second header line is shown in full; columns still fill the table.
local wide = view:BuildContext(definition, {})
wide.surfaceAvailableWidth = 1500
definition.Refresh(instance, wide)
assert(activeHeader.width >= subWidth, "pet header not truncated when space allows: " .. activeHeader.width .. "/" .. subWidth)
assert(main.columns.total >= main.tableWidth - 8 and main.tableWidth > main.columns.min, "wide table filled by the columns")
assert(main.columns.track.x == main.columns.where.x + main.columns.where.w, "track stays adjacent when wide")
view:NotifyPageChanged(addon.pageID); c.flush()
assert(definition.lastError == nil, tostring(definition.lastError))

-- Field verification applies to one source, independently of the selected hunter.
do
    local dustCloud = 1265899
    local label = "实测可教尘雾之云 1 级"
    local previousState = addon.HunterState(c.record(), dustCloud)
    addon.expandedRank = dustCloud
    view:NotifyPageChanged(addon.pageID); c.flush()
    for _, entry in ipairs(main.entries) do
        if entry.kind == "beast" then
            assert(entry.beast.verifiedTeaching == (entry.beast.id == 2322 and label or nil))
            if entry.beast.id == 2322 then
                main.scroll:SetVerticalScroll(math.max(0, entry.y - 100))
            end
        end
    end
    assert(FindText(env, "森林陆行鸟 · " .. label), "verified Foreststrider source shown in Where to learn")
    assert(addon.HunterState(c.record(), dustCloud) == previousState, "source evidence does not change hunter progress")
    addon.expandedRank = 1742
    view:NotifyPageChanged(addon.pageID); c.flush()
end

-- Filter persistence across a reload of the same account data.
filters.source = "wild"; filters.beastSort = "zone"
local saved = env.YiboHunterPetsForeverDB
view.frame:Hide()

-- 8. Tooltip: colours and the five settings.
c.setTarget("Creature-0-1-1-2-2042-ABC")
local colors = c.core.UITheme.Colors
env.UnitName = function(unit) if unit == "target" then return "夜刃豹" end return "Hunter" end
c.tooltip()
assert(saved.liveNames == nil or saved.liveNames.zhCN == nil or saved.liveNames.zhCN[2042] == nil, "matching name not recorded")
env.UnitName = function(unit) if unit == "target" then return "夜刃豹（新）" end return "Hunter" end
c.tooltip()
assert(saved.liveNames.zhCN[2042] == "夜刃豹（新）" and addon.BeastName(2042) == "夜刃豹（新）", "live name wins and is recorded")
env.UnitName = function(unit) if unit == "target" then return "夜刃豹" end return "Hunter" end
c.tooltip()
assert(saved.liveNames.zhCN[2042] == nil and addon.BeastName(2042) == "夜刃豹")
env.UnitName = function(unit) if unit == "target" then return nil end return "Hunter" end
local lines = c.tooltip()
assert(#lines == 2 and lines[1].text == addon.Text("tipLearned", addon.RankLabel(1742)) and Same(lines[1].color, colors.muted))
assert(lines[2].text == addon.Text("attack", 2) and Same(lines[2].color, colors.text))
c.setTarget("Creature-0-1-1-2-1997-ABC")
lines = c.tooltip()
assert(lines[1].text == addon.Text("tipTracked", addon.Text("tipLearned", addon.RankLabel(16828))) and Same(lines[1].color, colors.accent))
local tooltipSettings = saved.settings.tooltip
tooltipSettings.tracking = false
lines = c.tooltip()
assert(lines[1].text == addon.Text("tipLearned", addon.RankLabel(16828)) and Same(lines[1].color, colors.muted))
tooltipSettings.learned = false
lines = c.tooltip()
assert(#lines == 1 and lines[1].text == addon.Text("attack", 2))
tooltipSettings.attack = false
assert(#c.tooltip() == 0)
tooltipSettings.learned, tooltipSettings.attack, tooltipSettings.tracking = true, true, true
-- Unlearned (green) and unconfirmed (white) ranks.
local unlearnedNPC
for _, npc in ipairs(addon.Rank(17256).teachers) do unlearnedNPC = unlearnedNPC or npc end
c.setTarget("Creature-0-1-1-2-" .. unlearnedNPC .. "-ABC")
lines = c.tooltip()
assert(lines[1].text == addon.Text("tipUnlearned", addon.RankLabel(addon.TeachesOf(unlearnedNPC)[1])) and Same(lines[1].color, colors.success))
tooltipSettings.unlearned = false
assert(#c.tooltip() == 1)
tooltipSettings.unlearned = true
c.setTarget("Creature-0-1-1-2-99999-ABC")
assert(#c.tooltip() == 0, "non-catalog non-beast")
env.UnitCreatureFamily = function() return "Wolf" end
lines = c.tooltip()
assert(#lines == 1 and lines[1].text == addon.Text("attack", 2), "non-catalog beast: attack only")
env.UnitCreatureFamily = nil

-- Settings panel registered in the Core workbench and hosted without errors.
assert(definition.settings and definition.settings.CreateSettingsPanel)
view:ShowSettings(addon.pageID); c.flush()
local settingsMessages = table.concat(env.TEST_MESSAGES, "\n")
assert(not settingsMessages:find(c.core:Text("CORE.EMBEDDED_SETTINGS_CREATION_FAILED"), 1, true), settingsMessages)
assert(FindText(env, addon.Text("settingLearned")), "tooltip settings rendered")
-- Map section: no provider installed -> every checkbox disabled and marked "not installed".
assert(FindText(env, addon.Text("settingsMaps")), "map settings section rendered")
for _, key in ipairs(addon.MAP_PROVIDERS) do assert(db.settings.maps[key] == true, "provider default on: " .. key) end
local settingsHost
for _, frame in ipairs(env.TEST_FRAMES) do if frame.yiboHunterPetsSettings then settingsHost = frame.yiboHunterPetsSettings end end
assert(settingsHost, "settings panel hosted")
for key, check in pairs(settingsHost.mapChecks) do
    assert(check.enabled == false and not check:GetChecked(), "absent provider disabled: " .. key)
    assert(check.label.text:find(addon.Text("providerMissing", ""), 1, true), check.label.text)
    check.scripts.OnClick(check)
    assert(not check:GetChecked() and db.settings.maps[key] == true, "absent provider cannot be toggled")
end
view.frame:Hide()

-- 9. Second hunter, non-hunter, hover content.
local second = Client({ saved = saved, core = env.YiboCoreForeverDB, guid = "Player-R2-2", unitName = "Second" })
assert(second.id() ~= c.id() and second.record() and second.addon.Filters().source == "wild", "filters persisted")
assert(second.addon.Filters().beastSort == "zone")
second.addon.SetTracked(second.id(), 1742, "hunter")
local druid = Client({ saved = second.env.YiboHunterPetsForeverDB, core = second.env.YiboCoreForeverDB,
    guid = "Player-R2-3", unitName = "Druid", class = "DRUID" })
local druidDB = druid.env.YiboHunterPetsForeverDB
assert(druidDB.characters[druid.id()] == nil, "non-hunter has no record")
local hunters = 0
for _ in pairs(druidDB.characters) do hunters = hunters + 1 end
assert(hunters == 2)
assert(druid.env.SLASH_YIBOHUNTERPETS1 == "/ypt", "non-hunter can open the page")
assert(not druid.hasTooltipHook() or #druid.tooltip() == 0, "non-hunter: no tooltip lines")
local dview = druid.core.AccountView
druid.env.SlashCmdList.YIBOHUNTERPETS(); druid.flush()
local ddef = dview._pages[druid.addon.pageID]
assert(ddef.lastError == nil, tostring(ddef.lastError))
local dmain = dview.frame.instances[druid.addon.pageID].mainFrame
local selectable = {}
for _, option in ipairs(dmain.characterSelect.options) do selectable[option.value] = true end
assert(selectable[c.id()] and selectable[second.id()] and not selectable[druid.id()], "character selector lists hunters only")
assert(dmain.record ~= nil, "non-hunter views a hunter's record")
dview.frame:Hide()
assert(dview:ShowPreview(druid.addon.pageID, druid.env.Minimap))
druid.flush()
assert(ddef.lastError == nil, tostring(ddef.lastError))
local context = dview:BuildContext(ddef, { preview = true })
local ids = {}
for _, character in ipairs(context.characters) do ids[character.id] = true end
assert(ids[c.id()] and ids[second.id()] and not ids[druid.id()], "hover: tracked hunters only")
local hover = druid.addon.HoverLines(context)
local text = {}
for _, line in ipairs(hover) do text[#text + 1] = line.text end
text = table.concat(text, "\n")
for _, npc in ipairs(cower.teachers) do
    local entry = { id = npc, beast = druid.addon.Beast(npc), name = druid.addon.BeastName(npc), zone = druid.addon.MapName(druid.addon.Beast(npc).mapID) }
    assert(text:find(druid.addon.BeastName(npc), 1, true), "hover lists every cower beast: " .. npc)
end
assert(text:find(druid.addon.Text("hoverItem", druid.addon.RankLabel(16828), "Kitty", druid.addon.Text("stepDone")), 1, true), text)
assert(FindPrefix(druid.env, druid.addon.Text("hoverItem", druid.addon.RankLabel(1742), druid.addon.Text("hoverHunterTarget"), "")), "hover rendered")
local metrics = ddef.GetSurfaceMetrics(context)
local longest = 0
for _, line in ipairs(hover) do longest = math.max(longest, druid.core.UITheme:MeasureText(druid.core.UITheme.Font.body, line.text)) end
assert(metrics.naturalContentWidth >= longest, "hover width fits the longest line")
dview:HidePreview()
-- Empty hover: a single guide line.
local lonely = Client()
local lview = lonely.core.AccountView
local lcontext = lview:BuildContext(lview._pages[lonely.addon.pageID], { preview = true })
local lonelyLines = lonely.addon.HoverLines(lcontext)
assert(#lcontext.characters == 0 and #lonelyLines == 1 and lonelyLines[1].text == lonely.addon.Text("hoverEmpty"))
assert(lview:ShowPreview(lonely.addon.pageID, lonely.env.Minimap)); lonely.flush()
assert(lview._pages[lonely.addon.pageID].lastError == nil)
lview:HidePreview()

-- Character cleanup removes the record through Core.
assert(c.core.CharacterCleanup:GetOwners()[name] or c.core.CharacterCleanup._owners[name], "cleanup owner registered")

-- 10. Map add-ons: TomTom, WaypointUI, HandyNotes present.
-- TomTom mock follows TomTom/core/waypoints.lua: AddWaypoint returns a uid table
-- (an existing one for the same map/x/y/title), RemoveWaypoint(uid), IsValidWaypoint(uid).
local messages = {}
local tomtomStore = {}
local function TomKey(m, x, y, title) return table.concat({ m, x, y, title or "" }, ":") end
local tomtom = {}
function tomtom:AddWaypoint(m, x, y, opts)
    local key = TomKey(m, x, y, opts and opts.title)
    if tomtomStore[key] then return tomtomStore[key] end
    local uid = { m, x, y, title = opts and opts.title, from = opts and opts.from, persistent = opts and opts.persistent }
    tomtomStore[key] = uid
    return uid
end
function tomtom:WaypointExists(m, x, y, title) return tomtomStore[TomKey(m, x, y, title)] ~= nil end
function tomtom:IsValidWaypoint(uid)
    if type(uid) ~= "table" then error("UID is not a table") end
    return tomtomStore[TomKey(uid[1], uid[2], uid[3], uid.title)] == uid
end
function tomtom:RemoveWaypoint(uid)
    if type(uid) ~= "table" then error("UID is not a table") end
    tomtomStore[TomKey(uid[1], uid[2], uid[3], uid.title)] = nil
end
local function TomCount() local n = 0 for _ in pairs(tomtomStore) do n = n + 1 end return n end
-- The player's own waypoint, placed before ours: must survive Clear navigation.
local foreign = tomtom:AddWaypoint(1438, 0.5, 0.5, { title = "Player waypoint", from = "TomTom" })
-- WaypointUI mock follows WaypointUI/API.lua: Navigation.NewUserNavigation / GetUserNavigation / ClearUserNavigation.
local wuiState = { current = nil, cleared = 0 }
local navigations = {}
local wui = { Navigation = {
    NewUserNavigation = function(opts)
        navigations[#navigations + 1] = opts
        wuiState.current = { name = opts.name, mapID = opts.mapID, x = opts.x / 100, y = opts.y / 100 }
        return wuiState.current
    end,
    GetUserNavigation = function() return wuiState.current end,
    ClearUserNavigation = function() wuiState.current = nil; wuiState.cleared = wuiState.cleared + 1 end,
} }
local handy = { plugins = {} }
function handy:RegisterPluginDB(pluginName, handler)
    if self.plugins[pluginName] ~= nil then error(pluginName .. " is already registered by another plugin.") end
    self.plugins[pluginName] = handler
end
function handy:SendMessage(message, pluginName) messages[#messages + 1] = { message, pluginName } end
local maps = Client({ globals = { TomTom = tomtom, WaypointUIAPI = wui } })
local mAddon = maps.addon
local Maps = mAddon.Maps
assert(Maps.HasTomTom() and Maps.HasWaypointUI() and not Maps.HasHandyNotes())
local entry = mAddon.SortedBeasts(1742, "level")[1]
assert(Maps.AddTomTom(entry))
local mine = Maps.placed.tomtom[1]
assert(mine and mine ~= foreign and mine[1] == entry.beast.mapID and mine[2] == entry.beast.coords[1] / 100
    and mine[3] == entry.beast.coords[2] / 100)
assert(mine.title == entry.name and mine.persistent == false and mine.from == "YiboHunterPets")
assert(Maps.AddTomTom(entry) and #Maps.placed.tomtom == 1, "same spot twice is one placement")
-- A waypoint that TomTom already had (same spot and title, placed by someone else) is not adopted.
local foreignEntry = { name = "Player waypoint", beast = { mapID = 1438, coords = { 50, 50 } } }
assert(Maps.AddTomTom(foreignEntry) and #Maps.placed.tomtom == 1, "existing foreign waypoint not adopted")
assert(Maps.NavigateWaypointUI(entry))
assert(navigations[1].mapID == entry.beast.mapID and navigations[1].x == entry.beast.coords[1] and navigations[1].name == entry.name)
assert(Maps.PlacedCount() == 2, "one TomTom waypoint and our navigation: " .. Maps.PlacedCount())
-- Clear navigation: our uid and our navigation go, the player's waypoint stays.
assert(Maps.ClearPlaced() == 2)
assert(TomCount() == 1 and tomtom:IsValidWaypoint(foreign), "foreign TomTom waypoint survives")
assert(wuiState.current == nil and wuiState.cleared == 1, "our WaypointUI navigation cleared")
assert(Maps.PlacedCount() == 0)
-- WaypointUI navigation replaced by the player: never cleared by us.
assert(Maps.NavigateWaypointUI(entry))
wuiState.current = { name = "Player route", mapID = 1439, x = 0.1, y = 0.1 }
assert(Maps.PlacedCount() == 0, "replaced navigation is no longer ours")
Maps.ClearPlaced()
assert(wuiState.current and wuiState.current.name == "Player route" and wuiState.cleared == 1, "player navigation kept")
wuiState.current = nil
-- Waypoint Tracker stand-in: the same AddWaypoint/RemoveWaypoint shape (AddonBridge.lua).
local bridgeList = {}
maps.env.TomTom = {
    AddWaypoint = function(_, m, x, y, opts) local wp = { m = m, x = x, y = y, title = opts.title } bridgeList[#bridgeList + 1] = wp return wp end,
    RemoveWaypoint = function(_, uid)
        for index, wp in ipairs(bridgeList) do if wp == uid then table.remove(bridgeList, index) return true end end
    end,
    IsValidWaypoint = function(_, uid) for _, wp in ipairs(bridgeList) do if wp == uid then return true end end return false end,
}
bridgeList[1] = { m = 1, x = 0.2, y = 0.2, title = "Other addon" }
assert(Maps.AddTomTom(entry) and #bridgeList == 2)
assert(Maps.ClearPlaced() == 1 and #bridgeList == 1 and bridgeList[1].title == "Other addon", "bridge: only ours removed")
-- A waypoint the player already removed is not counted.
assert(Maps.AddTomTom(entry)); bridgeList[2] = nil
assert(Maps.PlacedCount() == 0)
maps.env.TomTom = tomtom
-- Late HandyNotes: registered on ADDON_LOADED, once.
maps.env.HandyNotes = handy
maps.event("ADDON_LOADED", "HandyNotes")
assert(mAddon.Maps.HasHandyNotes() and handy.plugins.YiboHunterPets)
mAddon.Maps.handyNotesRegistered = nil
maps.event("ADDON_LOADED", "HandyNotes")
assert(mAddon.Maps.HasHandyNotes(), "duplicate registration guarded")
local handler = handy.plugins.YiboHunterPets
local nodes = 0
for coord in handler:GetNodes2(1438, false) do nodes = nodes + 1 end
assert(nodes == 0, "nothing marked: no nodes")
local mview = maps.core.AccountView
maps.env.SlashCmdList.YIBOHUNTERPETS(); maps.flush()
local mmain = mview.frame.instances[mAddon.pageID].mainFrame
local clicked = false
assert(mmain.pools.rank.used < 40, "only rows near the viewport are laid out")
for _, item in ipairs(mmain.entries) do
    if item.kind == "rank" and item.id == 1742 then mmain.scroll:SetVerticalScroll(item.y) end
end
for _, row in ipairs(mmain.pools.rank) do
    if row:IsShown() and row.where.rankID == 1742 and row.where:IsShown() then row.where.scripts.OnClick(row.where); clicked = true end
end
maps.flush()
assert(clicked and mAddon.expandedRank == 1742, "expand through the row button")
for coord in handler:GetNodes2(1438, false) do nodes = nodes + 1 end
assert(nodes == 0, "expanding alone does not place a map layer")
-- One Mark button per beast, anchored to its own row inside the action column.
local markRow
for _, row in ipairs(mmain.pools.beast) do
    if row:IsShown() then
        assert(row.mark:IsShown(), "Mark shown with providers")
        local point = row.mark.points[1]
        assert(point[2] == row and point[1] == "LEFT" and point[3] == "LEFT", "Mark anchored to its row, not the page edge")
        local action = mmain.beastColumns.action
        assert(point[4] == maps.core.UITheme.Space.xs + action.x + maps.core.UITheme.Table.cellPadding, "Mark inside the action column")
        assert(action.x == mmain.beastColumns.class.x + mmain.beastColumns.class.w, "action column right after the data columns")
        assert(point[4] + row.mark.width <= row.width, "Mark within the row")
        markRow = markRow or row
    end
end
assert(markRow, "beast rows rendered with providers")
local function SortRow()
    for _, row in ipairs(mmain.pools.sort) do if row:IsShown() then return row end end
end
assert(not SortRow().clearNav:IsShown(), "nothing placed: clear navigation hidden")
-- Settings: only HandyNotes enabled -> Mark routes only to HandyNotes.
local mapSettings = maps.env.YiboHunterPetsForeverDB.settings.maps
mapSettings.tomtom, mapSettings.waypointui = false, false
markRow.mark.scripts.OnClick(markRow.mark); maps.flush()
assert(TomCount() == 1 and wuiState.current == nil, "disabled providers not used")
assert(Maps.shownRank == 1742 and messages[#messages][1] == "HandyNotes_NotifyUpdate" and messages[#messages][2] == "YiboHunterPets")
for coord in handler:GetNodes2(1438, false) do
    nodes = nodes + 1
    handler.OnEnter(maps.env.UIParent, 1438, coord)
end
handler.OnLeave()
assert(nodes > 0, "marked rank's beasts on the map")
assert(SortRow().clearNav:IsShown() and SortRow().clearNav.label.text == mAddon.Text("mapClearCount", 1), "count label 1")
-- All enabled: Mark goes to TomTom, WaypointUI and HandyNotes.
mapSettings.tomtom, mapSettings.waypointui = true, true
markRow.mark.scripts.OnClick(markRow.mark); maps.flush()
assert(TomCount() == 2 and wuiState.current and wuiState.current.name == markRow.entry.name, "all providers used")
assert(SortRow().clearNav.label.text == mAddon.Text("mapClearCount", 3), tostring(SortRow().clearNav.label.text))
assert(FindText(maps.env, mAddon.Text("mapClearCount", 3)), "count label rendered")
-- Clear navigation from the panel toolbar: ours removed, the player's waypoint stays.
local clearButton = SortRow().clearNav
clearButton.scripts.OnClick(clearButton); maps.flush()
assert(TomCount() == 1 and tomtom:IsValidWaypoint(foreign), "player's TomTom waypoint survives")
assert(wuiState.current == nil and Maps.shownRank == nil, "WaypointUI and HandyNotes layer cleared")
nodes = 0
for coord in handler:GetNodes2(1438, false) do nodes = nodes + 1 end
assert(nodes == 0, "HandyNotes layer empty after clear")
assert(not SortRow().clearNav:IsShown(), "clear navigation hidden again")
-- Every provider disabled in the settings: no Mark button.
mapSettings.tomtom, mapSettings.waypointui, mapSettings.handynotes = false, false, false
mview:NotifyPageChanged(mAddon.pageID); maps.flush()
for _, row in ipairs(mmain.pools.beast) do
    if row:IsShown() then assert(not row.mark:IsShown(), "no Mark button when every provider is off") end
end
mapSettings.tomtom, mapSettings.waypointui, mapSettings.handynotes = true, true, true
-- Settings panel: installed providers are enabled checkboxes bound to settings.maps.
mview:ShowSettings(mAddon.pageID); maps.flush()
local mapsHost
for _, frame in ipairs(maps.env.TEST_FRAMES) do if frame.yiboHunterPetsSettings then mapsHost = frame.yiboHunterPetsSettings end end
for key, check in pairs(mapsHost.mapChecks) do
    assert(check.enabled ~= false and check:GetChecked(), "installed provider enabled: " .. key)
    assert(not check.label.text:find(mAddon.Text("providerMissing", ""), 1, true))
end
mapsHost.mapChecks.tomtom.scripts.OnClick(mapsHost.mapChecks.tomtom)
assert(mapSettings.tomtom == false and not Maps.IsEnabled("tomtom"), "toggling a provider updates the setting")
mapsHost.mapChecks.tomtom.scripts.OnClick(mapsHost.mapChecks.tomtom)
assert(mapSettings.tomtom == true)
mview.frame:Hide()
assert(mview._pages[mAddon.pageID].lastError == nil, tostring(mview._pages[mAddon.pageID].lastError))
-- Errors inside map add-ons never escape.
maps.env.TomTom.AddWaypoint = function() error("boom") end
assert(Maps.AddTomTom(entry) == false)
maps.env.WaypointUIAPI.Navigation.GetUserNavigation = function() error("boom") end
assert(Maps.PlacedCount() == 0 and Maps.ClearPlaced() == 0)

-- 11. Reload restores everything without opening a window.
local restored = Client({ saved = saved, core = env.YiboCoreForeverDB })
local rRecord = restored.record()
assert(rRecord.tracked[16828].petNumber == 11 and rRecord.pets.stable[2].petNumber == 21)
assert(restored.addon.HunterState(rRecord, 2649) == "known" and restored.addon.HunterState(rRecord, 4187) == "known")

-- Old per-character data is absent; a nil or malformed DB starts clean.
local fresh = Client({ saved = { tracked = { [24545] = { petNumber = 4330144 } } } })
assert(fresh.env.YiboHunterPetsForeverDB.version == 1 and fresh.record())

-- Wrong target and old Core never write.
local wrong = Client({ project = 1 })
assert(wrong.env.YiboHunterPetsForeverDB == nil and not wrong.env.SLASH_YIBOHUNTERPETS1)
local old = Client({ api = 14 })
assert(old.env.YiboHunterPetsForeverDB == nil and not old.env.SLASH_YIBOHUNTERPETS1)
print("Forever Hunter Pets catalog, account storage, stable, filters, maps, hover and Tooltip passed")
