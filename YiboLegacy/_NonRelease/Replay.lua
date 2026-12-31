-- Run from the workspace root with Lua 5.1.
TEST_MESSAGES, TEST_TIMERS = {}, {}
dofile("_NonRelease/CoreForever/FrameFixture.lua")
dofile("_NonRelease/YiboLegacyForeverProbe/Samples/SavedVariables-L2-20261203.lua")

-- Controllable clock for C_Timer: timers are kept with their due time and run
-- in order by Advance(); GetTime follows the simulated clock.
local clock, timers = 1000, {}
function GetTime() return clock end
C_Timer = { After = function(delay, callback) timers[#timers + 1] = { at = clock + delay, fn = callback } end }
local function Advance(seconds)
    local target = clock + seconds
    while true do
        local nextIndex
        for index, timer in ipairs(timers) do
            if timer.at <= target and (not nextIndex or timer.at < timers[nextIndex].at) then nextIndex = index end
        end
        if not nextIndex then break end
        local timer = table.remove(timers, nextIndex)
        clock = math.max(clock, timer.at)
        timer.fn()
    end
    clock = target
end
local function PendingTimers() return #timers end

local samples = {}
for _, sample in ipairs(YiboLegacyForeverProbeDB.samples) do samples[sample.id] = sample end
local function value(result, index)
    return result and result.values and result.values[index or 1]
end
local function values(result)
    if result and result.values then return unpack(result.values, 1, result.n or 16) end
end

local current, definitions, staged, mode
local C = {}
local function UseSample(id, characterID)
    current, C.id = samples[id], characterID
    Constants.LegacyConsts = current.legacyConsts
    definitions = {}
    for _, row in ipairs(current.challenges) do definitions[row.achievementID] = row end
end

function GetCategoryList() return current.categories.order end
function GetCategoryInfo(id) return values(current.categories.rows[id].info) end
function GetCategoryNumAchievements(id, all)
    local category = current.categories.rows[id]
    return values(all and category.countsIncludeAll or category.counts)
end
function GetAchievementInfo(category, index)
    local id = current.categories.rows[category].achievementIDs[index]
    return values(definitions[id] and definitions[id].info)
end
function GetAchievementNumCriteria(id) return value(definitions[id].numCriteria) end
function GetAchievementCriteriaInfo(id, index) return values(definitions[id].criteria[index]) end
function UnitClass() return values(current.class) end
function UnitLevel() return value(current.level) end
function GetServerTime() return value(current.capturedAt) end

local treeNames = { [1187] = "professions", [1188] = "adventure", [1189] = "progression" }
local function Tree(id) return current.trees[treeNames[id]] end
C_GameRules = { GetActiveGameMode = function() return mode or value(current.gameMode) end }
C_Traits = {
    GetTraitCurrencyForAchievement = function(_, id) return values(definitions[id].legacyPoints) end,
    GetConfigIDByTreeID = function(id) return value(Tree(id).configID) end,
    ConfigHasStagedChanges = function() return staged == true end,
    GetMaxAvailableTraitCurrency = function(_, limited)
        return value(Tree(1188)[limited and "maxAvailableLimited" or "maxAvailableUnlimited"])
    end,
    GetTreeCurrencyInfo = function(_, id, excludeStaged)
        assert(excludeStaged == true)
        return value(Tree(id).currencyCommittedOnly)
    end,
    GetTreeNodes = function(id)
        local ids = {}
        for _, info in ipairs(Tree(id).nodes) do ids[#ids + 1] = value(info).ID end
        return ids
    end,
    GetNodeInfo = function(_, id)
        for treeID in pairs(treeNames) do
            for _, info in ipairs(Tree(treeID).nodes) do
                local node = value(info)
                if node.ID == id then return node end
            end
        end
    end,
}
C_MajorFactions = {
    GetCurrentRenownLevel = function() return value(current.renown.level) end,
    GetRenownLevels = function() return value(current.renown.levels) end,
    GetRenownRewardsForLevel = function(_, level)
        for index, row in ipairs(value(current.renown.levels)) do
            if row.level == level then return value(current.renown.rewards[index]) end
        end
    end,
}

local registrations = 0
local profs = {}
local locale, accountPage, entry, cleanup = {}, nil, nil, nil
local missingCapability, language, coreAPI = nil, "zh", 15
local core = {
    Target = { GetID = function() return "Forever" end },
    CheckAPIVersion = function(_, api) return api <= coreAPI end,
    IsInitialized = function() return true end,
    HasCapability = function(_, capability) return capability ~= missingCapability end,
    Capabilities = { Register = function() end },
    Client = { ReadPhysicalScreenSize = function() return 1920, 1080 end },
    Locale = {
        Register = function(_, _, language, messages) locale[language] = messages end,
        Get = function(_, _, key, ...) return string.format(assert(locale[language][key], key), ...) end,
        Bind = function(_, factory) return setmetatable({}, { __index = function(_, key) return factory()[key] end }) end,
    },
    Text = function(_, key) return key end,
    Characters = {
        GetCurrentID = function() return C.id end,
        FormatName = function(_, character) return character.name end,
        DisplayName = function(_, character) return character and character.name or "?" end,
    },
    DataDomains = { Get = function(_, id) return profs[id] end },
    CharacterCleanup = { RegisterOwner = function(_, _, definition) cleanup = definition; return true end },
    AccountView = {
        RegisterPage = function(_, _, definition) accountPage = definition; return true end,
        NotifyPageChanged = function() end,
        Toggle = function(_, id) assert(id == "legacy") end,
        -- Width helpers follow the Core contracts (API v5 / API v13 surface budget).
        GetScrollSurfaceWidth = function(_, context, parent) return context.surfaceAvailableWidth or parent:GetWidth() end,
        FitRepeatedColumnWidth = function(_, available, fixed, count, preferred, minimum)
            if count == 0 then return preferred end
            return math.max(minimum, math.min(preferred, (available - fixed) / count))
        end,
        GetColumnPage = function(_, _, _, columns, available, fixed, width)
            local capacity = math.max(1, math.floor((available - fixed) / width + 0.0001))
            local visible = {}
            for index = 1, math.min(#columns, capacity) do visible[index] = columns[index] end
            return visible, { page = 1, pages = math.max(1, math.ceil(#columns / capacity)), first = 1, last = #visible, total = #columns }
        end,
        UpdateColumnPager = function(_, _, _, _, info) pagerInfo = info end,
    },
    Entry = { RegisterBusinessEntry = function(_, _, definition) entry = definition; return true end },
    Events = { Register = function() end },
    RegisterAddon = function() registrations = registrations + 1; return true end,
}
YiboCore = core
-- Native class-icon atlas coordinates (FrameXML global) for the classes in the fixture roster.
CLASS_ICON_TCOORDS = { DRUID = { 0.75, 1, 0, 0.25 }, PALADIN = { 0, 0.25, 0.5, 0.75 }, ROGUE = { 0.5, 0.75, 0, 0.25 },
    WARRIOR = { 0, 0.25, 0, 0.25 } }
dofile("YiboCore/UI/Theme.lua")
dofile("YiboCore/UI/Input.lua")

local function Load(project)
    WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 18, project
    local addon = {}
    for path in io.lines("YiboLegacy/YiboLegacy_Forever.toc") do
        if path:match("%.lua$") then assert(loadfile("YiboLegacy/" .. path))("YiboLegacy", addon) end
    end
    return addon
end

local wrong = Load(19)
assert(not wrong.startup and not YiboLegacyForeverDB)
-- character-header-icon:1 also marks Core 0.8.0, whose Forever directory
-- registers new characters on a realmless client; older Core is refused.
for _, capability in ipairs({"profession-profile", "basic-input", "account-surface-budget", "adaptive-choice", "character-header-icon", "character-display-name"}) do
    missingCapability = capability
    local old = Load(18)
    old.startup:Fire("OnEvent", "PLAYER_LOGIN")
    assert(not YiboLegacyForeverDB and registrations == 0)
end
missingCapability = nil
-- An API14 Core (before adaptive-choice) stops before any save write.
coreAPI = 14
local old = Load(18)
old.startup:Fire("OnEvent", "PLAYER_LOGIN")
assert(not YiboLegacyForeverDB and registrations == 0)
coreAPI = 15
local addon = Load(18)
UseSample(9, "paladin")
addon.startup:Fire("OnEvent", "PLAYER_LOGIN")
assert(YiboLegacyForeverDB and SLASH_YIBOLEGACY1 == "/ylc" and entry.pageID == "legacy")
local events = addon.startup.events
for _, name in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED", "ACHIEVEMENT_EARNED",
    "CRITERIA_UPDATE", "PLAYER_LOGOUT" }) do assert(events[name], name) end

-- H1 / L2: the first read happens after the login burst, and an achievement
-- catalog that is not ready yet is retried with back-off.
local readyCatalog = GetCategoryList
local catalogReads = 0
GetCategoryList = function() catalogReads = catalogReads + 1; return {} end
addon.startup:Fire("OnEvent", "PLAYER_ENTERING_WORLD")
assert(not events.PLAYER_ENTERING_WORLD, "entering world captures once per session")
assert(addon.account == nil and catalogReads == 0, "capture waits for the debounce delay")
Advance(addon.CaptureQueue.DELAY)
assert(catalogReads == 1 and addon.account == nil and PendingTimers() == 1, "empty catalog schedules a retry")
Advance(addon.CaptureQueue.RETRY[1])
assert(catalogReads == 2 and PendingTimers() == 1, "second retry scheduled")
GetCategoryList = readyCatalog
Advance(addon.CaptureQueue.RETRY[2])
assert(addon.account and PendingTimers() == 0 and addon.CaptureQueue.retries == 0, "retry succeeds and stops")
local original = YiboLegacyForeverDB
assert(addon.CharacterSnapshot("paladin").traits.available == 1)
-- Retries are bounded: a catalog that never becomes ready stops after the
-- RETRY list and keeps the stored data.
GetCategoryList = function() catalogReads = catalogReads + 1; return {} end
catalogReads = 0
addon.startup:Fire("OnEvent", "ACHIEVEMENT_EARNED")
Advance(60)
assert(catalogReads == 1 + #addon.CaptureQueue.RETRY and PendingTimers() == 0, "at most 1 + #RETRY reads")
assert(addon.account and addon.CharacterSnapshot("paladin").traits.available == 1, "failed reads keep stored data")
GetCategoryList = readyCatalog

-- H1: the login CRITERIA_UPDATE burst (6-27 events) merges into one catalog read.
local accountReads, characterReads = 0, 0
local realAccount, realCharacter = addon.CaptureAccount, addon.CaptureCharacter
addon.CaptureAccount = function(...) accountReads = accountReads + 1; return realAccount(...) end
addon.CaptureCharacter = function(...) characterReads = characterReads + 1; return realCharacter(...) end
for _ = 1, 27 do
    addon.startup:Fire("OnEvent", "CRITERIA_UPDATE")
    assert(PendingTimers() <= 1, "a burst keeps one pending timer")
    Advance(0.1)
end
assert(accountReads == 0, "burst still pending while events keep arriving")
Advance(addon.CaptureQueue.DELAY)
assert(accountReads == 1 and characterReads == 1 and PendingTimers() == 0, "27 events -> one full capture")
-- A never-ending stream is still captured within MAX_WAIT.
accountReads = 0
for _ = 1, 100 do
    addon.startup:Fire("OnEvent", "CRITERIA_UPDATE")
    Advance(0.5)
end
assert(accountReads >= 1 and accountReads <= math.ceil(50 / addon.CaptureQueue.MAX_WAIT) + 1, "MAX_WAIT bounds a stream")
Advance(10)
-- Level and trait events only re-read the character layer...
accountReads, characterReads = 0, 0
addon.startup:Fire("OnEvent", "PLAYER_LEVEL_UP")
addon.startup:Fire("OnEvent", "TRAIT_CONFIG_UPDATED")
Advance(addon.CaptureQueue.DELAY)
assert(accountReads == 0 and characterReads == 1, "level/trait events: one character-layer read")
-- ...and a mixed burst is promoted to one full capture.
accountReads, characterReads = 0, 0
addon.startup:Fire("OnEvent", "PLAYER_LEVEL_UP")
addon.startup:Fire("OnEvent", "ACHIEVEMENT_EARNED")
addon.startup:Fire("OnEvent", "TRAIT_CONFIG_UPDATED")
Advance(addon.CaptureQueue.DELAY)
assert(accountReads == 1 and characterReads == 1, "mixed burst: one full capture")
-- The level read lands in the snapshot without a page open.
local levelBefore = addon.CharacterSnapshot("paladin").level
local realLevel = UnitLevel
UnitLevel = function() return levelBefore + 1 end
addon.startup:Fire("OnEvent", "PLAYER_LEVEL_UP")
Advance(addon.CaptureQueue.DELAY)
assert(addon.CharacterSnapshot("paladin").level == levelBefore + 1, "PLAYER_LEVEL_UP updates the level")
UnitLevel = realLevel
addon.startup:Fire("OnEvent", "PLAYER_LEVEL_UP")
Advance(addon.CaptureQueue.DELAY)
-- In combat the run waits for PLAYER_REGEN_ENABLED.
local realCombat = InCombatLockdown
InCombatLockdown = function() return true end
characterReads = 0
addon.startup:Fire("OnEvent", "PLAYER_LEVEL_UP")
Advance(addon.CaptureQueue.DELAY)
assert(characterReads == 0 and events.PLAYER_REGEN_ENABLED, "deferred in combat")
InCombatLockdown = realCombat
addon.startup:Fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(characterReads == 1 and not events.PLAYER_REGEN_ENABLED, "runs after combat")
addon.CaptureAccount, addon.CaptureCharacter = realAccount, realCharacter

-- H1: logout re-reads the character layer only, and an unavailable or empty
-- read never overwrites stored data (nor raises).
do
    local before = addon.CharacterSnapshot("paladin")
    local storedTraits, storedLevel = before.traits, before.level
    local lakeBefore = before.exploration[776][131]
    local saved = { GetAchievementNumCriteria, GetAchievementCriteriaInfo, C_MajorFactions.GetCurrentRenownLevel,
        UnitLevel, GetCategoryList }
    GetAchievementNumCriteria = function() error("achievement API unavailable at logout") end
    GetAchievementCriteriaInfo = nil
    C_MajorFactions.GetCurrentRenownLevel = function() return 0 end
    UnitLevel = function() return 0 end
    GetCategoryList = function() error("catalog must not be read at logout") end
    addon.startup:Fire("OnEvent", "PLAYER_LOGOUT")
    local after = addon.CharacterSnapshot("paladin")
    assert(after ~= before and after.level == storedLevel, "logout keeps the level when the read is empty")
    assert(after.traits == storedTraits and not after.traits.locked, "renown 0 at logout does not lock real traits")
    assert(after.exploration[776][131] == lakeBefore and next(after.exploration[776]), "exploration kept")
    GetAchievementNumCriteria, GetAchievementCriteriaInfo, C_MajorFactions.GetCurrentRenownLevel, UnitLevel, GetCategoryList =
        unpack(saved)
    -- Without any Legacy data loaded at all, logout is a silent no-op.
    local snapshotBefore = addon.CharacterSnapshot("paladin")
    local constants = Constants.LegacyConsts
    Constants.LegacyConsts = nil
    addon.startup:Fire("OnEvent", "PLAYER_LOGOUT")
    assert(addon.CharacterSnapshot("paladin") == snapshotBefore, "no constants: nothing written")
    Constants.LegacyConsts = constants
end
UseSample(10, "druid")
SlashCmdList.YIBOLEGACY()
assert(addon.Capture())
assert(addon.account.earned == 1 and #addon.account.challenges == 65 and #addon.account.rewards == 4)
assert(addon.CharacterSnapshot("druid").traits.spent == 1)
assert(addon.CharacterSnapshot("druid").traits.trees[2].nodes[1].id == 110301)
local byID = {}
for _, challenge in ipairs(addon.account.challenges) do byID[challenge.id] = challenge end
assert(addon.CharacterProgress(byID[61502], "druid") == 25)
assert(addon.CharacterProgress(byID[61502], "paladin") == nil)
local paladin, goal = addon.CharacterProgress(byID[62382], "paladin")
local druid, druidGoal = addon.CharacterProgress(byID[62382], "druid")
assert(paladin and druid and druid > paladin and goal == druidGoal)
local elwynn
for _, region in ipairs(byID[62382].regions) do if region.id == 776 then elwynn = region; break end end
assert(elwynn and #elwynn.areas == 12 and elwynn.mapID == 1429)
for _, region in ipairs(byID[62382].regions) do assert(region.mapID, region.name) end
local redridgeDate = assert(addon.account.byID[780].completedOn)
assert(redridgeDate.year == 2026 and redridgeDate.month == 12 and redridgeDate.day == 1)
local function CheckElwynn(id, expectedCount, crystalLakeMissing)
    local done, total, missing = addon.CharacterProgress(byID[62382], id, elwynn)
    assert(done == expectedCount and total == 12 and #missing == total - done)
    local hasLake = false
    for _, area in ipairs(missing) do if area.id == 131 then hasLake = true end end
    assert(hasLake == crystalLakeMissing)
end
CheckElwynn("druid", 7, true)
CheckElwynn("paladin", 3, false)
assert(addon.CharacterSnapshot("paladin").exploration[776][131] == true)
assert(addon.CharacterSnapshot("druid").exploration[776][131] == false)
assert(addon.CharacterProgress(byID[62024], "paladin") == nil)
profs.druid = { state = "known", data = { skillLineIDsAuthoritative = true, observedAt = 100, primaryProfessions = {
    [2] = { id = 165, skillLevel = 42 },
} } }
local skill, threshold = addon.CharacterProgress(byID[62024], "druid")
assert(skill == 42 and threshold == 150)
assert(addon.CharacterProgress(byID[62031], "druid") == nil)

staged = true
local committed = addon.CharacterSnapshot("druid").traits
assert(addon.Capture() and addon.CharacterSnapshot("druid").traits == committed)
staged = false
mode = 2
assert(addon.Capture() and addon.CharacterSnapshot("paladin") == nil)
mode = nil
assert(addon.Capture() and addon.CharacterSnapshot("paladin") ~= nil)

local characters = {{ id = "druid", class = "DRUID", name = "Druid" },
    { id = "paladin", class = "PALADIN", name = "Paladin" },
    { id = "rogue", class = "ROGUE", name = "Rogue" }}
local View, T = addon.View, addon.Text
local function S(key) return T("state_" .. key) end

-- Character rows (配点 / hover) and the page summary line.
local roster = View.CharacterRows(addon.account, characters)
assert(roster.earned == 1 and roster.total == 65 and roster.cap == 16)
assert(roster.rows[1].current and roster.rows[1].traits.spent == 1)
assert(roster.rows[2].scanned and roster.rows[2].traits.spent == 0)
assert(not roster.rows[3].scanned and not roster.rows[3].traits)
assert(View.Summary(addon.account) == T("pageSummary", 1, 65, 16, T("nextReward", 14)))

-- Category counts and sub-tabs (earned/total points).
local counts = View.CategoryCounts(addon.account)
assert(counts.all.total == 65 and counts.all.earned == 1 and counts.class.total == 27 and counts.class.earned == 1)
assert(counts.profession.total == 18 and counts.raid.total == 3 and counts.pvp.total == 12 and counts.adventure.total == 2)
assert(#View.SubTabList(addon.account) == 7)

local state = { showAll = false, query = "" }
local function FindRow(model, label)
    for _, row in ipairs(model.rows) do
        if (row.label and row.label:find(label, 1, true)) or (row.text and row.text:find(label, 1, true)) then return row end
    end
end

-- 全部: grouped bands, at most OVERVIEW_LIMIT rows per category followed by a
-- "另有 N 项" row that opens the category. No account-state column: pending
-- is the default, earned rows carry a suffix.
local overview = View.Overview(addon.account, characters, state)
local perBand, more, band, bands = {}, {}, nil, {}
for _, row in ipairs(overview.rows) do
    if row.kind == "band" then band = row.link; perBand[band] = 0; bands[band] = row
    elseif row.kind == "more" then assert(row.link == band); more[band] = row
    else perBand[band] = perBand[band] + 1; assert(not row.fixed) end
end
assert(View.OVERVIEW_LIMIT == 5 and overview.columns == nil)
assert(perBand.class == 5 and perBand.profession == 5 and overview.hidden > 0)
assert(more.class and more.class.text == T("moreInCategory", counts.class.pending - 5, T("class")))
assert(more.profession and not more.raid)
-- M2: raids are open. 全部 → 团本 is a normal category band with its three
-- challenges, each a single merged "账号条件 x/y" cell (boss criteria are
-- account readings; no per-character attribution).
assert(View.RAID_OPEN_AT == nil and View.RaidOpen == nil, "raid date gate removed")
assert(bands.raid and bands.raid.text == T("bandPending", T("raid"), counts.raid.pending) and not bands.raid.muted)
assert(perBand.raid == 3 and counts.raid.pending == 3)
local raidCriteria = 0
for _, row in ipairs(overview.rows) do
    if row.challenge and row.challenge.group == "raid" then
        assert(row.merged and not row.cells, "raid rows have no per-character cells")
        local total, done = #row.challenge.criteria, 0
        for _, criterion in ipairs(row.challenge.criteria) do if criterion.done then done = done + 1 end end
        if total > 1 then
            raidCriteria = raidCriteria + 1
            assert(row.merged.state == "conditionOpen" and row.merged.text == T("accountCriteria", done, total))
        else
            assert(row.merged.state == "unconfirmed")
        end
    end
end
assert(raidCriteria == 2, "海加尔峰 and 深穴 show account criteria x/y")
-- Another class's milestone is blank, not a dash.
for _, row in ipairs(overview.rows) do
    if row.cells and addon.ClassRule(row.challenge.id) then
        for id, cell in pairs(row.cells) do
            if cell.state == "na" then assert(cell.text == "", id) end
        end
    end
end
local leather = assert(FindRow(overview, "中级制皮"))
assert(leather.cells.druid.text == "42 / 150" and leather.cells.druid.nearest and leather.cells.paladin.state == "unscanned")
-- Real Core profile from the 0.1.0 client check: the paladin knows only mining.
profs.paladin = { state = "known", data = { skillLineIDsAuthoritative = true, observedAt = 101, primaryProfessions = {
    [1] = { id = 186, skillLevel = 3 },
} } }
overview = View.Overview(addon.account, characters, state)
leather = assert(FindRow(overview, "中级制皮"))
assert(leather.cells.paladin.state == "unlearned")
assert(leather.cells.rogue.state == "unscanned")
assert(not FindRow(overview, byID[61502].title))
local all = View.Overview(addon.account, characters, { showAll = true, query = View.Query(byID[61502].title) })
local earnedRow = FindRow(all, byID[61502].title)
assert(earnedRow.earned and earnedRow.label == T("earnedSuffix", byID[61502].title))

-- 职业: class × milestone grid, classes without characters stay visible.
local classes = View.Classes(addon.account, characters, { showAll = true, query = "" })
assert(#classes.rows == 9 and classes.columns[2] == T("milestone", 25))
local druidRow = FindRow(classes, View.ClassName("DRUID"))
assert(druidRow.fixed[2].state == "earned" and druidRow.fixed[3].text == "25 / 45")
local paladinRow = FindRow(classes, View.ClassName("PALADIN"))
assert(paladinRow.fixed[2].text == "6 / 25")
local rogueRow = FindRow(classes, View.ClassName("ROGUE"))
assert(rogueRow.fixed[1].state == "unscanned" and rogueRow.fixed[2].state == "unscanned")
local warriorRow = FindRow(classes, View.ClassName("WARRIOR"))
assert(warriorRow.fixed[1].state == "noCharacter" and warriorRow.fixed[2].state == "pending")

-- 专业: one row per profession, account pips + each character's skill.
local professions = View.Professions(addon.account, characters, state)
assert(#professions.rows == 6)
local leatherRow = FindRow(professions, T("prof2945"))
assert(#leatherRow.fixed[1].pips == 3 and leatherRow.fixed[1].pips[1] == "next")
assert(leatherRow.cells.druid.text == "42 / 150" and leatherRow.cells.paladin.state == "unlearned")
assert(leatherRow.cells.rogue.state == "unscanned")
assert(FindRow(professions, T("prof2937")).cells.druid.state == "unlearned")
-- L4: profession progress comes from the Core profile for every character,
-- so 全部 and 专业 agree also for a character without a Legacy snapshot.
assert(addon.CharacterSnapshot("rogue") == nil)
profs.rogue = { state = "known", data = { skillLineIDsAuthoritative = true, observedAt = 102, primaryProfessions = {
    [1] = { id = 165, skillLevel = 60 },
} } }
local rogueAll = assert(FindRow(View.Overview(addon.account, characters, state), "中级制皮")).cells.rogue
local rogueProf = FindRow(View.Professions(addon.account, characters, state), T("prof2945")).cells.rogue
assert(rogueAll.state == "progress" and rogueAll.text == "60 / 150", "全部 reads the Core profile")
assert(rogueProf.state == rogueAll.state and rogueProf.text == rogueAll.text, "全部 and 专业 agree")
profs.rogue = nil
assert(FindRow(View.Overview(addon.account, characters, state), "中级制皮").cells.rogue.state == "unscanned")
-- M4: inside one render context each character's Core profile is read once.
local profileReads = 0
local realGet = core.DataDomains.Get
core.DataDomains.Get = function(self, id, domain) profileReads = profileReads + 1; return realGet(self, id, domain) end
View.Overview(addon.account, characters, state)
local unscoped = profileReads
profileReads = 0
View.Render(addon.account, View.Overview, addon.account, characters, state)
assert(unscoped > #characters and profileReads == #characters, "render context caches profession profiles")
profileReads = 0
View.Render(addon.account, function()
    View.Overview(addon.account, characters, state)
    View.Professions(addon.account, characters, state)
    assert(View.Rewards(addon.account) == View.Rewards(addon.account), "rewards built once per refresh")
    assert(View.CategoryCounts(addon.account) == View.CategoryCounts(addon.account), "counts built once per refresh")
end)
assert(profileReads == #characters and View.render == nil)
core.DataDomains.Get = realGet

-- 冒险: region comparison and inline missing locations for one character.
C_Map.GetMapArtLayers = function(id)
    if id == 1429 then return { { layerWidth = 400, layerHeight = 320, tileWidth = 256, tileHeight = 256 } } end
end
C_Map.GetMapArtLayerTextures = function(id, layer)
    assert(id == 1429 and layer == 1)
    return { 11001, 11002, 11003, 11004 }
end
local adventure = View.Adventure(addon.account, characters, { showAll = false, query = "艾尔文森林" })
local elwynnRow = assert(FindRow(adventure, "艾尔文森林"))
assert(elwynnRow.label == T("regionLabel", elwynn.name, 12))
assert(elwynnRow.cells.druid.text == T("progress", 7, 12) and elwynnRow.cells.paladin.text == T("progress", 3, 12))
assert(elwynnRow.cells.druid.nearest and not elwynnRow.cells.paladin.nearest)
assert(elwynnRow.cells.rogue.state == "unscanned" and not FindRow(adventure, "赤脊山"))
local expanded = View.Adventure(addon.account, characters, { showAll = false, query = "艾尔文森林",
    expanded = { region = 776, character = "druid" } })
local detail
for _, row in ipairs(expanded.rows) do if row.kind == "detail" then detail = row end end
assert(detail and detail.locations:find("水晶湖", 1, true) and detail.text:find("Druid", 1, true))
assert(detail.mapArt.textures[4] == 11004 and detail.summary == T("explorationRemaining", 7, 12, 5))
local paladinDetail = View.Adventure(addon.account, characters, { showAll = false, query = "艾尔文森林",
    expanded = { region = 776, character = "paladin" } })
for _, row in ipairs(paladinDetail.rows) do if row.kind == "detail" then assert(not row.locations:find("水晶湖", 1, true)) end end
local lord = FindRow(View.Adventure(addon.account, characters, state), byID[62054].title)
-- No per-character data: a single merged cell instead of one per character.
assert(lord and lord.merged and not lord.cells)

-- 地下城 / 团本 / PvP: account readings only, never fabricated per character,
-- and no character columns repeating "进度待确认".
local dungeons = View.Dungeons(addon.account, characters, state)
local wailing = assert(FindRow(dungeons, "哀嚎洞穴"))
assert(wailing.fixed[1].state == "conditionOpen" and not wailing.merged and not wailing.cells and #dungeons.characters == 0)
-- 团本 (open since 12-10): bands with account criteria x/y, each boss as an
-- account condition row, no notice row and no "未开放" anywhere.
local raids = View.Raids(addon.account, characters, state)
assert(raids.rows[1].kind == "band" and #raids.characters == 0 and raids.footer == T("raidFooter"))
local hyjal = assert(FindRow(raids, byID[62034].title))
local hyjalDone = 0
for _, criterion in ipairs(byID[62034].criteria) do if criterion.done then hyjalDone = hyjalDone + 1 end end
assert(hyjal.text == T("checklistBand", byID[62034].title, S("pending"), hyjalDone, #byID[62034].criteria))
for _, row in ipairs(raids.rows) do
    assert(row.kind ~= "notice" and not row.muted)
    if row.kind == "row" then
        local state = row.fixed[1].state
        assert(not row.merged and (state == "conditionOpen" or state == "conditionDone" or state == "pending"))
    end
end
assert(View.ChallengeCell(byID[62034], characters[1]).state == "unconfirmed")
local pvp = View.PvP(addon.account, characters, state)
local valley = assert(FindRow(pvp, byID[62046].title))
assert(#pvp.columns == 1 and #pvp.characters == 0)
assert(valley.fixed[1].text == "0 / 42000" and not valley.merged)
assert(FindRow(pvp, byID[62041].title).fixed[1].state == "na")

-- 配点: unscanned characters are greyed and carry no nodes.
local traits = addon.Panels.TraitsModel(addon.account, characters)
assert(traits.dimColumns.rogue and not traits.dimColumns.druid)
assert(traits.rows[1].cells.druid.text == T("usedAvailable", 1, 0) and traits.rows[1].cells.paladin.nearest)
local adventureTree = FindRow(traits, T("adventure"))
-- Spent nodes are structured (icon + name + rank pips), not text lines.
local druidNodes = adventureTree.cells.druid.nodes
assert(druidNodes and #druidNodes == 1 and druidNodes[1].text:find("1/5", 1, true))
assert(druidNodes[1].rank == 1 and druidNodes[1].maxRanks == 5)
-- The L2 sample has no entry/definition reads: no spell, so no icon is drawn
-- (never a placeholder). The spell path is covered with synthetic reads below.
assert(druidNodes[1].icon == nil and druidNodes[1].spell == nil)
-- A scanned character with an empty tree says so; unscanned stays a dash.
assert(adventureTree.cells.paladin.state == "na" and adventureTree.cells.paladin.text == T("treeEmpty"))
assert(adventureTree.cells.rogue.state == "na" and adventureTree.cells.rogue.text == S("na"))
assert(adventureTree.height >= addon.Panels.NODE_HEIGHT + 8)
assert(traits.rows[#traits.rows].cells.rogue.text == T("loginToScan"))
-- Synthetic entry → definition → spell reads (values marked synthetic) feed
-- the node icon and name; nothing is invented when a read is missing.
C_Traits.GetEntryInfo = function(_, entryID) return { definitionID = entryID + 900000 } end
C_Traits.GetDefinitionInfo = function(definitionID) return { spellID = definitionID - 900000 + 1 } end
C_Spell = { GetSpellName = function(id) return "SyntheticTrait" .. id end, GetSpellTexture = function(id) return 7000000 + id end }
assert(addon.Capture())
local spellNode = FindRow(addon.Panels.TraitsModel(addon.account, characters), T("adventure")).cells.druid.nodes[1]
assert(spellNode.spell and spellNode.icon == 7000000 + spellNode.spell and spellNode.text:find("SyntheticTrait", 1, true))
C_Traits.GetEntryInfo, C_Traits.GetDefinitionInfo, C_Spell = nil, nil, nil
assert(addon.Capture())

-- 奖励: thresholds 15/25/40/55 from the native track, cap stated separately.
local rewards = View.Rewards(addon.account)
assert(#rewards.marks == 4 and rewards.marks[1].level == 15 and rewards.nextRemaining == 14)
assert(rewards.table.rows[1].fixed[2].text == T("pointsLeft", 14) and rewards.table.footer:find("16", 1, true))

-- Hover: per-character traits, closest comparable challenge, pending counts.
local hover = View.Hover(addon.account, { characters[1], characters[2] })
assert(hover.title:find("14", 1, true) and hover.rows[1].traitsText == T("hoverTraits", 1, 16, 0))
assert(hover.rows[1].closest ~= S("na") and hover.rows[2].closest ~= S("na"))
assert(hover.pending:find(T("raid") .. " 3", 1, true))

-- M1: a schema-1 snapshot captured while Legacy was locked (traits.locked)
-- must not say "未解锁" once the account has earned points; it is shown as
-- "可能已过期 / 登录该角色后更新" until that character logs in again.
do
    local mode = addon.account.mode
    YiboLegacyForeverDB.characters.oldpal = { [mode] = { capturedAt = 1, class = "PALADIN", level = 3, exploration = {},
        traits = { locked = true, spent = 0, available = 0, trees = {} } } }
    local oldpal = { id = "oldpal", class = "PALADIN", name = "OldPal" }
    local board = addon.Panels.TraitsModel(addon.account, { oldpal })
    assert(board.rows[1].cells.oldpal.state == "staleLocked" and board.rows[1].cells.oldpal.text == S("staleLocked"))
    assert(board.rows[#board.rows].cells.oldpal.text == T("loginToUpdate"))
    for _, row in ipairs(board.rows) do
        local cell = row.cells.oldpal
        assert(cell.state ~= "locked" and cell.text ~= S("locked"), "no 未解锁 after the account unlocked")
    end
    local oldHover = View.Hover(addon.account, { oldpal })
    assert(oldHover.rows[1].traitsText == S("staleLocked") and oldHover.rows[1].stale)
    -- While the account itself is still locked the same snapshot is accurate.
    local unlocked = addon.account.earned
    addon.account.earned = 0
    assert(addon.Panels.TraitsModel(addon.account, { oldpal }).rows[1].cells.oldpal.state == "locked")
    addon.account.earned = unlocked
    -- Unlocked snapshot taken before the account earned more points: muted
    -- "可能已过期" next to the scan time; a current one stays plain.
    YiboLegacyForeverDB.characters.oldpal[mode].traits = { spent = 0, available = 0, trees = {}, capturedAt = 1,
        accountEarned = 0 }
    local stamp = addon.Panels.TraitsModel(addon.account, { oldpal }).rows
    stamp = stamp[#stamp].cells.oldpal
    assert(stamp.state == "stale" and stamp.text:find(T("staleAt", ""), 1, true), "stale scan time hint")
    assert(View.Hover(addon.account, { oldpal }).rows[1].stale)
    local fresh = addon.Panels.TraitsModel(addon.account, { characters[1] }).rows
    assert(fresh[#fresh].cells.druid.state == "text" and not addon.TraitsStale(addon.CharacterSnapshot("druid").traits, addon.account))
    assert(addon.CharacterSnapshot("druid").traits.accountEarned == addon.account.earned)
    YiboLegacyForeverDB.characters.oldpal = nil
end

-- L3: a region added to the client after a character's last capture is not
-- "未采集" for the whole cell: known places still count and the summary says
-- how many were not scanned. A capture without the explorer keeps the stored
-- exploration instead of wiping it.
do
    local explorer = addon.account.byID[62382]
    local newRegion = { id = 99001, name = "新地区", parentName = elwynn.parentName, completed = false, areas = {} }
    for index = 1, 4 do
        local area = { region = 99001, id = 99100 + index, name = "新地点" .. index }
        newRegion.areas[index] = area
        explorer.areas[#explorer.areas + 1] = area
    end
    table.insert(explorer.regions, newRegion)
    local cell = View.ChallengeCell(explorer, characters[1])
    local regionCell = assert(FindRow(View.Adventure(addon.account, characters,
        { showAll = false, query = "新地区" }), "新地区")).cells.druid
    assert(regionCell.state == "unscanned", "a region with no reading at all is unscanned")
    assert(cell.state == "progress" and cell.unknown == 4 and cell.total == #explorer.areas, "explorer total keeps the new places")
    assert(View.ExplorationSummary(cell) == T("explorationRemainingUnknown", cell.done, cell.total, cell.remaining, 4))
    for _, area in ipairs(cell.missing or {}) do assert(area.region ~= 99001) end
    -- Partially read region (two places stored): counted, the rest named.
    local snapshot = addon.CharacterSnapshot("druid")
    snapshot.exploration[99001] = { [99101] = true, [99102] = false }
    local partial = View.Adventure(addon.account, characters, { showAll = false, query = "新地区",
        expanded = { region = 99001, character = "druid" } })
    local partialCell = FindRow(partial, "新地区").cells.druid
    assert(partialCell.done == 1 and partialCell.total == 4 and partialCell.unknown == 2)
    for _, row in ipairs(partial.rows) do
        if row.kind == "detail" then
            assert(row.summary == T("explorationRemainingUnknown", 1, 4, 3, 2) and row.locations == "新地点2")
        end
    end
    snapshot.exploration[99001] = nil
    table.remove(explorer.regions)
    for _ = 1, 4 do table.remove(explorer.areas) end
    -- A capture whose catalog lacks the explorer keeps the stored exploration.
    local stored = addon.CharacterSnapshot("druid").exploration
    local storedCount = 0
    for _ in pairs(stored) do storedCount = storedCount + 1 end
    local realInfo = GetAchievementInfo
    GetAchievementInfo = function(category, index)
        local values = { realInfo(category, index) }
        if values[1] == 62382 then return nil end
        return unpack(values, 1, 16)
    end
    assert(addon.Capture() and addon.account.byID[62382] == nil)
    local kept = addon.CharacterSnapshot("druid").exploration
    local keptCount = 0
    for _ in pairs(kept) do keptCount = keptCount + 1 end
    assert(keptCount == storedCount and keptCount > 0 and kept[776][131] == false, "exploration not wiped")
    GetAchievementInfo = realInfo
    assert(addon.Capture() and addon.account.byID[62382])
end

-- L6: map-art layer sizes that are not numbers are treated as missing art.
do
    local realLayers = C_Map.GetMapArtLayers
    C_Map.GetMapArtLayers = function() return { { layerWidth = nil, layerHeight = "x", tileWidth = 256, tileHeight = 256 } } end
    assert(addon.ExplorationMapArt(1429) == nil)
    C_Map.GetMapArtLayers = realLayers
    assert(addon.ExplorationMapArt(1429).textures[4] == 11004)
end

-- Search covers titles, criteria and region names.
assert(View.MatchChallenge(byID[62031], View.Query(" 哀嚎洞穴 ")))
assert(View.MatchChallenge(byID[62382], "艾尔文森林") and not View.MatchChallenge(byID[62024], "艾尔文森林"))

-- Rendered Core page: sibling layout (header line, category choice, toolbar,
-- one table); no custom character column anywhere.
local view = CreateFrame("Frame", nil, UIParent)
view:SetSize(1100, 620)
accountPage.Create(view)
local function Render(preview, list, width)
    accountPage.Refresh(view, { characters = list or characters, preview = preview,
        surfaceAvailableWidth = width or 1100, surfaceAvailableHeight = 620 })
end
local function Rows(grid)
    local found = {}
    for _, row in ipairs(grid.rows) do if row.shown then found[#found + 1] = row end end
    return found
end
local function FindRendered(grid, text)
    for _, row in ipairs(Rows(grid)) do
        if (row.label.shown and (row.label:GetText() or ""):find(text, 1, true))
            or (row.text.shown and (row.text:GetText() or ""):find(text, 1, true)) then return row end
    end
end
local function Top(frame) return -select(5, frame:GetPoint(1)) end
local function Choose(group)
    for _, button in ipairs(view.category.buttons) do
        if button.option and button.option.value == group then button:Fire("OnClick"); return end
    end
    error("category tab missing: " .. group)
end
local function ShownHeaders()
    local count = 0
    for _, header in ipairs(view.grid.headerCells) do if header.shown then count = count + 1 end end
    return count
end
Render(false)
assert(view.main:IsShown() and not view.hover:IsShown())
assert(view.roster == nil and addon.Roster == nil, "custom roster column removed")
-- Header line: three business tabs, summary inline, refresh at the right.
local tabCount = 0
for _ in pairs(view.tabs.buttons) do tabCount = tabCount + 1 end
assert(tabCount == 3 and view.tabs.buttons.challenges and view.tabs.buttons.points and view.tabs.buttons.rewards)
assert(view.summaryInline and view.summary:GetText() == T("pageSummary", 1, 65, 16, T("nextReward", 14)))
assert(Top(view.tabs) == Top(view.summary) and view.refresh:GetPoint(1) == "TOPRIGHT")
-- Category row below the header (Core adaptive choice in tab mode), then the
-- toolbar (search, 待获点/全部, 仅看当前角色), then the table.
assert(view.category:GetMode() == "tabs" and view.category.tabs:IsShown() and not view.category.dropdown:IsShown())
do
    local main, sub = view.tabs.buttons.challenges, view.category.buttons[1]
    assert(view.tabs.activeGap:IsShown() and not main.viewMarker:IsShown())
    assert(sub.label:GetText() == T("subTab", T("allCategories"), 1, 65))
    assert(sub.viewMarker:IsShown() and view.filterButtons[1].viewMarker:IsShown())
    for i, channel in ipairs(core.UITheme.Colors.accent) do
        assert(main.label.textColor[i] == channel and sub.label.textColor[i] == channel)
    end
end
assert(view.category.buttons[3].label:GetText() == T("subTab", T("profession"), 0, 18))
assert(Top(view.category) > Top(view.tabs) and Top(view.toolbar) > Top(view.category) and Top(view.grid) > Top(view.toolbar))
assert(view.search:IsShown() and view.filterButtons[1]:IsShown() and view.onlyCurrentBox:IsShown())
assert(view.filterButtons[1].state == "selected" and view.filterButtons[2].state == "default")
-- 挑战·全部: challenge label + one Core column per character, no account column.
assert(FindRendered(view.grid, "中级制皮"))
-- Native challenge icon before the label; category bands carry an icon too.
local leatherRendered = FindRendered(view.grid, "中级制皮")
assert(leatherRendered.icon.shown and leatherRendered.icon:GetTexture() == byID[62024].icon and byID[62024].icon ~= nil)
assert(FindRendered(view.grid, T("bandPending", T("profession"), 18)).icon.shown)
-- Class-coloured character headers carry Core's class icon (character-header-icon:1).
local classHeaders = 0
for _, header in ipairs(view.grid.headerCells) do
    if header.shown and header.classIcon and header.classIcon.shown then classHeaders = classHeaders + 1 end
end
assert(classHeaders == #characters, "every character header has its class icon")
-- Progress cells: accent bar, amber on the closest character.
local leatherCell
for _, cell in ipairs(leatherRendered.cells) do if cell.shown and cell.text:GetText() == "42 / 150" then leatherCell = cell end end
assert(leatherCell and leatherCell.bar.shown and leatherCell.marker.shown)
assert(#view.grid.layout.fixed == 0 and #view.grid.layout.characters == #characters)
assert(ShownHeaders() == 1 + #characters)
-- Category headers are Core section rows: whole row opens the category, no button.
local professionBand = assert(FindRendered(view.grid, T("bandPending", T("profession"), 18)))
assert(professionBand.link == nil and professionBand.chevron.shown and professionBand.action)
local moreRow = assert(FindRendered(view.grid, T("moreInCategory", counts.profession.pending - 5, T("profession"))))
assert(moreRow.action)
professionBand:Fire("OnClick")
Render(false)
assert(view.sub == "profession" and view.category:GetValue() == "profession" and FindRendered(view.grid, T("prof2945")))
-- Native challenge detail opens from a challenge row once Legacy is unlocked.
local opened
ShowLegacyChallenge = function(id, close) assert(close == false); opened = id end
Choose("all")
Render(false)
FindRendered(view.grid, "中级制皮"):Fire("OnClick")
assert(opened == 62024)
-- Adventure: search, then expand one character's missing locations inline.
Choose("adventure")
view.search:SetValue("艾尔文森林")
Render(false)
local elwynnRendered = assert(FindRendered(view.grid, "艾尔文森林"))
local druidCell
for _, cell in ipairs(elwynnRendered.cells) do
    if cell.shown and cell.tooltipTitle == View.Name(characters[1]) then druidCell = cell end
end
assert(druidCell and not druidCell.marker.shown and druidCell.text:GetText() == "")
assert(not druidCell.barBack.shown and druidCell.bar.shown and druidCell.bar:GetHeight() == 4)
assert(druidCell.bar:GetPoint(1) == "LEFT" and druidCell.bar:GetWidth() < druidCell:GetWidth())
assert(druidCell.tooltipLines[1] == T("explorationRemaining", 7, 12, 5) and druidCell.tooltipLines[2] == T("expand"))
druidCell:Fire("OnClick")
Render(false)
local detailPanel = view.grid.detail
assert(detailPanel:IsShown() and detailPanel.locations:GetText():find("水晶湖", 1, true))
assert(detailPanel.tiles[4]:IsShown() and detailPanel.tiles[4]:GetTexture() == 11004)
assert(detailPanel.allPoints:GetHeight() >= detailPanel.tiles[1]:GetHeight() + detailPanel.tiles[3]:GetHeight())
local wideMapX, wideMapY = select(4, detailPanel.tiles[1]:GetPoint(1))
Render(false, nil, 420)
local narrowMapX, narrowMapY = select(4, detailPanel.tiles[1]:GetPoint(1))
assert(narrowMapX < wideMapX and narrowMapY < wideMapY and detailPanel.tiles[4]:IsShown())
Render(false)
druidCell:Fire("OnClick")
Render(false)
assert(not detailPanel:IsShown())
view.search:SetValue("奥特兰克山脉")
Render(false)
local alteracRendered = assert(FindRendered(view.grid, "奥特兰克山脉"))
local paladinCell
for _, cell in ipairs(alteracRendered.cells) do
    if cell.shown and cell.tooltipTitle == View.Name(characters[2]) then paladinCell = cell end
end
assert(paladinCell and not paladinCell.barBack.shown and paladinCell.bar:GetHeight() == 2 and not paladinCell.marker.shown)
assert(paladinCell.tooltipLines[1] == T("explorationRemaining", 0, 15, 15))
paladinCell:Fire("OnClick")
Render(false)
assert(detailPanel:IsShown() and not detailPanel.tiles[1]:IsShown())
assert(detailPanel.summary:GetText() == T("explorationRemaining", 0, 15, 15))
view.search:SetValue("")
-- Pending/all toggle persists inside the challenge tab.
Choose("class")
Render(false)
assert(not view.showAll and FindRendered(view.grid, View.ClassName("WARRIOR")))
view.filterButtons[2]:Fire("OnClick")
Render(false)
assert(view.showAll and view.filterButtons[2].state == "selected" and FindRendered(view.grid, View.ClassName("WARRIOR")))
-- 职业 compares by class rows, so it has no character columns or scope box.
assert(#view.grid.layout.characters == 0 and not view.onlyCurrentBox:IsShown())
view.filterButtons[1]:Fire("OnClick")
Render(false)
assert(not view.showAll)
-- 地下城 / PvP: account pages without character columns.
Choose("dungeon")
Render(false)
assert(#view.grid.layout.characters == 0 and ShownHeaders() == 2 and not view.onlyCurrentBox:IsShown())
-- Header frames are pooled: the fixed columns now occupy frames that drew a
-- character (with its class icon) on the previous tab. No stale icon remains.
for _, header in ipairs(view.grid.headerCells) do
    assert(not (header.shown and header.classIcon and header.classIcon.shown), "plain header keeps no class icon")
end
Choose("raid")
Render(false)
assert(FindRendered(view.grid, byID[62034].title) and #view.grid.layout.characters == 0)
assert(view.grid.footer:GetText() == T("raidFooter") and not view.onlyCurrentBox:IsShown())
-- Rendered 全部: the 团本 band opens the category like every other band.
Choose("all")
Render(false)
local raidRendered = assert(FindRendered(view.grid, T("bandPending", T("raid"), 3)))
assert(raidRendered.action and raidRendered.chevron.shown)
raidRendered:Fire("OnClick")
Render(false)
assert(view.sub == "raid")
-- Repeated refreshes keep a bounded anchor list on the Core gutter-bound scroll.
assert(#view.grid.scroll._yiboGutterPoints == 2)
-- 配点: the 已用/可用 row is the only place spent points appear (no duplicate panel).
view.tabs.buttons.points:Fire("OnClick")
Render(false)
assert(not view.category:IsShown() and view.toolbar:IsShown() and not view.search:IsShown())
assert(view.onlyCurrentBox:IsShown() and #view.grid.layout.characters == #characters)
assert(FindRendered(view.grid, T("adventure")))
local spentRows = 0
for _, row in ipairs(Rows(view.grid)) do
    for _, cell in ipairs(row.cells) do
        if cell.shown and (cell.text:GetText() or ""):find(T("usedAvailable", 1, 0), 1, true) then spentRows = spentRows + 1 end
    end
end
assert(spentRows == 1)
local dimmed = 0
for _, row in ipairs(Rows(view.grid)) do for _, dim in ipairs(row.dims) do if dim.shown then dimmed = dimmed + 1 end end end
assert(dimmed == #traits.rows)
-- 奖励: account level, no character columns and no toolbar; summary stays in the header.
view.tabs.buttons.rewards:Fire("OnClick")
Render(false)
assert(view.track:IsShown() and #Rows(view.grid) == 4 and #view.grid.layout.characters == 0)
assert(not view.toolbar:IsShown() and not view.category:IsShown() and view.summary:IsShown())
-- Milestone track with native reward icons; reached / next / collected states.
local icons = view.track.icons
assert(#icons == 4 and icons[1].shown and icons[1].icon:GetTexture() == 135614, "milestone shows the native reward icon")
assert(icons[1].mark.next and not icons[1].mark.reached, "first unreached reward is next")
assert(icons[3].mark.state == "collected" and icons[3].check.shown, "collected reward marked")
assert(icons[1].tooltipTitle == "铁炉堡气枪复刻版")
-- Reward strip: one tile per native reward, laid out across the width.
local strip = view.rewardStrip
assert(strip:IsShown() and #strip.tiles == 4 and strip.tiles[2].item.itemID == 277714)
assert(strip.tiles[2].icon:GetTexture() == 294471 and strip.tiles[2].name:GetText() == "鬼灵熊崽")
assert(strip.tiles[1].meta:GetText() == T("rewardMeta", 15, T("pointsLeft", 14)))
assert(strip.tiles[3].meta:GetText() == T("rewardMeta", 40, S("collected")) and strip.tiles[3].collected.shown)
assert(strip.columns == 4 and Top(view.grid) > Top(strip), "1100 wide: one row of tiles above the table")
-- Reward tile and table row use the game's item tooltip.
GameTooltip.SetItemByID = function(self, itemID) self.itemShown = itemID; self.lines = { { text = "item" } } end
strip.tiles[4]:Fire("OnEnter")
assert(GameTooltip.itemShown == 277718)
local rewardRow = FindRendered(view.grid, "鬼灵熊崽")
assert(rewardRow and rewardRow.icon.shown and rewardRow.icon:GetTexture() == 294471)
rewardRow:Fire("OnEnter")
assert(GameTooltip.itemShown == 277714)
GameTooltip.SetItemByID = nil
-- Narrow: two rows of two tiles.
accountPage.Refresh(view, { characters = characters, preview = false, surfaceAvailableWidth = 700, surfaceAvailableHeight = 544 })
assert(strip.columns == 2 and strip.rowsUsed == 2)
Render(false)
-- Only current character (toolbar checkbox, like sibling pages).
view.tabs.buttons.points:Fire("OnClick")
Render(false)
view.onlyCurrentBox:Fire("OnClick")
Render(false)
assert(view.onlyCurrent and #view.grid.layout.characters == 1 and view.grid.layout.characters[1].id == "druid")
view.tabs.buttons.challenges:Fire("OnClick")
Choose("profession")
Render(false)
assert(#view.grid.layout.characters == 1 and view.grid.layout.characters[1].id == "druid")
-- L7: the scope applies on 挑战·全部 / 专业 / 冒险 and 配点 only. Elsewhere it
-- is hidden and ignored (the setting itself is kept for when you return).
Choose("adventure")
Render(false)
assert(view.onlyCurrentBox:IsShown() and #view.grid.layout.characters == 1)
Choose("all")
Render(false)
assert(view.onlyCurrentBox:IsShown() and #view.grid.layout.characters == 1)
for _, group in ipairs({ "class", "dungeon", "raid", "pvp" }) do
    Choose(group)
    Render(false)
    assert(not view.onlyCurrentBox:IsShown() and addon.ScopeApplies(view) == false, group)
end
Choose("class")
Render(false)
-- 职业 still sees every character: the scope (druid only) is ignored here.
local classWho = assert(FindRendered(view.grid, View.ClassName("PALADIN")))
assert(classWho.cells[1].text:GetText():find("Paladin", 1, true), "职业 ignores 仅看当前角色")
view.tabs.buttons.rewards:Fire("OnClick")
Render(false)
assert(not view.onlyCurrentBox:IsShown() and view.onlyCurrent)
view.tabs.buttons.challenges:Fire("OnClick")
Choose("profession")
Render(false)
assert(view.onlyCurrentBox:IsShown() and view.onlyCurrentBox:GetChecked() and #view.grid.layout.characters == 1)
view.onlyCurrentBox:Fire("OnClick")
Render(false)
assert(not view.onlyCurrent and #view.grid.layout.characters == #characters)
Choose("all")
-- Narrow surfaces: the Core adaptive choice becomes a dropdown, the summary
-- falls back full sentence → short form on the tab line → its own line, and
-- character columns page through Core.
accountPage.Refresh(view, { characters = characters, preview = false, surfaceAvailableWidth = 520, surfaceAvailableHeight = 520 })
assert(view.category:GetMode() == "dropdown" and view.category.dropdown:IsShown() and not view.category.tabs:IsShown())
assert(not view.summaryInline and Top(view.summary) > Top(view.tabs) and view.tabs:GetWidth() == 336)
Render(false, characters, 640)
assert(view.summaryInline and view.summary:GetText() == T("pageSummaryShort", 1, 65, 14) and Top(view.summary) == Top(view.tabs),
    "short summary stays on the tab line")
accountPage.Refresh(view, { characters = characters, preview = false, surfaceAvailableWidth = 380, surfaceAvailableHeight = 520 })
assert(not view.summaryInline and Top(view.summary) > Top(view.tabs), "too narrow even for the short form: own line")
assert(view.tabs:GetWidth() + view.refresh:GetWidth() + YiboCore.UITheme.Space.sm <= 380 - YiboCore.UITheme.Geometry.mainInset * 2)
accountPage.Refresh(view, { characters = characters, preview = false, surfaceAvailableWidth = 520, surfaceAvailableHeight = 520 })
view.category.dropdown.onValueChanged("pvp", { value = "pvp" })
assert(view.sub == "pvp" and view.category:GetValue() == "pvp")
Choose("all")
Render(false)
assert(view.category:GetMode() == "tabs" and view.sub == "all")
-- Hover preview: Core admission keeps only characters with a snapshot.
local eligible = accountPage.GetEligibleCharacters(characters, { preview = true })
assert(#eligible == 2)
-- 0.1.4 roster fix. Main page: characters with a Legacy snapshot plus the
-- logged-in character (admitted before its first capture, so a brand-new
-- character appears at once). A Core character that was never captured --
-- e.g. deleted in game before Legacy existed -- is not a 未采集 column.
local newcomer = { id = "warrior-new", class = "WARRIOR", name = "Newcomer" }
local roster4 = { characters[1], characters[2], characters[3], newcomer }
C.id = "warrior-new"
local mainEligible = accountPage.GetEligibleCharacters(roster4, { preview = false })
local admitted = {}
for _, character in ipairs(mainEligible) do admitted[character.id] = true end
assert(admitted.druid and admitted.paladin and admitted["warrior-new"], "current new character admitted before capture")
assert(not admitted.rogue, "never-captured (deleted) character is not a column")
assert(#accountPage.GetEligibleCharacters(roster4, { preview = true }) == 2, "hover still snapshot-only")
-- The first capture of the new character gives it its own data immediately.
assert(addon.Capture() and addon.CharacterSnapshot("warrior-new") ~= nil)
assert(#accountPage.GetEligibleCharacters(roster4, { preview = true }) == 3, "captured newcomer joins the hover")
-- Removing a character through Core cleanup drops its Legacy snapshot, so it
-- leaves both the main page and the hover once it is not logged in.
C.id = "druid"
cleanup.Delete(newcomer)
admitted = {}
for _, character in ipairs(accountPage.GetEligibleCharacters(roster4, { preview = false })) do admitted[character.id] = true end
assert(not admitted["warrior-new"] and addon.CharacterSnapshot("warrior-new") == nil, "deleted character gone")
assert(addon.Capture())
-- Core sizes the hover window from GetHoverMetrics (shell included) and the
-- page receives the window minus title bar and borders.
local function HoverFits(list)
    local metrics = accountPage.GetHoverMetrics({ characters = list })
    local theme = YiboCore.UITheme
    local shell = theme.Geometry.titleBar + theme.Geometry.shellBorder * 2
    view:SetSize(metrics.preferredWidth - theme.Geometry.shellBorder * 2, metrics.preferredHeight - shell)
    Render(true, list)
    local grid, layout = view.hover.grid, addon.Panels.HoverLayout(#list)
    local rowsHeight = 0
    for _, row in ipairs(Rows(grid)) do rowsHeight = rowsHeight + row.height end
    -- Hover height = title + track + table (header, rows, footer) + hint.
    assert(metrics.preferredHeight == layout.total + shell, "hover height derives from its rows")
    assert(grid.height == grid.header.height + rowsHeight + grid.footer.height, "grid gets exactly its content height")
    assert(view:GetHeight() >= layout.gridTop + grid.height + layout.hintHeight + layout.bottomInset, "hover content fits")
    -- No vertical scrollbar: the scroll viewport holds every row.
    local viewport = grid.height - grid.header.height - grid.footer.height
    assert(grid.scroll.contentHeight <= viewport, "hover must not scroll")
    grid.scroll:UpdateScrollbar()
    assert(not grid.scroll.ScrollBar.shown and grid.scroll.scrollRange == 0, "hover scrollbar hidden")
    return metrics
end
local metrics = HoverFits(eligible)
assert(view.hover:IsShown() and not view.main:IsShown())
assert(view.hover.title:GetText():find(T("hoverTitleNext", 1, 65, 14), 1, true))
assert(#Rows(view.hover.grid) == 2 and view.hover.grid.footer:GetText():find(T("raid"), 1, true))
assert(view.hover.hint:GetText() == T("hoverHint"))
-- One more admitted character adds exactly one row height; 0.1.2 reserved a
-- fixed height and showed a scrollbar.
local grown = accountPage.GetHoverMetrics({ characters = characters })
assert(grown.preferredHeight - metrics.preferredHeight == YiboCore.UITheme.Table.rowHeight)
HoverFits({ eligible[1] })
HoverFits(characters)
view:SetSize(metrics.preferredWidth, metrics.preferredHeight)
language = "en"
Render(true, eligible)
assert(view.hover.title:GetText() == "Account 1 / 65 points · next reward in 14")
view:SetSize(1100, 620)
Render(false)
assert(view.summary:GetText() == T("pageSummaryShort", 1, 65, 14))
Render(false, characters, 1300)
assert(view.summary:GetText() == "Account 1 / 65 points · 16 per character · next reward in 14")
language = "zh"
for key, text in pairs(locale.zh) do
    local english = assert(locale.en[key], key)
    assert(text:gsub("[^%%]", "") == english:gsub("[^%%]", ""), key)
end
for key in pairs(locale.en) do assert(locale.zh[key], key) end
-- M2 / dead text: the raid date gate and unused state strings are gone.
for _, key in ipairs({ "bandClosed", "raidNotice", "raidFooterClosed", "state_explored", "state_unexplored",
    "state_notOpen" }) do
    assert(locale.zh[key] == nil and locale.en[key] == nil, key)
end

-- M4: GetHoverMetrics and the hover refresh share one model; a capture
-- invalidates it.
do
    local builds = 0
    local realHover = addon.Panels.HoverModel
    addon.Panels.HoverModel = function(...) builds = builds + 1; return realHover(...) end
    addon.Invalidate()
    accountPage.GetHoverMetrics({ characters = eligible })
    Render(true, eligible)
    accountPage.GetHoverMetrics({ characters = eligible })
    assert(builds == 1, "hover model built once for metrics + refresh")
    accountPage.GetHoverMetrics({ characters = characters })
    assert(builds == 2, "a different character set is a different model")
    assert(addon.Capture())
    Render(true, eligible)
    assert(builds == 3, "capture invalidates the hover model")
    addon.Panels.HoverModel = realHover
end

-- H1/M4: switching from the hover to the main page no longer re-reads the
-- whole catalog; data comes from the capture events.
do
    local reads = 0
    local realCapture = addon.Capture
    addon.Capture = function(...) reads = reads + 1; return realCapture(...) end
    view:SetSize(1100, 620)
    Render(true, eligible)
    Render(false)
    view:Fire("OnHide"); view:Fire("OnShow")
    Render(false)
    assert(reads == 0, "page show / preview switch does not capture")
    addon.Capture = realCapture
end

-- L8: a failed 刷新 keeps the previous data and says so on the header line;
-- the next successful capture clears the notice.
do
    local summaryBefore = View.Summary(addon.account)
    local realList = GetCategoryList
    GetCategoryList = function() return {} end
    view.refresh:Fire("OnClick")
    Render(false)
    assert(addon.refreshFailed and view.summary:GetText() == T("refreshFailed", summaryBefore), "failure notice shown")
    assert(addon.account.earned == 1, "previous data kept")
    language = "en"
    Render(false)
    assert(view.summary:GetText():find("Refresh failed", 1, true) == 1, "english notice")
    language = "zh"
    GetCategoryList = realList
    view.refresh:Fire("OnClick")
    Render(false)
    assert(not addon.refreshFailed and view.summary:GetText() == summaryBefore)
    -- An event capture that succeeds also clears it.
    addon.refreshFailed = true
    addon.startup:Fire("OnEvent", "ACHIEVEMENT_EARNED")
    Advance(addon.CaptureQueue.DELAY)
    assert(not addon.refreshFailed)
end

-- L5: reward names/quality fall back to C_Item.GetItemInfo; items that are not
-- cached yet repaint the page once GET_ITEM_INFO_RECEIVED arrives (merged).
do
    local notified = 0
    local realNotify = core.AccountView.NotifyPageChanged
    core.AccountView.NotifyPageChanged = function() notified = notified + 1 end
    local cached = {}
    local realGlobal = GetItemInfo
    GetItemInfo = nil
    C_Item.GetItemInfo = function(id) if cached[id] then return "Item" .. id, "link" .. id, 4 end end
    ITEM_QUALITY_COLORS = { [4] = { r = 0.64, g = 0.21, b = 0.93 } }
    view.tabs.buttons.rewards:Fire("OnClick")
    Render(false)
    local watcher = assert(addon.itemWatcher, "item watcher created for uncached rewards")
    assert(watcher.events.GET_ITEM_INFO_RECEIVED and addon.Panels.pendingItems[277714])
    Advance(30)
    assert(PendingTimers() == 0)
    notified = 0
    for id in pairs(addon.Panels.pendingItems) do cached[id] = true end
    watcher:Fire("OnEvent", "GET_ITEM_INFO_RECEIVED", 123456)
    assert(PendingTimers() == 0, "unrelated items are ignored")
    local ids = {}
    for id in pairs(addon.Panels.pendingItems) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do watcher:Fire("OnEvent", "GET_ITEM_INFO_RECEIVED", id) end
    assert(PendingTimers() == 1 and notified == 0, "several arrivals -> one queued repaint")
    Advance(1)
    assert(notified == 1 and not watcher.events.GET_ITEM_INFO_RECEIVED, "one repaint, event released")
    Render(false)
    local tile = view.rewardStrip.tiles[2]
    assert(tile.name.textColor[1] == 0.64, "quality colour from C_Item.GetItemInfo")
    GetItemInfo = realGlobal
    C_Item.GetItemInfo = function() return nil end
    core.AccountView.NotifyPageChanged = realNotify
    view.tabs.buttons.challenges:Fire("OnClick")
end

-- L1: every Core method Legacy calls is part of the startup check; a Core
-- missing one of them is refused before any save write.
do
    local savedDB, savedRegistrations = YiboLegacyForeverDB, registrations
    for module, method in pairs({ UITheme = "GetDataRowColor", Characters = "DisplayName", DataDomains = "Get",
        Entry = "RegisterBusinessEntry", AccountView = "UpdateColumnPager" }) do
        local real = core[module][method]
        core[module][method] = nil
        YiboLegacyForeverDB = nil
        local stale = Load(18)
        stale.startup:Fire("OnEvent", "PLAYER_LOGIN")
        assert(YiboLegacyForeverDB == nil and registrations == savedRegistrations, module .. "." .. method)
        core[module][method] = real
    end
    YiboLegacyForeverDB = savedDB
end


assert(cleanup.Inspect(characters[1]).hasData)
cleanup.Delete(characters[1])
assert(not cleanup.Inspect(characters[1]).hasData and YiboLegacyForeverDB == original)
assert(registrations == 1)
print("PASS: Forever startup gates (full Core method list), event-driven capture (debounce, retry, combat, logout without empty overwrites), snapshots, sibling layout (header summary, adaptive categories, toolbar, scoped 仅看当前角色), challenge categories (all/class/profession/adventure/dungeon/raid open/pvp), stale and pre-unlock snapshots, new regions, traits, rewards (async item info), hover model cache and height without scrolling, refresh failure notice, search and regional missing locations")
