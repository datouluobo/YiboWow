-- Offline UI smoke for YiboRoster Forever. Run from the workspace root:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" YiboRoster/Tests/UISmoke.lua
-- Reuses the workspace frame fixture and the real Core Theme / Input, with a
-- minimal Core double (same pattern as YiboLegacy/_NonRelease/Replay.lua).
-- Loads every file of YiboRoster_Forever.toc, fires PLAYER_LOGIN, opens the
-- page, generates, switches cell states, accepts suggestions, saves, renames,
-- loads, deletes and checks the startup guards. The entry part checks one
-- idempotent registration with only the built-in bar on by default, the
-- hover in zh/en for no plan / partly done / not scanned / not created, and
-- (against the real Forever Core manifest) left click and hover routing.
-- It proves "no Lua error and the key flows run"; it does not prove visual layout.
TEST_MESSAGES, TEST_TIMERS = {}, {}
dofile("_NonRelease/CoreForever/FrameFixture.lua")

local passed, failed = 0, 0
local function Check(condition, message)
    if condition then passed = passed + 1 else failed = failed + 1; print("FAIL " .. message) end
end

debugprofilestop = function() return os.clock() * 1000 end
StaticPopup_Show = function(id) local dialog = StaticPopupDialogs[id]; if dialog and dialog.OnAccept then dialog.OnAccept() end end
YES, NO = "Yes", "No"
RAID_CLASS_COLORS.HUNTER = { r = 0.67, g = 0.83, b = 0.45 }

-------------------------------------------------------------------------------
-- Core double
-------------------------------------------------------------------------------

local CHARACTERS = {
    { id = "Player-1-A", name = "Druid", class = "DRUID", faction = "Alliance", raceFile = "NightElf",
        profs = { { id = 165 }, { id = 393 } } },                 -- leatherworking + skinning
    { id = "Player-1-B", name = "Hunter", class = "HUNTER", faction = "Alliance", raceFile = "Dwarf",
        profs = { { id = 202 }, { id = 186 } } },                 -- engineering + mining
    { id = "Player-1-C", name = "Paladin", class = "PALADIN", faction = "Alliance", raceFile = "Human" },  -- not scanned
    { id = "Player-1-D", name = "Orc", class = "WARRIOR", faction = "Horde", raceFile = "Orc", profs = {} },
}
local byID = {}
for _, c in ipairs(CHARACTERS) do byID[c.id] = c end

local locale, language = {}, "zh"
local registrations, cleanupOwner, pageDef, notified = 0, nil, nil, 0
local entryRegistrations, entryDef = 0, nil
local missingCapability, coreAPI = nil, 15
local columnPages = {}
local core
core = {
    CheckAPIVersion = function(_, api) return api <= coreAPI end,
    IsInitialized = function() return true end,
    HasCapability = function(_, capability) return capability ~= missingCapability end,
    Capabilities = { Register = function() end },
    Client = { ReadPhysicalScreenSize = function() return 1920, 1080 end },
    Locale = {
        Register = function(_, _, lang, messages) locale[lang] = messages end,
        Get = function(_, owner, key, ...)
            assert(owner == "YiboRoster", "owner " .. tostring(owner))
            return string.format(assert(locale[language][key], "missing key " .. key), ...)
        end,
        Bind = function(_, factory) return setmetatable({}, { __index = function(_, key) return factory()[key] end }) end,
    },
    Text = function(_, key) return key end,
    Characters = {
        GetCurrentID = function() return "Player-1-A" end,
        Get = function(_, id) local c = byID[id]; return c and { id = c.id, name = c.name, class = c.class, faction = c.faction } end,
        -- B-005: every call must name its nameMode; "short" returns the
        -- short name the player set in Core (SHORT_NAMES).
        DisplayName = function(_, c, options)
            NAME_CALLS = (NAME_CALLS or 0) + 1
            local mode = type(options) == "table" and options.nameMode
            if mode ~= "short" and mode ~= "original" then NAME_MODE_MISSING = (NAME_MODE_MISSING or 0) + 1 end
            if mode == "short" and c and SHORT_NAMES and SHORT_NAMES[c.id] then return SHORT_NAMES[c.id] end
            return c and c.name or "?"
        end,
        GetDisplayColor = function() return 1, 1, 1 end,
        InvalidateAllCache = function() end,
    },
    DataDomains = { Get = function(_, id, domain)
        local c = byID[id]
        if not c then return nil end
        if domain == "identity" then return { state = "known", data = { raceFile = c.raceFile, faction = c.faction } } end
        if domain == "professions" and c.profs then
            return { state = "known", data = { primaryProfessions = c.profs, professions = c.profs } }
        end
        return nil
    end },
    CharacterCleanup = { RegisterOwner = function(_, _, definition) cleanupOwner = definition; return true end },
    Target = { GetID = function() return "Forever" end,
        GetProfessionSlots = function() return { primary = 2, secondary = 5 } end },
    AccountView = {
        RegisterPage = function(_, _, definition) pageDef = definition; return definition end,
        NotifyPageChanged = function() notified = notified + 1 end,
        Toggle = function(_, id) assert(id == "roster") end,
        GetColumnPage = function(_, pageID, key, columns, available, fixed, width)
            local capacity = math.max(1, math.floor((available - fixed) / width + 0.0001))
            local pages = math.max(1, math.ceil(#columns / capacity))
            local page = math.min(columnPages[pageID .. key] or 1, pages)
            local first = (page - 1) * capacity + 1
            local visible = {}
            for i = first, math.min(#columns, first + capacity - 1) do visible[#visible + 1] = columns[i] end
            return visible, { page = page, pages = pages, first = first, last = first + #visible - 1, total = #columns }
        end,
        UpdateColumnPager = function() end,
        GetColumnPagerWidth = function() return 120 end,
    },
    Entry = { RegisterBusinessEntry = function(_, addonName, definition)
        assert(addonName == "YiboRoster")
        entryRegistrations, entryDef = entryRegistrations + 1, definition
        return { id = definition.id }
    end },
    Events = { Register = function(_, name, _, callback) if name == "DATA_DOMAIN_UPDATED" then DOMAIN_CALLBACK = callback end end },
    RegisterAddon = function() registrations = registrations + 1; return true end,
}
YiboCore = core
dofile("YiboCore/UI/Theme.lua")
dofile("YiboCore/UI/Input.lua")

local function Load(project)
    WOW_PROJECT_CAMELOT, WOW_PROJECT_ID = 18, project
    local addon = {}
    for path in io.lines("YiboRoster/YiboRoster_Forever.toc") do
        if path:match("%.lua$") then assert(loadfile("YiboRoster/" .. path))("YiboRoster", addon) end
    end
    return addon
end

-------------------------------------------------------------------------------
-- Startup guards
-------------------------------------------------------------------------------

local wrong = Load(19)
Check(not wrong.startup and YiboRosterForeverDB == nil, "wrong target stops before any registration")

YiboRosterForeverDB = { schema = 2, plans = {} }
local bad = Load(18)
bad.startup:Fire("OnEvent", "PLAYER_LOGIN")
Check(registrations == 0 and YiboRosterForeverDB.schema == 2, "bad store is left untouched and nothing registers")

YiboRosterForeverDB = nil
missingCapability = "profession-profile"
local old = Load(18)
old.startup:Fire("OnEvent", "PLAYER_LOGIN")
Check(registrations == 0 and YiboRosterForeverDB == nil, "missing Core capability stops before writing")
-- The entry capability is checked with the others: an older Core stops with
-- the upgrade prompt instead of registering a page without its entry.
TEST_MESSAGES = {}
missingCapability = "account-entry"
old = Load(18)
old.startup:Fire("OnEvent", "PLAYER_LOGIN")
Check(registrations == 0 and entryRegistrations == 0 and YiboRosterForeverDB == nil, "missing account-entry stops before writing")
local prompted = false
for _, message in ipairs(TEST_MESSAGES) do if tostring(message):find("YiboCore", 1, true) then prompted = true end end
Check(prompted, "missing account-entry prints the upgrade prompt")
missingCapability = nil

-------------------------------------------------------------------------------
-- Normal start
-------------------------------------------------------------------------------

local Addon = Load(18)
Addon.startup:Fire("OnEvent", "PLAYER_LOGIN")
Addon.startup:Fire("OnEvent", "PLAYER_LOGIN")
Check(registrations == 1, "single initialisation")
Check(pageDef and pageDef.id == "roster", "page registered")
Check(entryRegistrations == 1 and entryDef.id == "yrs" and entryDef.pageID == "roster", "entry registered once")
Check(entryDef.defaultChannels.builtinBar == false and entryDef.defaultChannels.minimap == false
    and entryDef.defaultChannels.broker == false, "every entry channel is off by default")
Check(Addon.RegisterEntry() == Addon.entry and entryRegistrations == 1, "repeated entry registration is a no-op")
-- Icon (2026-12-10): page and entry share the addon's own Media texture, which must exist on disk.
local ICON = "Interface\\AddOns\\YiboRoster\\Media\\YiboRosterIcon"
Check(pageDef.icon == ICON and entryDef.icon == ICON, "page and entry use the YiboRoster icon")
do
    local tga = io.open("YiboRoster/Media/YiboRosterIcon.tga", "rb")
    Check(tga ~= nil, "default icon texture exists")
    if tga then tga:close() end
end
Check(pageDef.previewEnabled == true and type(pageDef.GetHoverMetrics) == "function", "page offers the entry hover")
Check(type(YiboRosterForeverDB) == "table" and YiboRosterForeverDB.schema == 1, "store created with schema 1")
Check(SLASH_YIBOROSTER1 == "/yrs" and type(SlashCmdList.YIBOROSTER) == "function", "slash /yrs")
SlashCmdList.YIBOROSTER()

local S = Addon.Session
local page = CreateFrame("Frame", nil, UIParent)
page:SetSize(1240, 820)
local context = { characters = {}, surfaceAvailableWidth = 1240, surfaceAvailableHeight = 820, preview = false }
for _, c in ipairs(CHARACTERS) do context.characters[#context.characters + 1] = core.Characters:Get(c.id) end
pageDef.Create(page, context)
local function Render(width, height)
    context.surfaceAvailableWidth, context.surfaceAvailableHeight = width or 1240, height or 820
    pageDef.Refresh(page, context)
end
Render()

-- Entry hover (Core builds it with context.preview on the same page frame).
local H = Addon.EntryHover
local previewContext = { characters = context.characters, preview = true }
local function Hover()
    pageDef.Refresh(page, previewContext)
    return page.hover, page.hover.lastModel
end
local function RowText(hover, key)
    for _, row in ipairs(hover.rows.items) do
        if row:IsShown() and row.data.key == key then
            local cells = {}
            for i, cell in ipairs(row.cells) do cells[i] = cell:IsShown() and cell:GetText() or nil end
            return cells
        end
    end
end
for _, lang in ipairs({ "zh", "en" }) do
    language = lang
    local hover, model = Hover()
    Check(model.empty and hover.message:IsShown() and hover.message:GetText() == Addon:T("hoverEmpty"),
        lang .. " hover without any plan shows the guide text")
    Check(not page.main:IsShown() and not hover.scroll:IsShown(), lang .. " hover hides the page and the table")
    local metrics = H.GetHoverMetrics(previewContext)
    Check(metrics.preferredWidth >= H.MIN_WIDTH and metrics.preferredHeight > 0, lang .. " empty hover metrics")
end
language = "zh"
Render()
Check(page.main:IsShown() and not page.hover:IsShown(), "main page restored after the hover")

local plan = S.GetPlan()
Check(plan.faction == "Alliance" and #plan.characters == 3, "alliance roster imported")
local paladin = Addon.Model.GetCharacter(plan, "Player-1-C")
Check(paladin.profUnknown == true and paladin.current.prof1 == nil, "unscanned professions stay unknown")
local druid = Addon.Model.GetCharacter(plan, "Player-1-A")
Check(druid.current.race == "NIGHTELF" and druid.current.prof1 == "leatherworking", "race and profession mapped")

-- Generate (time-boxed driver).
local pageRef = Addon.Page.instance
pageRef.result.run:Fire("OnClick")
Check(S.IsSolving(), "solver started")
pageRef.result.run:Fire("OnClick")
S.RunToCompletion()
Render()
Check(S.state.result and S.state.result.status == "ok", "primary plan generated")
Check(S.state.round == 1, "round counted")

-- Cell editor: open on a cell, mark "must change", pick a value.
local grid = pageRef.result.grid
Check(grid.header.bg.allPoints == grid.header, "result header fill follows the existing header bounds")
local row = grid.rows.items[1]
local profCell
for _, cell in ipairs(row.cells) do if cell.field == "prof1" then profCell = cell end end
profCell:Fire("OnClick")
Render()
local editor = Addon.CellEditor.frame
Check(editor and editor:IsShown(), "cell editor opens")
local key, field = Addon.CellEditor.key, Addon.CellEditor.field
local before = S.DisplayValue(key, field)
editor.states[2]:Fire("OnClick")
Check(plan.state[key][field] == "must" and Addon.Model.IsExcluded(plan, key, field, before), "must change excludes value")
Render()
Check(S.state.stale, "edit marks result stale")
editor.excluded.items[1].button:Fire("OnClick")
Check(not Addon.Model.IsExcluded(plan, key, field, before), "exclusion restored")
editor.states[1]:Fire("OnClick")
Check(plan.state[key][field] == "lock", "lock")
local choice = editor.pick.options[2] and editor.pick.options[2].value
editor.pick.onValueChanged(choice)
Check(plan.characters[1].fields[field] == choice or Addon.Model.GetCharacter(plan, key).fields[field] == choice, "picked value locked")
editor.states[3]:Fire("OnClick")
Check(plan.state[key][field] == nil, "don't care")
-- B-002 / B-003: profession choices group branches under "任一分支" and
-- keep unavailable values listed, greyed, with a reason.
do
    language = "zh"
    local CE = Addon.CellEditor
    CE.Open(key, "prof1", profCell)
    Render()
    local options = editor.pick.options
    local byValue, eng, gnomish, goblin = {}, nil, nil, nil
    for i, option in ipairs(options) do
        byValue[option.value] = option
        if option.value == "engineering" then eng = i end
        if option.value == "engineering.gnomish" then gnomish = i end
        if option.value == "engineering.goblin" then goblin = i end
    end
    local engOption = byValue.engineering
    Check(engOption and engOption.label:find("任一分支", 1, true) ~= nil, "engineering offered as 工程（任一分支） (" .. tostring(engOption and engOption.label) .. ")")
    Check(eng and gnomish and goblin and eng < gnomish and gnomish < goblin, "branches listed under their profession")
    local parentCount = 0
    for _, option in ipairs(options) do if option.value == "engineering" then parentCount = parentCount + 1 end end
    Check(parentCount == 1, "engineering appears once, not as a third peer")
    -- Exclude goblin engineering: it stays listed, disabled, with a reason.
    Addon.Model.AddExcluded(plan, key, "prof1", "engineering.goblin")
    Render()
    local goblinOption
    for _, option in ipairs(editor.pick.options) do if option.value == "engineering.goblin" then goblinOption = option end end
    Check(goblinOption and goblinOption.disabled and goblinOption.reason == Addon:T("why_excluded"),
        "excluded branch stays listed, disabled, with reason (" .. tostring(goblinOption and goblinOption.reason) .. ")")
    Check(editor.pickHint:IsShown(), "dropdown says some values are unavailable")
    -- Picking a disabled row does nothing; the menu row shows the reason on hover.
    local beforePick = Addon.Model.GetCharacter(plan, key).fields.prof1
    editor.pick:Fire("OnClick")
    local row
    for _, button in ipairs(editor.pick.menu.buttons) do
        if button:IsShown() and button.option == goblinOption then row = button end
    end
    if not row then
        -- Paged menu: find the page holding the option.
        while editor.pick.menu.next and editor.pick.menu.next:IsEnabled() and not row do
            editor.pick.menu.next:Fire("OnClick")
            for _, button in ipairs(editor.pick.menu.buttons) do
                if button:IsShown() and button.option == goblinOption then row = button end
            end
        end
    end
    Check(row ~= nil and row.enabled == false, "disabled row rendered in the menu")
    if row then
        GameTooltip.lines = nil
        row:Fire("OnEnter")
        local shown = false
        for _, line in ipairs(GameTooltip.lines or {}) do if line.text == goblinOption.reason then shown = true end end
        Check(shown, "disabled row tooltip shows the reason")
        row:Fire("OnLeave")
        row:Fire("OnClick")
    end
    editor.pick.menu:Hide()
    Check(Addon.Model.GetCharacter(plan, key).fields.prof1 == beforePick and S.CellState(key, "prof1") ~= "lock",
        "clicking a disabled value changes nothing")
    Addon.Model.RemoveExcluded(plan, key, "prof1", "engineering.goblin")
    -- Required condition reason on the build cell.
    S.AddConstraint({ kind = "excludeClass", class = "DRUID" })
    local newKey0
    S.SetNewCount(1)
    for _, c in ipairs(plan.characters) do if not c.existing then newKey0 = c.key end end
    CE.Open(newKey0, "build", profCell)
    Render()
    local feral
    for _, option in ipairs(editor.pick.options) do if option.value == "DRUID.feral" then feral = option end end
    Check(feral and feral.disabled and feral.reason == Addon:T("why_constraint", #plan.constraints),
        "build blocked by a required condition names the condition (" .. tostring(feral and feral.reason) .. ")")
    S.RemoveConstraint(#plan.constraints)
    S.SetNewCount(0)
    -- Tri-state: visible but disabled with a reason while solving and for fixed cells.
    CE.Open(key, "prof1", profCell)
    Render()
    S.Generate()
    Render()
    Check(editor.states[1]:IsShown() and editor.states[1].enabled == false and editor.stateReason:IsShown()
        and editor.stateReason:GetText() == Addon:T("stateWhy_solving"), "tri-state stays visible and says the solver is running")
    GameTooltip.lines = nil
    editor.states[2]:Fire("OnEnter")
    local said = false
    for _, line in ipairs(GameTooltip.lines or {}) do if line.text == Addon:T("stateWhy_solving") then said = true end end
    Check(said, "disabled tri-state button explains itself on hover")
    editor.states[2]:Fire("OnLeave")
    local stateBefore = plan.state[key] and plan.state[key].prof1
    editor.states[2]:Fire("OnClick")
    Check((plan.state[key] and plan.state[key].prof1) == stateBefore, "disabled tri-state ignores clicks")
    S.RunToCompletion()
    Render()
    CE.Open(key, "class", profCell)
    Render()
    Check(editor.states[1]:IsShown() and editor.states[1].enabled == false and editor.note:GetText() == Addon:T("fixedClassNote"),
        "fixed class cell shows the disabled tri-state with its note")
    Check(not editor.pick:IsShown(), "fixed cell has nothing to pick")
end
-- B-005: rows, dropdowns and the condition editor use the short name.
SHORT_NAMES = { ["Player-1-A"] = "Dru" }
NAME_MODE_MISSING = 0
Check(Addon.Format.CharacterPlain(plan, "Player-1-A") == "Dru", "plan rows use the Core short name")
-- Current talent direction (manual).
Addon.CellEditor.Open(key, "build", profCell)
Render()
editor.current.onValueChanged("DRUID.feral")
Check(YiboRosterForeverDB.settings.currentBuilds[key] == "DRUID.feral", "current build saved")
editor.close:Fire("OnClick")

-- Condition editor: add every kind of constraint and edit the structured rules.
pageRef.cond.edit:Fire("OnClick")
Render()
local ce = Addon.ConditionEditor.frame
Check(ce and ce:IsShown(), "condition editor opens")
local shortListed = false
for _, check in ipairs(ce.checks.items) do
    if check:IsShown() and check.label:GetText() == "Dru" then shortListed = true end
end
Check(shortListed, "included characters list uses the short name")
Check(NAME_CALLS > 0 and NAME_MODE_MISSING == 0, "every character name call passes nameMode")
-- B-002: profession condition options show the parent as "any branch".
ce.kind.onValueChanged("profession")
Render()
local engOptions = 0
for _, option in ipairs(ce.first.options) do
    if option.value == "engineering" then
        engOptions = engOptions + 1
        Check(option.label == Addon:T("nodeAnyBranch", Addon.Format.Node("engineering")), "condition option 工程（任一分支）")
    end
end
Check(engOptions == 1, "engineering is one condition option")
ce.first.onValueChanged("engineering")
Render()
local hinted = false
for _, label in ipairs(ce.labels.items) do
    if label:IsShown() and label:GetText() == Addon:T("hintAnyBranch", Addon.Format.Node("engineering")) then hinted = true end
end
Check(hinted, "any-branch counting hint shown")
Check(Addon.Format.Constraint(plan, { kind = "profession", node = "engineering", min = 1 })
    == Addon:T("cProfession", Addon:T("nodeAnyBranch", Addon.Format.Node("engineering")), 1), "old saved parent condition reads as any branch")
ce.kind.onValueChanged("role")
Render()
SHORT_NAMES = nil
for _, kind in ipairs({ "role", "solo", "soloFor", "profession", "feed", "includeClass", "race", "excludeClass", "excludeRace", "buildFor" }) do
    ce.kind.onValueChanged(kind)
    Render()
    if not ce.first.value then
        ce.first.onValueChanged(ce.first.options[1].value)
        Render()
    end
    ce.add:Fire("OnClick")
    Render()
end
Check(#plan.constraints == 10, "ten condition categories added (" .. #plan.constraints .. ")")
ce.rows.items[1].edit:Fire("OnClick")
Render()
ce.mode.onValueChanged("soft")
Render()
ce.operator.onValueChanged("exactly")
Render()
ce.scope.onValueChanged("new")
Render()
ce.filterKind.onValueChanged("solo")
Render()
ce.filterValue.onValueChanged(2)
Render()
ce.add:Fire("OnClick")
Render()
local goal = plan.preferences[3]
Check(goal.scope == "new" and goal.op == "exactly" and goal.filter.value == 2, "edited hard condition becomes a filtered soft goal")
Check(#plan.constraints == 9, "converted condition removed from hard list")
S.RemovePreference(3)
ce.emptyMode.onValueChanged("preserve")
Render()
Check(plan.options.protection.empty == "preserve", "empty slot policy selected")
ce.budgets[1].plus:Fire("OnClick")
Render()
Check(plan.options.protection.maxCharacters == 0, "zero budget distinct from unlimited")
ce.budgets[1].minus:Fire("OnClick")
ce.emptyMode.onValueChanged("fill")
Render()
Check(plan.options.protection.maxCharacters == nil and plan.options.protection.empty == nil, "change rules restored to defaults")
S.AddConstraint({ kind = "count", match = { kind = "role", value = "tank" }, amount = 1, op = "atLeast", scope = "new" })
Render()
local scopeMessage = Addon.Format.Ref(plan, { kind = "countScope", index = #plan.constraints, actual = 0 })
local foundMessage
for _, label in ipairs(ce.labels.items) do
    if label:IsShown() and label:GetText() == scopeMessage then foundMessage = true end
end
Check(foundMessage and scopeMessage:find("0", 1, true), "empty selected scope conflict shown before generating")
local lastCondition = #plan.constraints
ce.rows.items[lastCondition].toggle:Fire("OnClick")
Render()
local stillConflicts
for _, ref in ipairs(Addon.Engine.CountConflicts(plan)) do
    if ref.index == lastCondition then stillConflicts = true end
end
Check(plan.constraints[lastCondition].disabled and not stillConflicts, "disabling empty scope removes its conflict")
ce.rows.items[lastCondition].toggle:Fire("OnClick")
Render()
Check(not plan.constraints[lastCondition].disabled, "hard condition re-enabled")
ce.prefAdd.onValueChanged("selfSufficient")
Render()
Check(#plan.preferences == 3, "preference added")
S.MovePreference(3, -1)
Check(plan.preferences[2] == "selfSufficient", "preference moved")
ce.newStepper.plus:Fire("OnClick")
Check(plan.options.newCount == 1, "new character added")
ce.keep:Fire("OnClick")
Check(plan.options.keepExisting, "keep existing on")
-- Remove the fiddly constraints so the next run is easy to make infeasible.
while #plan.constraints > 0 do S.RemoveConstraint(1) end
S.AddConstraint({ kind = "role", role = "tank", min = 4 })
S.AddConstraint({ kind = "excludeClass", class = "PRIEST" })
ce.done:Fire("OnClick")
Render()

-- Infeasible -> suggestions.
pageRef.result.run:Fire("OnClick")
S.RunToCompletion()
Render()
Check(S.state.result.status == "infeasible", "infeasible detected")
local list = S.GetSuggestions()
Check(#list > 0, "suggestions offered (" .. #list .. ")")
local cards = pageRef.result.suggestions.cards
Check(cards.used == #list, "suggestion cards rendered")
cards.items[1].check:Fire("OnClick")
Render()
local count = S.SelectionEstimate()
Check(count == 1, "suggestion selected")
for i = 2, #list do
    if list[i].exclusiveGroup and list[i].exclusiveGroup == list[1].exclusiveGroup then
        Check(S.IsSuggestionBlocked(i), "exclusive suggestion greyed")
    end
end
pageRef.result.suggestions.footer.accept:Fire("OnClick")
S.RunToCompletion()
Render()
Check(S.state.lastAccept ~= nil and S.state.highlight ~= nil, "accept recorded with highlight")
Check(pageRef.cond.undo:IsShown(), "undo offered")
pageRef.cond.undo:Fire("OnClick")
Render()
Check(S.state.lastAccept == nil and S.GetPlan().constraints[1].min == 4, "undo restored conditions")
S.RemoveConstraint(1)
pageRef.result.run:Fire("OnClick")
S.RunToCompletion()
Render()
Check(S.state.result.status == "ok", "feasible again")

-- Alternatives and narrow layout.
local view = S.state.result.plans
if view.altA then S.SetView("altA"); Render(); Check(S.state.view == "altA", "alternative A") end
Render(900, 640)
Check(#grid.columns == 5, "narrow layout drops race / role / solo (" .. #grid.columns .. ")")
Check(not Addon.Detail.tab or Addon.Page.instance.detail.tabs:IsShown(), "narrow detail uses tabs")
Render(1240, 820)
Check(#grid.columns == 8, "wide layout has eight columns")

-- Save, rename, load, delete.
pageRef.save:Fire("OnClick")
local id = S.state.planID
Check(id and YiboRosterForeverDB.plans[id] and YiboRosterForeverDB.plans[id].result, "plan saved with result")
Addon.Page.SelectTab("saved")
Render()
local savedRow = pageRef.saved.rows.items[1]
savedRow.rename:Fire("OnClick")
Render()
savedRow.input:SetText("Main")
savedRow.apply:Fire("OnClick")
Check(YiboRosterForeverDB.plans[id].name == "Main", "renamed")
S.NewDraft()
Render()
savedRow.load:Fire("OnClick")
Render()
Check(S.state.planID == id and Addon.Page.tab == "plan", "loaded back to plan tab")
Check(not next(S.GetPlan().options.protection or {}), "existing saved plan has no active protection policy")
S.NewDraft()
local draft = S.GetPlan()
local first = draft.characters[1]
S.SetCountRule({ kind = "count", match = { kind = "class", value = first.current.class },
    op = "exactly", amount = 1, scope = "character", char = first.key }, false)
S.SetProtection("empty", "allow")
S.Generate()
S.RunToCompletion()
Check(S.GetView().countResults[1].hits[1] == first.key, "result records the specified character")
local p1id = S.Save()
S.NewDraft()
Check(S.Load(p1id) and S.GetPlan().options.protection.empty == "allow", "new condition and opt-in policy survive save/load")
Check(S.GetView().countResults[1].count == 1, "saved condition retains impact evidence")
for _, lang in ipairs({ "zh", "en" }) do
    language = lang
    local loaded = S.GetPlan()
    local text = Addon.Format.CountResult(loaded, S.GetView().countResults[1])
    Check(text:find(Addon.Format.CharacterPlain(loaded, first.key), 1, true) ~= nil, lang .. " result shows matching character")
    local ref = { kind = "countCandidates", index = 1, low = 0, high = 0, hits = {} }
    Check(Addon.Format.Ref(loaded, ref):find("0", 1, true) ~= nil, lang .. " conflict shows attainable count")
end
language = "zh"
S.Delete(p1id)
Check(S.Load(id), "original saved plan still loads")
-- 起名 removed in 0.2.1: two tabs, and a stale "names" tab falls back to plan.
Check(pageRef.tabs.buttons.names == nil and pageRef.tabs.buttons.plan and pageRef.tabs.buttons.saved, "tabs are plan and saved only")
Addon.Page.SelectTab("names")
Render()
Check(Addon.Page.tab == "plan" and pageRef.result:IsShown(), "old names tab falls back to plan")
Addon.Page.tab = "names"
Render()
Check(Addon.Page.tab == "plan", "stale names tab state falls back to plan on refresh")
Addon.Page.SelectTab("plan")

-- Character deletion marks saved rows.
cleanupOwner.Delete({ id = "Player-1-B", name = "Hunter" })
local savedPlan = YiboRosterForeverDB.plans[id].plan
local hunter = Addon.Model.GetCharacter(savedPlan, "Player-1-B")
Check(hunter and hunter.missing == true, "deleted character marked, not dropped")
Check(cleanupOwner.Inspect({ id = "Player-1-A" }).hasData == true, "cleanup inspect")
byID["Player-1-B"] = nil
table.remove(context.characters, 2)
Render()
pageRef.result.run:Fire("OnClick")
S.RunToCompletion()
Render()
Check(S.state.result.status == "ok", "solving with a deleted row")

-- Domain update re-reads the roster.
byID["Player-1-C"].profs = { { id = 171 }, { id = 182 } }
DOMAIN_CALLBACK(nil, { domainID = "professions", characterID = "Player-1-C" })
Render()
Check(Addon.Model.GetCharacter(S.GetPlan(), "Player-1-C").current.prof1 == "alchemy", "profession update applied")

-- Settings: data and cache.
local host = { createSection = function(parent, _, width, height)
    local section = CreateFrame("Frame", nil, parent); section:SetSize(width, height); return section
end, refreshPanel = function() end }
local panelParent = CreateFrame("Frame", nil, UIParent)
panelParent:SetWidth(600)
pageDef.settings.CreateSettingsPanel(panelParent, host)
panelParent.rosterData.clear:Fire("OnClick")
Check(next(YiboRosterForeverDB.plans) == nil, "clear all saved plans")

-- Entry hover with a plan: one row per plan character, target professions
-- and the handoff steps still open against the live Core profession profile.
byID["Player-1-B"] = CHARACTERS[2]
table.insert(context.characters, 2, core.Characters:Get("Player-1-B"))
Render()
S.NewDraft()
Render()
S.PickValue("Player-1-A", "prof1", "leatherworking")   -- druid keeps leatherworking + skinning
S.PickValue("Player-1-A", "prof2", "skinning")
S.PickValue("Player-1-B", "prof1", "alchemy")          -- hunter: engineering -> alchemy, keeps mining
S.PickValue("Player-1-B", "prof2", "mining")
S.SetNewCount(1)
S.Generate(); S.RunToCompletion()
Check(S.state.result and S.state.result.status == "ok", "hover plan generated")
byID["Player-1-C"].profs = nil                          -- paladin professions not scanned
local newKey
for _, char in ipairs(S.GetPlan().characters) do if not char.existing then newKey = char.key end end
local function CheckPlanHover(lang, planName)
    language = lang
    if type(planName) == "function" then planName = planName() end
    local hover, model = Hover()
    Check(not model.empty and hover.title:GetText() == Addon:T("hoverPlanTitle", planName), lang .. " hover plan name " .. planName)
    Check(#model.rows == 4 and hover.rows.used == 4, lang .. " one hover row per plan character")
    local druid, hunter = RowText(hover, "Player-1-A"), RowText(hover, "Player-1-B")
    local paladin, new = RowText(hover, "Player-1-C"), RowText(hover, newKey)
    -- Same values as the page table (Session.DisplayValue), formatted alike.
    local loaded = S.GetPlan() and S.state.planID or S.state.result
    if loaded then
        local expected = Addon.Format.Node(S.DisplayValue("Player-1-A", "prof1")) .. Addon:T("hoverProfJoin")
            .. Addon.Format.Node(S.DisplayValue("Player-1-A", "prof2"))
        Check(druid[2] == expected, lang .. " targets match the page (" .. tostring(druid[2]) .. ")")
    end
    Check(druid[2]:find(Addon.Format.Node("skinning"), 1, true) ~= nil, lang .. " targets listed")
    Check(druid[3] == Addon:T("hoverDone"), lang .. " learned targets count as done")
    Check(hunter[3] == Addon:T("hoverPending", 1), lang .. " unlearned target is one pending step")
    Check(paladin[3] == Addon:T("notScanned"), lang .. " unscanned professions are neither done nor pending")
    Check(new[1] == Addon:T("newCharacter", 1) and new[3] == Addon:T("hoverNotCreated"), lang .. " new character not created")
    Check(model.pending == 1 and hover.summary:GetText() == Addon:T("hoverSummary", 3, 1, 1), lang .. " summary counts")
    local metrics = H.GetHoverMetrics(previewContext)
    Check(metrics.scrollContentHeight == 4 * H.ROW_H and metrics.preferredHeight > metrics.scrollContentHeight,
        lang .. " hover metrics cover every row")
end
local function DraftName() return Addon:T("planDraft") end
CheckPlanHover("zh", DraftName)
CheckPlanHover("en", DraftName)
language = "zh"
Render()
pageRef.save:Fire("OnClick")
local savedName = YiboRosterForeverDB.plans[S.state.planID].name
CheckPlanHover("zh", savedName)
-- Next session: nothing loaded yet, the hover falls back to the saved plan.
S.NewDraft()
CheckPlanHover("zh", savedName)
CheckPlanHover("en", savedName)
-- Preview columns follow settings.previewColumns.
Check(pageDef.SetPreviewFieldVisible("targets", false) and pageDef.GetPreviewFields().targets == false
    and pageDef.GetPreviewFields().pending == true, "preview column hidden")
local hoverFrame = Hover()
Check(RowText(hoverFrame, "Player-1-B")[2] == Addon:T("hoverPending", 1) and RowText(hoverFrame, "Player-1-B")[3] == nil,
    "hidden column dropped from the hover")
pageDef.ResetPreviewFields()
Check(pageDef.GetPreviewFields().targets == true, "preview columns reset to defaults")
Check(#pageDef.GetPreviewFieldDefinitions() == 2, "two hover-only column definitions")
language = "zh"
Render()
Check(page.main:IsShown() and not page.hover:IsShown(), "page restored after the plan hover")
byID["Player-1-C"].profs = { { id = 171 }, { id = 182 } }

-- English resources render the same flows.
language = "en"
Render(1000, 700)
Addon.Page.SelectTab("saved"); Render()
Addon.Page.SelectTab("plan"); Render()
Check(true, "english render")
language = "zh"

-------------------------------------------------------------------------------
-- Vertical budget (2026-12-10 feedback: a short Core window left one table
-- row split over 7 pages). Window sizes are converted to the content
-- surface with the Core shell (navigation 140 + borders, title bar 38 +
-- borders). Characters 7 / 12, conditions 3 / 11, preferences 4.
-------------------------------------------------------------------------------

do
    local P, D = Addon.Page, Addon.Detail
    local theme = core.UITheme
    local SHELL_W, SHELL_H = theme.Geometry.navigation + theme.Geometry.shellBorder * 2 + 1,
        theme.Geometry.titleBar + theme.Geometry.shellBorder * 2
    local function Window(w, h) Render(w - SHELL_W, h - SHELL_H) end
    local function Setup(characters, conditions)
        S.NewDraft()
        S.SetNewCount(characters - 3)
        local kinds = {
            { kind = "role", role = "tank", min = 1 }, { kind = "excludeClass", class = "PRIEST" },
            { kind = "includeClass", class = "MAGE", min = 1 }, { kind = "role", role = "healer", min = 1 },
            { kind = "excludeClass", class = "ROGUE" }, { kind = "includeClass", class = "HUNTER", min = 1 },
            { kind = "role", role = "dps", min = 2 }, { kind = "excludeClass", class = "WARLOCK" },
            { kind = "includeClass", class = "PALADIN", min = 1 }, { kind = "excludeRace", race = "HUMAN" },
            { kind = "excludeClass", class = "SHAMAN" },
        }
        for i = 1, conditions do S.AddConstraint(kinds[i]) end
        for _, name in ipairs({ "fewerChanges", "coverage", "selfSufficient", "enchantByArmor" }) do S.AddPreference(name) end
        Check(#S.GetPlan().characters == characters and #S.GetPlan().constraints == conditions,
            "budget fixture " .. characters .. " characters / " .. conditions .. " conditions")
    end
    local function Visible() return grid.rows.used end
    local function NoOverflow(label, width)
        local inner = width - theme.Geometry.mainInset * 2
        local ok = pageRef.cond:GetWidth() <= inner and pageRef.result:GetWidth() <= inner and pageRef.detail:GetWidth() <= inner
            and grid:GetWidth() <= inner
        for _, chip in ipairs(pageRef.cond.chips.items) do
            if chip.shown then
                local _, _, _, cx = chip:GetPoint(1)
                if cx + chip:GetWidth() > inner - 12 + 0.5 then ok = false end
            end
        end
        Check(ok, label .. " no horizontal overflow")
    end
    local heights = { 420, 500, 590, 700, 900 }
    for _, w in ipairs({ 1000, 1400 }) do
        for _, characters in ipairs({ 7, 12 }) do
            for _, conditions in ipairs({ 3, 11 }) do
                Setup(characters, conditions)
                local need = math.min(characters, P.MIN_ROWS)
                local stages = {}
                for _, h in ipairs(heights) do
                    local label = string.format("%dx%d %d chars %d conds", w, h, characters, conditions)
                    Window(w, h)
                    local b = P.layout
                    local surface = h - SHELL_H
                    -- Order: the chosen stage is the first that holds everyone,
                    -- else the last one (paging at >= minimum) or the last + scroll.
                    local available = surface - theme.Geometry.mainInset * 2 - (theme.Size.action + theme.Space.xs)
                    local expected, lastRows
                    for i = 1, #P.STAGES do
                        local s = P.StageLayout(i, available, w - SHELL_W - theme.Geometry.mainInset * 2,
                            w - SHELL_W - theme.Geometry.mainInset * 2 < P.COMPACT_BELOW)
                        if not expected and s.rows >= characters then expected = i end
                        lastRows = s.rows
                    end
                    local scroll = not expected and lastRows < need
                    expected = expected or #P.STAGES
                    Check(b.stage == expected and b.scroll == scroll,
                        label .. " compression stage " .. tostring(b.stage) .. " expected " .. tostring(expected))
                    -- Earlier stages really could not hold everyone (compress only when needed).
                    for i = 1, b.stage - 1 do
                        local s = P.StageLayout(i, available, w - SHELL_W - theme.Geometry.mainInset * 2,
                            w - SHELL_W - theme.Geometry.mainInset * 2 < P.COMPACT_BELOW)
                        Check(s.rows < characters, label .. " stage " .. i .. " was not enough")
                    end
                    Check(pageRef.cond.mode == b.cond and D.mode == b.detail, label .. " blocks follow the stage")
                    if b.scroll then
                        -- Core gives the page minContentHeight and scrolls it.
                        local min = pageDef.GetSurfaceMetrics().minContentHeight
                        Check(min > surface, label .. " asks Core for page scrolling (" .. min .. ")")
                        Render(w - SHELL_W, math.max(surface, min))
                        Check(P.layout.stage == #P.STAGES and not P.layout.scroll, label .. " scrolled page fits the minimum")
                    else
                        Check(pageDef.GetSurfaceMetrics().minContentHeight <= surface, label .. " no page scrolling")
                    end
                    local info = grid.pageInfo
                    Check(Visible() >= need, label .. " visible rows " .. Visible() .. " >= " .. need)
                    Check(info.pages == 1 or (info.last - info.first + 1) >= need,
                        label .. " no page with fewer than the minimum rows")
                    if info.pages == 1 then Check(Visible() == characters, label .. " all characters without paging") end
                    NoOverflow(label, w - SHELL_W)
                    stages[#stages + 1] = P.layout.stage
                end
                -- Taller never compresses more; restoring the height restores
                -- the blocks in reverse order and to the same stages.
                for i = 2, #stages do
                    Check(stages[i] <= stages[i - 1], string.format("%d wide %d/%d: taller window restores (%d -> %d)",
                        w, characters, conditions, stages[i - 1], stages[i]))
                end
                for i = #heights, 1, -1 do
                    Window(w, heights[i])
                    if P.layout.scroll then Render(w - SHELL_W, pageDef.GetSurfaceMetrics().minContentHeight) end
                    Check(P.layout.stage == stages[i], string.format("%dx%d %d/%d: same stage on the way back (no flip)",
                        w, heights[i], characters, conditions))
                end
            end
        end
    end
    -- Screenshot case: default-sized window with 7 characters and 11
    -- conditions no longer gives one row on 7 pages.
    Setup(7, 11)
    Window(800, 544)
    Check(Visible() >= 6 and grid.pageInfo.pages <= 2, "default window: at least six rows (" .. Visible() .. ")")
    Check(pageRef.cond.mode ~= "full", "default window: conditions compressed first")
    -- Screenshot content surface (about 790 x 410): fully compressed, six
    -- rows, and Core scrolls the page by the small remainder.
    Render(790, 410)
    Check(P.layout.stage == #P.STAGES and P.layout.scroll and pageDef.GetSurfaceMetrics().minContentHeight == 434,
        "screenshot size: compressed, page scroll to 434")
    Render(790, 434)
    Check(Visible() == 6 and grid.pageInfo.pages == 2 and grid.pageInfo.last - grid.pageInfo.first + 1 == 6,
        "screenshot size: six rows per page instead of one")
    -- Line mode: overflowing chips collapse into one "+n" chip that opens the editor.
    local found
    for h = 420, 900, 10 do
        Window(1000, h)
        if P.layout.cond == "line" then found = h; break end
    end
    if found then
        local more
        for _, chip in ipairs(pageRef.cond.chips.items) do
            if chip.shown and chip.label:GetText() == Addon:T("chipMore", pageRef.cond.hiddenChips) then more = chip end
        end
        Check(pageRef.cond.hiddenChips > 0 and more ~= nil, "line mode shows the +n chip")
        if more then
            more:Fire("OnClick")
            Check(Addon.ConditionEditor.IsOpen(), "+n chip opens the condition editor")
            Addon.ConditionEditor.Close(); Render(1000 - SHELL_W, found - SHELL_H)
        end
    else
        Check(false, "a height with the one-line condition mode exists")
    end
    -- Summary mode: one line with the counts, no chips.
    Window(1000, 500)
    Check(pageRef.cond.mode == "summary" and pageRef.cond.chips.used == 0
        and pageRef.cond.meta:GetText() == Addon:T("condSummaryLine",
            table.concat({ Addon.Format.Faction(S.GetPlan().faction), Addon:T("chipExisting", 3, 3), Addon:T("chipNew", 4),
                Addon:T("chipAllowExisting") }, Addon:T("listJoin")), 11, 4), "summary line with counts")
    -- Collapsed detail: a tab click peeks above the header without taking rows.
    Window(1000, 420)
    if D.mode == "collapsed" then
        local rows = Visible()
        pageRef.detail.tabs.buttons.handoff:Fire("OnClick")
        Render(1000 - SHELL_W, math.max(420 - SHELL_H, pageDef.GetSurfaceMetrics().minContentHeight))
        Check(pageRef.detail.peeking == true and Addon.Detail.peek == true, "collapsed detail peeks on tab click")
        Check(pageRef.detail.paneHeight > Addon.Detail.HeightFor("collapsed") and Visible() == rows,
            "peek does not take table rows")
        pageRef.detail.tabs.buttons.handoff:Fire("OnClick")
        Render(1000 - SHELL_W, math.max(420 - SHELL_H, pageDef.GetSurfaceMetrics().minContentHeight))
        Check(not pageRef.detail.peeking, "second tab click closes the peek")
    else
        Check(false, "420 high window collapses the detail")
    end
    -- Taller window: detail and condition rows come back.
    Window(1400, 900)
    Check(pageRef.cond.mode == "full" and D.mode == "full" and not pageRef.detail.peeking, "tall window restores everything")
    -- Detail minimum: three lines, scrolling inside when longer.
    Check(Addon.Detail.HeightFor("min") == 36 + 4 + 3 * Addon.Detail.LINE_H + 4, "detail minimum is tabs + three lines")
    -- English keys of the compressed modes.
    language = "en"
    Window(1000, 500)
    Check(pageRef.cond.meta:GetText():find("required", 1, true) ~= nil, "english summary line")
    language = "zh"
end

-------------------------------------------------------------------------------
-- B-004 (2026-12-19): an existing 方案 1, then 新建方案 → 生成 → 保存 must
-- leave two plans with 方案 1 untouched, in the same session and after a
-- reload from SavedVariables. Every step goes through the real header
-- controls (plan dropdown menu, generate and save buttons).
-------------------------------------------------------------------------------

do
    local function Copy(value)
        if type(value) ~= "table" then return value end
        local out = {}
        for k, v in pairs(value) do out[Copy(k)] = Copy(v) end
        return out
    end
    -- Order-independent text form of a saved entry for "unchanged" checks.
    local function Dump(value)
        if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
        local keys = {}
        for k in pairs(value) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        local parts = {}
        for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. Dump(value[k]) end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    local function PlanCount(store)
        local n = 0
        for _ in pairs(store.plans) do n = n + 1 end
        return n
    end
    -- Fresh addon instance on the given SavedVariables (a /reload).
    local function Boot(saved)
        YiboRosterForeverDB = saved
        local A = Load(18)
        A.startup:Fire("OnEvent", "PLAYER_LOGIN")
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetSize(1240, 820)
        local ctx = { characters = context.characters, surfaceAvailableWidth = 1240, surfaceAvailableHeight = 820, preview = false }
        pageDef.Create(host, ctx)
        local function R(width)
            ctx.surfaceAvailableWidth = width or ctx.surfaceAvailableWidth
            pageDef.Refresh(host, ctx)
        end
        R()
        return A, A.Page.instance, R
    end
    -- Picks a plan dropdown entry the way the player does: open the menu and
    -- click the row whose option has this value.
    local function PickPlan(pageObj, value)
        local picker = pageObj.planPicker
        picker:Fire("OnClick")
        for _, button in ipairs(picker.menu.buttons) do
            if button:IsShown() and button.option and button.option.value == value then
                button:Fire("OnClick")
                return true
            end
        end
        picker.menu:Hide()
        return false
    end
    local function GenerateAndSave(A, pageObj, R)
        pageObj.result.run:Fire("OnClick")
        A.Session.RunToCompletion()
        R()
        pageObj.save:Fire("OnClick")
        R()
    end

    -- Same session.
    local A, P, R = Boot(nil)
    GenerateAndSave(A, P, R)
    local store = A.db
    Check(PlanCount(store) == 1 and store.plans["plan:1"] ~= nil, "B-004: first save creates plan:1")
    local first = Dump(store.plans["plan:1"])
    Check(PickPlan(P, "__new"), "B-004: new plan chosen from the plan dropdown")
    R()
    Check(A.Session.state.planID == nil and A.Session.state.round == 0, "B-004: new plan is an unsaved draft")
    -- Redraws with a programmatic picker value never load a plan.
    P.planPicker:SetValue("plan:1"); R(); R()
    Check(A.Session.state.planID == nil, "B-004: redraw does not reload the previous plan")
    GenerateAndSave(A, P, R)
    Check(PlanCount(store) == 2, "B-004: new plan saved as a second plan (" .. PlanCount(store) .. ")")
    Check(Dump(store.plans["plan:1"]) == first, "B-004: plan 1 unchanged after saving the new plan")
    Check(A.Session.state.planID ~= "plan:1", "B-004: new plan has its own ID")

    -- Reload from SavedVariables, then new → generate → save.
    local saved = Copy(YiboRosterForeverDB)
    saved.plans["plan:2"] = nil
    saved.current = "plan:1"
    A, P, R = Boot(saved)
    store = A.db
    Check(PlanCount(store) == 1, "B-004: reload keeps plan 1")
    first = Dump(store.plans["plan:1"])
    Check(PickPlan(P, "__new"), "B-004: new plan after reload")
    R()
    GenerateAndSave(A, P, R)
    Check(PlanCount(store) == 2 and Dump(store.plans["plan:1"]) == first, "B-004: reload → new → save keeps both plans")
    -- Also when the reloaded session first loads plan 1 from the dropdown.
    Check(PickPlan(P, "plan:1") and A.Session.state.planID == "plan:1", "B-004: plan 1 loaded from the dropdown")
    R()
    first = Dump(store.plans["plan:1"])
    PickPlan(P, "__new"); R()
    GenerateAndSave(A, P, R)
    Check(PlanCount(store) == 3 and Dump(store.plans["plan:1"]) == first, "B-004: load → new → save keeps plan 1")

    for _, lang in ipairs({ "zh", "en" }) do
        language = lang
        A, P, R = Boot(nil)
        local session = A.Session
        GenerateAndSave(A, P, R)
        local original = Dump(A.db.plans["plan:1"])
        Check(P.save.label:GetText() == A:T("savedPlan") and P.save.enabled == false, lang .. " saved feedback")
        P.newPlan:Fire("OnClick")
        P.save:Fire("OnClick")
        Check(not session.state.planID and PlanCount(A.db) == 1, lang .. " stale save click ignored before redraw")
        R()
        Check(not session.state.planID and P.save.label:GetText() == A:T("savePlan") and not P.copy:IsShown(),
            lang .. " new button detaches saved plan")
        GenerateAndSave(A, P, R)
        local second = Dump(A.db.plans["plan:2"])
        local before = Dump(session.GetPlan())
        A.ConditionEditor.Open(); R(540)
        local frame = A.ConditionEditor.frame
        frame.presets.professions:Fire("OnClick"); R()
        Check(#session.GetPlan().constraints == 9 and session.state.stale and frame.undoPreset:IsShown(), lang .. " nine roots")
        for _, button in ipairs({ frame.presets.professions, frame.presets.feeds, frame.presets.armor, frame.undoPreset }) do
            local _, _, _, x = button:GetPoint(1)
            Check(x >= 0 and x + button:GetWidth() <= frame.content:GetWidth(), lang .. " narrow preset fits")
        end
        frame.undoPreset:Fire("OnClick"); R()
        Check(Dump(session.GetPlan()) == before and not session.state.dirty and not session.state.stale, lang .. " undo restores result")
        frame.presets.feeds:Fire("OnClick"); R()
        frame.presets.armor:Fire("OnClick"); R()
        Check(#session.GetPlan().constraints == 3 and session.GetPlan().preferences[3] == "enchantByArmor", lang .. " combine presets")
        frame.undoPreset:Fire("OnClick"); R()
        frame.undoPreset:Fire("OnClick"); R()
        Check(Dump(session.GetPlan()) == before and not session.state.presetUndo, lang .. " cancel combined presets")
        frame.presets.feeds:Fire("OnClick"); R()
        frame.presets.armor:Fire("OnClick"); R()
        frame.done:Fire("OnClick"); R()
        local _, _, _, pickerRight = P.planPicker:GetPoint(1)
        Check(pickerRight - P.planPicker:GetWidth() >= 144 + core.UITheme.Geometry.mainInset, lang .. " narrow header clears tabs")
        Check(P.save.label:GetText() == A:T("updatePlan") and P.copy:IsShown(), lang .. " explicit update vs copy")
        local show, prompts = StaticPopup_Show, 0
        StaticPopup_Show = function() prompts = prompts + 1 end
        PickPlan(P, "plan:1"); R()
        StaticPopup_Show = show
        Check(prompts == 1 and session.state.planID == "plan:2" and session.state.dirty, lang .. " cancel dirty switch")
        P.copy:Fire("OnClick"); R()
        Check(session.state.planID == "plan:3" and not A.db.plans["plan:3"].result and Dump(A.db.plans["plan:2"]) == second,
            lang .. " copy preserves original, drops stale result")
        session.RemoveConstraint(1); R()
        P.save:Fire("OnClick"); R()
        Check(PlanCount(A.db) == 3 and #A.db.plans["plan:3"].plan.constraints == 2, lang .. " update only current")
        A, P, R = Boot(Copy(YiboRosterForeverDB))
        Check(not A.Session.state.planID and A.db.current == "plan:3" and Dump(A.db.plans["plan:1"]) == original
            and Dump(A.db.plans["plan:2"]) == second, lang .. " reload starts detached with old plans intact")
        Check(PickPlan(P, "plan:3") and #A.Session.GetPlan().constraints == 2, lang .. " reload edited copy")
    end
    language = "zh"

    -- Hardening: a deleted number is not handed out again, and a new plan
    -- never takes a name another saved plan already shows.
    A, P, R = Boot(nil)
    store = A.db
    GenerateAndSave(A, P, R)                      -- plan:1 / 方案 1
    A.Session.Delete("plan:1")
    R()
    PickPlan(P, "__new"); R()
    GenerateAndSave(A, P, R)
    local id = A.Session.state.planID
    Check(id ~= "plan:1" and store.plans[id].name ~= A:T("defaultPlanName", 1),
        "B-004: after deleting 方案 1 the next save is not 方案 1 again (" .. tostring(id) .. ")")
    A.Session.Rename(id, A:T("defaultPlanName", 3))
    PickPlan(P, "__new"); R()
    GenerateAndSave(A, P, R)
    local names = {}
    for _, entry in pairs(store.plans) do names[entry.name] = (names[entry.name] or 0) + 1 end
    local unique = true
    for _, n in pairs(names) do if n > 1 then unique = false end end
    Check(unique and PlanCount(store) == 2, "B-004: new plan name never repeats a saved plan name")
end

-------------------------------------------------------------------------------
-- Real Core (Forever manifest, isolated environment): the actual Entry and
-- AccountView register the entry, open the page on left click and build the
-- hover on this page; a reload-style second init registers nothing twice.
-------------------------------------------------------------------------------

do
    local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
    local env, realCore, event, flush = Boot("Forever", nil, nil, function(e)
        e.GetRealmName = function() return "" end
        e.TEST_GUID = "Player-1-A"
    end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(realCore:IsInitialized(), "real Core initialized")
    -- The harness environment falls back to _G; give it its own empty store.
    rawset(env, "YiboRosterForeverDB", { schema = 1, plans = {} })
    local roster = {}
    for path in io.lines("YiboRoster/YiboRoster_Forever.toc") do
        path = path:gsub("\r", "")
        if path:match("%.lua$") then
            local chunk = assert(loadfile("YiboRoster/" .. path)); setfenv(chunk, env); chunk("YiboRoster", roster)
        end
    end
    roster.startup.scripts.OnEvent(roster.startup, "PLAYER_LOGIN")
    roster.startup.scripts.OnEvent(roster.startup, "PLAYER_LOGIN")
    Check(roster.initialized == true, "real Core: roster initialized")
    local entries = 0
    for id, entry in pairs(realCore.Entry.businessEntries) do if entry.addonName == "YiboRoster" then entries = entries + 1 end end
    Check(entries == 1 and realCore.Entry.businessEntries.yrs ~= nil, "real Core: one entry")
    local channels = realCore.Entry:GetEntryChannels("yrs")
    Check(channels.builtinBar == false and channels.minimap == false and channels.broker == false,
        "real Core: every channel is off by default")
    Check(select(1, roster.RegisterEntry()) == roster.entry, "real Core: second registration returns the first entry")
    local function OnBar()
        for _, item in ipairs(realCore.Entry:GetBuiltinBarEntries()) do if item.id == "yrs" then return true end end
        return false
    end
    Check(not OnBar(), "real Core: entry not on the built-in bar by default")
    -- The player turns the built-in bar channel on in 设置 › 页面与入口.
    Check(realCore.Entry:SetEntryChannel("yrs", "builtinBar", true), "real Core: player enables the built-in bar")
    Check(OnBar(), "real Core: entry listed for the built-in bar once enabled")
    -- Left click opens the roster page in the unified window.
    Check(realCore.Entry:HandleEntryClick("yrs", "LeftButton"), "real Core: left click handled")
    local view = realCore.AccountView
    Check(view.frame and view.frame:IsShown() and view.activePageID == "roster", "real Core: left click opens the roster page")
    view.frame:Hide()
    -- Hover: Core builds the preview on the roster page frame.
    local anchor = env.CreateFrame("Button", nil, env.UIParent); anchor:SetSize(24, 24)
    Check(realCore.Entry:ShowEntryPreview("yrs", anchor, "builtinBar"), "real Core: hover accepted")
    flush()
    local instance = view.frame.instances.roster
    Check(view.frame.preview and instance and instance.hover and instance.hover:IsShown()
        and instance.hover.lastModel.empty == true, "real Core: hover shows the no-plan guide")
    realCore.Entry:CloseEntryPreview()
    -- Hover-only preview columns appear in Core 字段与悬停.
    local defs = view._pages.roster.GetPreviewFieldDefinitions()
    Check(#defs == 2 and view._pages.roster.GetPreviewFields().pending == true, "real Core: preview columns registered")
end

-- Missing keys between languages.
for key in pairs(locale.zh) do Check(locale.en[key] ~= nil, "en has " .. key) end
for key in pairs(locale.en) do Check(locale.zh[key] ~= nil, "zh has " .. key) end

print(string.format("UISmoke: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
