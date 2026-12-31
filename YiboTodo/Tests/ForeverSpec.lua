-- From repository root, Lua 5.1. Actual Core, Todo, TaskHub manifests and theme.
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("Todo Forever")
local check = C.Check
local function Load(env)
    local ns = {}
    for line in io.lines("YiboTodo/YiboTodo_Forever.toc") do
        if line:match("%.lua$") then
            local chunk = assert(loadfile("YiboTodo/" .. line))
            setfenv(chunk, env)("YiboTodo", ns)
        end
    end
    return ns
end
local A, now = nil, os.time()
local hub = H.Boot("Forever", { guid = "Player-R2-1", configure = function(env, core)
    env.YiboTodoDB = { marker = true }
    env.time = function(t) if t then return os.time(t) end; return now end
    env.WOW_PROJECT_ID = 19
    check(not Load(env).frame and not env.YiboTodoForeverDB, "misinstall")
    env.WOW_PROJECT_ID = 18
    local db = core.Database:GetDB()
    local id = "Player-Todo-2"
    db.characters.byID[id] = { id = id, guid = id, name = "Second", level = 31, realm = "", class = "DRUID" }
    db.characters.seenOrder[id] = 2
    core.Characters:InvalidateAllCache()
    A = Load(env)
    local login = A.frame.scripts.OnEvent
    env.YiboCore = nil
    login(A.frame, "PLAYER_LOGIN")
    check(not env.YiboTodoForeverDB and not A.ready, "core unavailable")
    env.YiboCore = core
    local checkVersion = core.CheckAPIVersion
    core.CheckAPIVersion = function() return false end
    login(A.frame, "PLAYER_LOGIN")
    check(not env.YiboTodoForeverDB and not A.ready, "outdated core")
    core.CheckAPIVersion = checkVersion
    login(A.frame, "PLAYER_LOGIN")
    check(A.ready, table.concat(env.TEST_MESSAGES, ";"))
    login(A.frame, "PLAYER_LOGIN")
    check(#core.Contracts:List("action.opportunities", { major = 1 }) == 1, "single registration")
end })
local e, core = hub.env, hub.core
local O = hub.addon.Opportunities
check(#O:GetProviderStatus() == 1 and hub.addon.Interests:IsEnabled(A.interest), "TaskHub discovery")
local page = e.CreateFrame("Frame")
page:SetSize(800, 540)
local ctx = core.AccountView:BuildContext(core.AccountView._pages.todo)
local c, alt = unpack(ctx.characters)
check(c and alt, "multiple characters")
A.Create(page); A.Refresh(page, ctx)
for _, width in ipairs({ 582, 800 }) do
    page:SetWidth(width); A.Refresh(page, ctx)
    local hint = page.labels[1]
    check(not page.headerBg:IsShown() and hint:GetText() == A.Text("empty") and hint:GetHeight() >= hint:GetStringHeight()
        and hint.points[1][3] == page.buttons[1].points[1][3] - page.buttons[1]:GetHeight() - 4, "instructions immediately under actions")
    check(page.buttons.used == 7 and page.labels.used == 7 and page.labels[6]:GetText() == core.Characters:FormatName(c, { nameMode = "short" }),
        "empty retains both pagers and roster")
end
local function Click(text)
    for i = 1, page.buttons.used do
        local b = page.buttons[i]
        if b.label:GetText():find(text, 1, true) then b.scripts.OnClick(b); return end
    end
    error("missing button " .. text)
end
local function Choose(index, value)
    local menu = page.menus[index]
    menu:Fire("OnClick")
    for _, button in ipairs(menu.menu.buttons) do
        if button.option.value == value then button:Fire("OnClick"); return end
    end
    error("missing option " .. value)
end
local function Visible(text)
    for _, pool in ipairs({ page.buttons, page.labels }) do
        for i = 1, pool.used do
            local control = pool[i]
            if (control.label or control):GetText():find(text, 1, true) then return true end
        end
    end
end
local T = A.Text
Click(T("observe"))
check(Visible(T("noSamples")) and not Visible("17187") and not Visible(T("unknown")), "quiet empty cooldowns")
check(not page.headerBg:IsShown(), "empty sample view clears the character header")
Click(T("add"))
local name = page.inputs.name
check(name:HasFocus(), "new plan autofocus")
name:InputText("　 "); name:ClearFocus(); Click(T("save"))
check(Visible(T("required")) and name:HasFocus() and #A.db.plans == 0, "blank rejected and focused")
name.composing = true
name:InputText("you")
local writes = name.textWrites
page:Fire("OnUpdate", 16); A.Refresh(page, ctx); Click(T("remind"))
check(name:HasFocus() and name.composing and name.textWrites == writes and name:GetText() == "you", "refresh preserves IME")
Click(T("save")); check(Visible(T("composing")) and #A.db.plans == 0, "do not save preedit")
name:InputText("邮箱"); name.composing = false
Click(T("save"))
check(not page.samples and Visible("邮箱") and A.db.plans[1].name == "邮箱", "commit before deferred callback, visible from cooldowns")
check(page.headerBg:IsShown() and page.labels[6].textColor[1] == core.UITheme.Colors.muted[1], "character header uses muted text")
Click("邮箱"); Click(T("delete")); Click(T("delete"))
check(not page.headerBg:IsShown() and Visible(T("empty")), "last deletion restores instructions")
check(core.Characters:GetCurrentID() == c.id, "fixture current first")
e.TEST_GUID = nil
Click(T("preset")); Click(T("save"))
check(Visible(T("noCurrent")) and #A.db.plans == 0 and page.draft.limited, "missing ID fails closed")
Click(T("cancel")); e.TEST_GUID = c.id
Click(T("add")); name:InputText("Locked")
check(not Visible(T("completion")) and Visible(T("eligible", 1)), "only current by default")
page.inputs.level:InputText("255"); Click(T("save"))
check(Visible(T("noneEligible")) and #A.db.plans == 0, "zero eligible blocked")
page.inputs.level:InputText("1"); Click(T("save"))
e.TEST_GUID = alt.id
A.Refresh(page, { characters = { alt, c } }); Click("Locked")
check(page.choice.mode == "selected" and page.draft.selected[c.id] and not page.draft.selected[alt.id], "switch retains creator")
Click(T("current")); check(page.draft.selected[alt.id] and not page.draft.selected[c.id], "explicit reassignment")
Click(T("selected")); Click(T("save"))
check(A.Eligible(A.db.plans[1], c) and not A.Eligible(A.db.plans[1], alt), "fixed assignment survives edit")
e.TEST_GUID = c.id
A.Refresh(page, ctx); Click("Locked"); Click(T("delete")); Click(T("delete"))
local many = { characters = { c, alt } }
local function Fill(n)
    for i = #many.characters + 1, n do
        many.characters[i] = { id = "Player-Test-" .. i, name = "Roster" .. i .. " LongFamilyName", level = 31 }
    end
    A.Refresh(page, many)
end
local function CheckLayout(expected)
    local boxes, cells = {}, 0
    for _, pool in ipairs({ page.buttons, page.labels, page.menus, page.inputs }) do
        for key, control in pairs(pool) do
            if (pool == page.inputs and control.active) or (type(key) == "number" and key <= pool.used) then
                local _, x, y = control:GetPoint(1)
                y = -y
                local right, bottom = x + control:GetWidth(), y + control:GetHeight()
                assert(x >= 0 and y >= 0 and right <= page:GetWidth() and bottom <= page:GetHeight(), "outside editor")
                for _, box in ipairs(boxes) do
                    assert(x >= box[3] or y >= box[4] or right <= box[1] or bottom <= box[2], "overlapping controls")
                end
                boxes[#boxes + 1] = { x, y, right, bottom }
                if pool == page.buttons and control.label:GetText():match("^%[[ x]%]") then cells = cells + 1 end
            end
        end
    end
    check(cells == expected, "visible roster cells: " .. expected)
end
page:SetSize(582, 456)
Fill(12); Click(T("add")); Click(T("selected")); CheckLayout(12)
check(not next(page.draft.selected) and Visible("Roster12") and not page.scripts.OnMouseWheel, "12 visible from empty")
Click("Roster12"); Click(T("all")); Click(T("current")); Click(T("selected"))
check(Visible("[x] Roster12") and Visible(T("chosen", 1)), "manual intent retained")
Fill(20); Click(T("selectAll")); Choose(1, "custom"); CheckLayout(20)
page:SetSize(800, 540); A.Refresh(page, many)
CheckLayout(20); check(Visible("Roster20") and not page.scripts.OnMouseWheel, "20 visible")
Fill(50); Click(T("selectAll")); page:Fire("OnMouseWheel", -10)
check(Visible("[x] Roster50") and Visible(T("chosen", 50)), "scroll and bulk selection")
Click(T("clear")); check(not next(page.draft.selected), "clear offscreen too")
Click(T("cancel")); A.Refresh(page, ctx)
Click(T("add")); Click(T("selected")); Click("[ ]"); Click("[ ]"); Click(T("shared")); Click(T("save"))
check(page.invalid == "required" and name:HasFocus() and page.draft.selected[c.id] and page.draft.selected[alt.id], "two selected and empty name")
name:InputText("共享"); Click(T("save"))
check(A.db.plans[1].shared and A.Eligible(A.db.plans[1], alt), "two selected shared save")
Click("[ ]"); Click("共享"); Click(T("current")); Click(T("save"))
check(A.db.plans[1].shared and A.State(A.db.plans[1], c, now) and not A.Eligible(A.db.plans[1], alt), "shared account progress survives narrowing")
Click("共享"); Click(T("delete")); Click(T("delete"))
Click(T("add")); name:InputText("Test plan"); page.inputs.note:InputText("Check this")
Choose(3, "fixed"); page.inputs.minutes:InputText("0")
Choose(3, "daily"); Choose(3, "fixed"); Click(T("save"))
check(Visible(T("badMinutes")) and page.inputs.minutes:HasFocus() and page.inputs.minutes:GetText() == "0", "field error after cycle switch")
Choose(3, "once"); Click(T("selected")); Click(T("save"))
check(Visible(T("badSelection")) and name:GetText() == "Test plan", "selection error preserves input")
Click(T("all")); Click(T("save"))
local p = A.db.plans[1]
check(p and p.note == "Check this", "UI input and save")
Click("[ ]"); check(A.State(p, c, now) and not A.State(p, alt, now), "independent")
Click("[x]"); check(A.State(p, c, now) == false, "undo")
Click("Test plan"); Click(T("shared")); Click(T("save")); p = A.db.plans[1]
Click("[ ]"); check(A.State(p, alt, now), "shared")
Click("[x]")
local req = { interests = { { id = A.interest } } }
check(#A.Evaluate(req).opportunities == 1, "shared reminder only once")
hub.addon.Context:SetReaders({ combat = function() return false end, bagItems = function() return {} end, uiMapID = function() return 1 end })
hub.event("PLAYER_ENTERING_WORLD", true, false); hub.run(2)
local rows = O:GetSnapshot().groups.current
check(#rows == 1 and rows[1].title == "Test plan", "actual TaskHub result")
check(O:Activate(rows[1].id, "openSource"), "open account page")
check(not core.AccountView._pages.todo.lastError, "hosted page")
local hosted = core.AccountView.frame.instances.todo
hosted.buttons[1]:Fire("OnClick")
local focused = hosted.inputs.name
focused.composing = true; focused:InputText("中文")
A.Changed(); hub.flush()
check(focused:HasFocus() and focused.composing and focused:GetText() == "中文", "queued hosted refresh during IME")
focused.composing = false; focused:Fire("OnUpdate", 0.1)
check(hosted.draft.name == "中文", "Core deferred IME commit")
for i = 1, hosted.buttons.used do
    if hosted.buttons[i].label:GetText() == T("cancel") then hosted.buttons[i]:Fire("OnClick"); break end
end
local filter = core.AccountView._pages.todo.characterFilter
check(filter.SetExpression(">=255") and #A.Evaluate(req).opportunities == 0, "global level filter")
check(filter.SetExpression("") and not filter.SetExpression("bad"), "global filter validation")
core.AccountView:ShowSettings("todo")
local panel
for _, row in ipairs(core.AccountView.frame.instances.settings.rows) do panel = row.todoSettings or panel end
check(panel and panel.alerts and panel.capture, "hosted settings")
panel.alerts.scripts.OnClick(panel.alerts)
check(A.db.alerts == false and #A.Evaluate(req).opportunities == 0, "global mute")
panel.alerts.scripts.OnClick(panel.alerts)
check(A.db.alerts and #A.Evaluate(req).opportunities == 1, "unmute")
p.remind = false; check(#A.Evaluate(req).opportunities == 0, "plan mute"); p.remind = true
Click("Test plan"); Click(T("delete")); Click(T("cancel")); check(#A.db.plans == 1, "cancel deletion")
Click(T("delete")); Click(T("delete")); check(#A.db.plans == 0, "confirm deletion")
Click(T("preset")); check(name:GetText() == T("mail"), "preset inside input")
name:InputText("改名"); for i = 1, #A.presets do Click(T("preset")) end
check(name:GetText() == "改名", "preset draft retained")
Click(T("cancel")); Click(T("preset")); Click(T("save")); check(A.db.plans[1].mode == "daily" and A.db.plans[1].selected[c.id] and not A.Eligible(A.db.plans[1], alt), "preset current only")
for _, mode in ipairs(A.modes) do
    local plan = A.Draft(2)
    plan.mode, plan.minutes = mode, 7
    check(A.Save(plan), mode)
    A.Toggle(plan, c)
    local done, due = A.State(plan, c, now)
    check(done, "completed " .. mode)
    if mode == "once" then check(not due, "once") else
        check(A.State(plan, c, due - 1) and not A.State(plan, c, due), "boundary " .. mode)
        local duration = mode == "daily" and 86400 or mode == "weekly" and 604800 or 420
        check(due > now and due <= now + duration and (mode == "after" and due == now + 420 or (due - plan.at) % duration == 0), "phase " .. mode)
    end
end
local plan = A.Draft(1)
plan.anchor = "2026-02-30 11:00"; check(not A.Save(plan), "invalid date")
plan.limited = true; plan.selected[c.id] = true
check(not A.Eligible(plan, alt), "assignment")
plan.level = 255; check(not A.Eligible(plan, c), "level")
plan.level, plan.profession = 1, 171
local current = core.Characters:GetCurrentID()
core.DataDomains.Get = function(_, id) return { state = "known", data = { professions = { { id = id == current and 171 or 197, name = id == current and "Alchemy" or "Tailoring" } } } } end
check(A.HasProfession(current, 171) and not A.HasProfession(current, 197), "profession")
local function No() return false end
local function Profession() return { professionID = 171, sourceCounter = 0 } end
local seconds = 120
e.ProfessionsFrame = { IsShown = function() return true end }
e.C_TradeSkillUI = { IsTradeSkillReady = function() return true end, IsTradeSkillLinked = No,
    IsTradeSkillGuild = No, IsTradeSkillGuildMember = No, IsNPCCrafting = No,
    GetBaseProfessionInfo = Profession, GetProfessionInfoByRecipeID = Profession,
    GetRecipeInfo = function(id) return { recipeID = id, learned = id == 17187, name = "Test" } end,
    GetRecipeCooldown = function() return seconds end }
hub.event("TRADE_SKILL_SHOW"); hub.flush()
local samples = A.db.samples[current]
check(samples[17187].untilAt == now + 120 and not samples[17559], "learned positive only")
e.C_TradeSkillUI.IsTradeSkillLinked = function() return true end
seconds = 0; A.Scan(); check(samples[17187].untilAt == now + 120, "foreign window rejected")
e.C_TradeSkillUI.IsTradeSkillLinked = No
A.Scan(); check(not samples[17187].untilAt, "zero unknown")
seconds = nil; A.Scan(); check(not samples[17187].untilAt, "nil unknown")
Click(T("observe")); check(page.samples, "CD matrix")
check(Visible("Test") and not Visible("17559"), "sample API title and missing recipe hidden")
samples[17187].name = nil; A.Refresh(page, ctx)
check(Visible(T("recipe17187")) and not Visible("17187"), "localized recipe fallback")
check(A.CharacterData(current), "cleanup inspect")
A.CharacterData(current, true); check(not A.CharacterData(current), "cleanup")
check(e.YiboTodoDB.marker and A.db == e.YiboTodoForeverDB, "independent stores")
core.Locale.previewLanguage = "en"
A.Refresh(page, ctx)
check(T("title") == "Account Tasks" and A.Title(A.db.plans[1]) == "Check mail", "English preset by stable ID")
Click(T("plans")); Click(T("preset")); Click(T("preset")); Click(T("selected")); Click("[ ]"); Click(T("save"))
local selected = A.db.plans[#A.db.plans]
check(selected.preset == "train" and selected.selected[c.id] and not A.Eligible(selected, alt), "English preset selection and assignment")
local preview = e.CreateFrame("Frame")
A.Create(preview); A.Refresh(preview, { preview = true, characters = ctx.characters })
check(preview.labels.used == 1 and preview.buttons.used == 0, "only assigned character in preview")
local legacy = A.db.plans[1]
legacy.limited = nil
A.Refresh(preview, { preview = true, characters = ctx.characters })
check(preview.labels.used == 2 and preview.buttons.used == 0, "legacy unrestricted preview")
local saved = A.db
local reboot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local env, _, event = reboot("Forever")
env.YiboTodoForeverDB = saved
event("ADDON_LOADED")
local nextSession = Load(env)
event("PLAYER_LOGIN")
check(nextSession.ready and nextSession.db.plans[#saved.plans].selected[c.id], "reload persistence")
local timer
e.C_Timer.NewTimer = function(delay, callback)
    timer = { delay = delay, fire = callback, Cancel = function(self) self.cancelled = true end }
    return timer
end
local timed = A.Draft(4); timed.minutes = 1
check(A.Save(timed), "interval save")
A.Toggle(timed, c)
check(timer and timer.delay <= 61, "earliest timer")
now = now + 61; timer.fire()
check(not A.State(timed, c, now), "expired without another edit")
page:SetSize(600, 388); page.rows = 1; A.Refresh(page, ctx)
Click(T("add")); name:SetText("只写名字"); Click(T("save"))
check(page.rows > 1 and Visible("只写名字") and A.db.plans[#A.db.plans].remind, "read live field without user callback and reveal last page")
Click(T("add")); name:InputText("Named options"); Choose(2, 171); Choose(1, 133469)
check(page.menus[2].label:GetText() == "Alchemy" and page.menus[1].label:GetText():find(T("mail"), 1, true), "named options")
Click(T("save"))
local named = A.db.plans[#A.db.plans]
check(named.profession == 171 and named.icon == 133469, "stable IDs")
Click("Named options"); Choose(1, "custom"); page.inputs.icon:InputText("0"); Click(T("save"))
check(Visible(T("badIcon")) and named.icon == 133469, "custom icon validation does not mutate plan")
page.inputs.icon:InputText("12345"); Click(T("save"))
check(A.db.plans[#A.db.plans].icon == 12345, "advanced file icon retained")
C.Done()
