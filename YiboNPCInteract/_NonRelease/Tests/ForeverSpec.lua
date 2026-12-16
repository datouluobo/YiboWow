local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local checker = Harness.Checker("NPCInteract Forever")
local check = checker.Check

local daily = { questID = 21, title = "Daily", frequency = 1 }
local weekly = { questID = 22, title = "Weekly", frequency = 2 }
local unknown = { questID = 23, title = "Unknown" }
local normal = { questID = 24, title = "Ordinary", frequency = 0 }
local rows = { { isHeader = true }, daily, weekly, unknown, normal }
local currentID, currentTitle = 6502, "Drakefire Amulet"
local accepted = {}
local packageRoot, corePackageRoot, mistsPackageRoot, mistsCorePackageRoot = arg[1], arg[2], arg[3], arg[4]
local function Configure(env)
    getmetatable(env.UIParent).__index.GetRegions = function() return end
    env.Enum = env.Enum or {}
    env.Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
    env.GetQuestID = function() return currentID end
    env.GetTitleText = function() return currentTitle end
    env.StaticPopupDialogs = {}
    env.StaticPopup_Show = function(key, text, _, data)
        env.TEST_PROTECTED_POPUP = { key = key, text = text, data = data }
    end
    env.C_GossipInfo.GetAvailableQuests = function()
        return env.TEST_AVAILABLE or { { questID = 6502, title = "Drakefire Amulet" }, { questID = 31, title = "Optional" },
            { questID = daily.questID, title = daily.title } }
    end
    env.C_GossipInfo.SelectAvailableQuest = function(id) env.TEST_PICKED = id end
    env.GetNumAvailableQuests = function() return #(env.TEST_AVAILABLE or {}) end
    env.GetAvailableQuestInfo = function(index)
        local offer = env.TEST_AVAILABLE and env.TEST_AVAILABLE[index]
        return false, nil, false, false, offer and offer.questID
    end
    env.GetAvailableTitle = function(index) return env.TEST_AVAILABLE[index].title end
    env.SelectAvailableQuest = function(index) env.TEST_PICKED = env.TEST_AVAILABLE[index].questID end
    env.C_GossipInfo.SelectActiveQuest = function(id) env.TEST_TURN_IN_CANDIDATE = id end
    env.GetQuestReward = function() env.TEST_TURNED_IN = env.TEST_TURN_IN_CANDIDATE end
    env.AcceptQuest = function() accepted[currentID] = true end
    env.ConfirmAcceptQuest = function() env.TEST_SHARE_ACCEPTS = (env.TEST_SHARE_ACCEPTS or 0) + 1 end
    env.C_QuestLog.GetNumQuestLogEntries = function() return #rows end
    env.C_QuestLog.GetInfo = function(index) return rows[index] end
    env.C_QuestLog.IsComplete = function(id) return id == weekly.questID end
    env.C_QuestLog.IsRepeatableQuest = function() return false end
    env.C_QuestLog.IsOnQuest = function(id)
        if accepted[id] then return true end
        for _, row in ipairs(rows) do if row.questID == id then return true end end
        return false
    end
    env.C_QuestLog.GetTitleForQuestID = function(id)
        for _, row in ipairs(rows) do if row.questID == id then return row.title end end
    end
    local selected, abandonID = 42
    env.C_QuestLog.GetSelectedQuest = function() return selected end
    env.C_QuestLog.SetSelectedQuest = function(id) selected = id end
    env.C_QuestLog.SetAbandonQuest = function() abandonID = selected end
    env.C_QuestLog.GetAbandonQuest = function() return abandonID end
    env.C_QuestLog.GetAbandonQuestItems = function() return abandonID == 92742 and { 99 } or nil end
    env.C_QuestLog.CanAbandonQuest = function(id) return id ~= 46 end
    env.C_QuestLog.AbandonQuest = function()
        if abandonID == 92742 then env.TEST_WELL_KIT = nil end
        accepted[abandonID] = nil
    end
    env.QuestMapQuestOptions_AbandonQuest = function(id) env.TEST_NATIVE_CONFIRM = id end
    env.StaticPopup_FindVisible = function(key)
        return key == "ABANDON_QUEST_WITH_ITEMS" and env.TEST_NATIVE_CONFIRM or nil
    end
    env.GossipFrame = { IsShown = function() return env.TEST_GOSSIP_OPEN end }
end

local function Boot(client, locale, saved)
    return Harness.Boot({
        client = client, locale = locale, coreRoot = client == "Forever" and corePackageRoot or "YiboCore",
        coreManifest = (client ~= "Forever" or not corePackageRoot) and ("YiboCore_" .. client .. ".toc") or nil,
        configure = Configure,
        addon = "YiboNPCInteract", registrationOwner = "YiboQuestBlocker", addonRoot = packageRoot or "YiboNPCInteract",
        addonManifest = not packageRoot and "YiboNPCInteract_Forever.toc" or nil, saved = saved,
    })
end

local function CheckPreviewPause(result)
    local view, yqb = result.Core.AccountView, result.env.YNI
    local entry = result.Core.Entry
    local methods = getmetatable(result.env.UIParent).__index
    methods.SetDesaturation = function(texture, amount) texture.desaturation = amount end
    local originalChannels = entry:GetEntryChannels("yqb")
    local barEnabled = entry:GetBuiltinBarSettings().enabled
    entry:SetEntryChannel("yqb", "builtinBar", true)
    entry:SetEntryChannel("yqb", "broker", true)
    entry:SetBuiltinBarEnabled(true)
    local broker = assert(result.env.LibStub("LibDataBroker-1.1"):GetDataObjectByName("YiboQuestBlocker"))
    local barButton
    for _, button in ipairs(result.Core.EntryBar.buttons) do
        if button.entryID == "yqb" then barButton = button; break end
    end
    assert(barButton, "YNI should appear in the information bar")
    yqb.SetProcessingOption("autoReject", true)
    yqb.SetProcessingOption("autoAbandon", true)
    yqb.SetProcessingOption("paused", false)
    if view.frame then view.frame:Hide() end
    assert(view:ShowPreview("quest-blocker"))
    local button = assert(view.frame.pageTitleControl, tostring(view._pages["quest-blocker"].lastError))
    local texture
    button.icon.SetTexture = function(_, path) texture = path end
    view:RefreshPage()
    check(button:GetParent() == view.frame.titleBar and button:IsShown() and button.label:GetText() == ""
        and texture == "Interface\\TimeManager\\PauseButton", "hover title shows icon-only pause")
    check(broker.icon:find("YiboNPCInteractIcon", 1, true) and not (barButton.pauseBadge and barButton.pauseBadge:IsShown()),
        "enabled YNI has the original icon in both entry channels")
    button:GetScript("OnClick")(button)
    result.Flush()
    local runtime = yqb.GetRuntimeSettings()
    check(runtime.paused and runtime.autoReject and runtime.autoAbandon
        and not yqb.IsAutoRejectEnabled() and not yqb.IsAutoAbandonEnabled()
        and texture == "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", "pause preserves choices and shows resume icon")
    check(broker.icon:find("YiboNPCInteractBrokerPaused", 1, true)
        and barButton.pauseBadge:IsShown() and barButton.icon.desaturation == 0.32,
        "hover pause updates the Broker texture and information bar badge")
    button:GetScript("OnClick")(button)
    result.Flush()
    check(yqb.IsAutoRejectEnabled() and yqb.IsAutoAbandonEnabled()
        and texture == "Interface\\TimeManager\\PauseButton", "resume restores both enabled actions")
    check(broker.icon:find("YiboNPCInteractIcon", 1, true) and not barButton.pauseBadge:IsShown()
        and barButton.icon.desaturation == 0, "hover resume restores the original colors and Broker texture")
    view:HidePreview()
    view:Toggle("quest-blocker")
    result.Flush()
    -- 2026-12-02: the main window now hosts the same pause button in its
    -- title bar (account-title-control:1); the toolbar no longer has a pause
    -- checkbox.
    local frame = view.frame
    local point, relative = button:GetPoint(1)
    check(frame.pageTitleControl == button and button:IsShown() and button:GetParent() == frame.titleBar
        and point == "RIGHT" and relative == frame.controls and texture == "Interface\\TimeManager\\PauseButton",
        "main window shows the same pause button in its title bar after resume")
    button:GetScript("OnClick")(button)
    check(broker.icon:find("YiboNPCInteractBrokerPaused", 1, true) and barButton.pauseBadge:IsShown(),
        "main window pause updates both entry channels")
    button:GetScript("OnClick")(button)
    entry:SetEntryChannel("yqb", "builtinBar", originalChannels.builtinBar)
    entry:SetEntryChannel("yqb", "broker", originalChannels.broker)
    entry:SetBuiltinBarEnabled(barEnabled)
end

-- Shared helpers for the 2026-12-02 footer/settings layout (no top toolbar,
-- no 运行 section).
local ZH = {
    quest = "屏蔽任务", global = "全局屏蔽", blocked = "已屏蔽任务（%d 个）",
    tipGlobal = "全局（所有角色）", sections = { "任务屏蔽", "NPC 自动化", "附着面板", "适配状态", "数据与缓存" },
}
local EN = {
    quest = "Blocked quests", global = "Block (all)", blocked = "Blocked quests (%d)",
    tipGlobal = "every character (global)",
    sections = { "Quest blocking", "NPC automation", "Attached panel", "Compatibility status", "Data and cache" },
}
local SECTION_FIELDS = { "blockingSection", "automationSection", "panelSection", "adapterSection", "dataSection" }
local FUNCTION_LABEL_KEYS = { "SETTINGS.AUTO_REJECT", "SETTINGS.AUTO_ABANDON", "PAGE.PAUSE" }

local function CollectTexts(frame, out)
    out = out or {}
    if type(frame.text) == "string" and frame.text ~= "" then out[#out + 1] = frame.text end
    for _, child in ipairs(frame.children or {}) do CollectTexts(child, out) end
    return out
end

local function OpenSettings(result)
    local view = result.Core.AccountView
    view:ShowSettings("quest-blocker")
    result.Flush()
    for _, row in ipairs(view.frame.instances.settings.rows) do
        if row.yqbSettings and row.yqbSettings:IsShown() then return row.yqbSettings end
    end
    error("YNI settings panel not hosted: " .. tostring(view._pages.settings.lastError))
end

local function IsRawKey(text)
    return type(text) ~= "string" or text == "" or text:match("^[%u_]+%.[%u_]+") ~= nil
end

-- The view filters now live in the footer (addPanel); there is no toolbar.
local function CountFooterCheckboxes(instance)
    local checkboxes = 0
    for _, child in ipairs(instance.addPanel.children) do
        if child.box and child.label and child:IsShown() then checkboxes = checkboxes + 1 end
    end
    return checkboxes
end

local function CheckSectionOrder(settings, expectAdapter, labels, label)
    local expected, titles = {}, {}
    for index, field in ipairs(SECTION_FIELDS) do
        if field ~= "adapterSection" or expectAdapter then
            expected[#expected + 1] = field
            titles[#titles + 1] = labels.sections[index]
        end
    end
    local same = #settings.sectionOrder == #expected
    local lastY = 1
    for index, field in ipairs(expected) do
        local section = settings[field]
        same = same and settings.sectionOrder[index] == field and section and section:IsShown()
            and section.title:GetText() == titles[index] and section.points[1][5] < lastY
        lastY = section and section.points[1][5] or lastY
    end
    check(same, "settings sectionOrder is 任务屏蔽 → NPC 自动化 → 附着面板"
        .. (expectAdapter and " → 适配状态" or "") .. " → 数据与缓存 " .. label)
    check(expectAdapter or not (settings.adapterSection and settings.adapterSection:IsShown()),
        "适配状态 only where the target has adapters " .. label)
    local rawKey = false
    for _, text in ipairs(CollectTexts(settings)) do
        if IsRawKey(text) then rawKey = true end
    end
    check(not rawKey, "settings show no raw locale keys " .. label)
end

-- Widths use Core's own measuring (Theme:MeasureText); in game it reads the
-- real font, in this fixture every UTF-8 character counts as 0.75em.
local widthReport = {}
local function CheckWidths(result, locale, client)
    local view, Theme, yqb = result.Core.AccountView, result.Core.UITheme, result.env.YNI
    local T = yqb.T
    local function Measure(size, text) return Theme:MeasureText(size, text) end
    local tag = client .. " " .. locale
    local minimum = Theme.Geometry.accountMinimumWidth
    view:Toggle("quest-blocker")
    result.Flush()
    check(view:SetWindowDimension("width", minimum), "window accepts the Core minimum width " .. tag)
    view:RefreshPage()
    result.Flush()
    local frame, instance = view.frame, view.frame.instances["quest-blocker"]
    local context = instance.context
    local roster = {
        { id = "test-short", name = "Li" },
        { id = "test-long", name = "LongCharacterName" },
        { id = "test-next", name = "Su" },
    }
    local _, widths = yqb.AccountPage.GetSurfaceMetrics({
        characters = roster, scope = "realm:test", GetFieldVisible = function() return true end,
    })
    check(widths["test-short"] < widths["test-long"] and widths["test-short"] == widths["test-next"],
        "each measured character column uses its own name " .. tag)
    local budget = widths["test-short"] + widths["test-long"]
    local function Width(character) return widths[character.id] end
    local shown, info = view:GetColumnPageByWidth("test-npc-widths", "characters", roster, budget, 0, Width, "test-next")
    check(info.page == 2 and #shown == 1 and shown[1] == roster[3], "initial page selects the current character " .. tag)
    view:SetColumnPage("test-npc-widths", "characters", 1, 2)
    shown, info = view:GetColumnPageByWidth("test-npc-widths", "characters", roster, budget, 0, Width, "test-next")
    check(info.page == 1 and #shown == 2 and shown[1] == roster[1] and shown[2] == roster[2],
        "an exact fit keeps both columns and preserves the selected page " .. tag)
    local inset = Theme:GetMatrixInsets(false)
    local surface = context.surfaceAvailableWidth
    local tableWidth = surface - inset.left - inset.right
    -- No top toolbar: the matrix header is anchored at the page's top inset,
    -- directly under the title bar.
    local headerPoint = instance.header.points[1]
    check(instance.toolbar == nil and headerPoint[1] == "TOPLEFT" and headerPoint[2] == instance
        and headerPoint[4] == inset.left and headerPoint[5] == -inset.top,
        "no toolbar row, matrix header directly under the title bar " .. tag)
    -- Footer: rebuild every control's horizontal span from its real anchors
    -- (footer = addPanel, spanning the table width) and check no overlap.
    local footer = instance.addPanel
    local footerWidth = tableWidth
    local spans = {}
    local function Span(name, control, left, row)
        spans[#spans + 1] = { name = name, left = left, right = left + control:GetWidth(), row = row }
    end
    local x = Theme.Space.xs
    if instance.manualLabel:IsShown() then
        local labelNeed = Measure(Theme.Font.assist, instance.manualLabel:GetText())
        spans[#spans + 1] = { name = "label", left = x, right = x + labelNeed, row = 1 }
        x = x + labelNeed + instance.manual.points[1][4]
    end
    Span("input", instance.manual, x, 1); x = x + instance.manual:GetWidth() + instance.addChar.points[1][4]
    Span("addChar", instance.addChar, x, 1); x = x + instance.addChar:GetWidth() + instance.addGlobal.points[1][4]
    Span("addGlobal", instance.addGlobal, x, 1)
    local addGlobalRight = x + instance.addGlobal:GetWidth()
    local filtersFit, filterRow, filtersUsed, filterRight = true, nil, 0, 0
    local rowStep = Theme.Size.standard + Theme.Space.xs
    for index, control in ipairs({ instance.daily, instance.normal, instance.hideComplete }) do
        local point = control.points[1]
        local row = math.floor(-point[5] / rowStep) + 1
        filtersFit = filtersFit and point[1] == "TOPRIGHT" and point[2] == footer and point[3] == "TOPRIGHT"
            and control:GetParent() == footer
            and control:GetWidth() >= Measure(Theme.Font.body, control.label:GetText()) + 26
            and (filterRow == nil or filterRow == row)
        filterRow = row
        if index == 3 then filterRight = -point[4] end
        Span("filter" .. index, control, footerWidth + point[4] - control:GetWidth(), row)
        filtersUsed = filtersUsed + control:GetWidth() + (index > 1 and Theme.Space.xxs or 0)
    end
    if instance.abandon then
        local point = instance.abandon.points[1]
        Span("abandon", instance.abandon, footerWidth + point[4] - instance.abandon:GetWidth(),
            math.floor(-point[5] / rowStep) + 1)
    end
    local inside, overlap = true, false
    for i, a in ipairs(spans) do
        if a.left < 0 or a.right > footerWidth then inside = false end
        for j = i + 1, #spans do
            local b = spans[j]
            if a.row == b.row and a.left < b.right and b.left < a.right then overlap = true end
        end
    end
    local filtersLeft = footerWidth - filterRight - filtersUsed
    check(filtersFit and filterRight == Theme.Space.xs and inside and not overlap
        and (filterRow > 1 or filtersLeft >= addGlobalRight + Theme.Space.sm),
        "footer filters right-aligned after 「+ 全局」, no overlap at minimum width " .. tag)
    local footerRows = 0
    for _, span in ipairs(spans) do footerRows = math.max(footerRows, span.row) end
    check(footer:GetHeight() == footerRows * Theme.Size.standard + (footerRows - 1) * Theme.Space.xs,
        "footer height matches its rows " .. tag)
    local toolbarUsed = string.format("rows %d, label %s, input %d, add %d+%d (ends %d), filters %d (row %d, x %d..%d), footer %d%s",
        footerRows, instance.manualLabel:IsShown() and "shown" or "placeholder", instance.manual:GetWidth(),
        instance.addChar:GetWidth(), instance.addGlobal:GetWidth(), addGlobalRight, filtersUsed, filterRow,
        filtersLeft, footerWidth - filterRight, footerWidth,
        instance.abandon and string.format(", abandon %d", instance.abandon:GetWidth()) or "")
    -- Header and columns: task + 全局屏蔽 + the first character column.
    local questNeed = Measure(Theme.Font.assist, T("PAGE.QUEST"))
    local globalNeed = Measure(Theme.Font.assist, T("PAGE.GLOBAL"))
    local globalWidth = instance.headerGlobal:GetWidth()
    local characterWidth = Theme:GetCharacterMatrixColumnWidth(context)
    local hasCharacters = #(context.characters or {}) > 0
    local fixed = instance.taskWidth + globalWidth
    local used = fixed + (hasCharacters and characterWidth or 0)
    check(questNeed <= instance.taskWidth - 12 and globalNeed + Theme.Table.cellPadding * 2 <= globalWidth
        and used <= tableWidth and (not hasCharacters or instance.headerCharacters[1]:IsShown()),
        "header, 全局屏蔽 and first character column fit at minimum width " .. tag)
    local groupNeed = Measure(Theme.Font.body, instance.rows[1].task:GetText())
    check(groupNeed + 28 <= tableWidth, "blocked group title fits at minimum width " .. tag)
    -- Title bar: identity + pause button + window controls never overlap.
    local titleText = frame.title:GetText()
    local titleNeed = titleText ~= "" and Measure(Theme.Font.title, titleText) or 0
    local controlWidth = instance.pauseButton:GetWidth() + Theme.Space.sm
    local windowControls = frame.controls:GetWidth()
    check(frame.pageTitleControl == instance.pauseButton and instance.pauseButton:IsShown()
        and titleNeed <= frame.title:GetWidth()
        and 16 + titleNeed + controlWidth + windowControls <= frame:GetWidth(),
        "title identity, pause button and window controls do not overlap at minimum width " .. tag)
    -- If Core drops the identity entirely, it must be because the bare page
    -- title would not fit even without the pause button (not caused by it).
    local bareTitle = Measure(Theme.Font.title, view._pages["quest-blocker"].title)
    local withoutControl = frame:GetWidth() - windowControls - 16 - (14 + Theme.Space.sm)
    check(titleText ~= "" or bareTitle > withoutControl,
        "pause button never hides a title that would otherwise fit " .. tag)
    local columns = math.floor((tableWidth - fixed) / characterWidth)
    -- Settings workbench at the same window width.
    local settings = OpenSettings(result)
    local panelWidth = settings:GetWidth()
    local settingsFit, widest, widestLabel, wrapped = true, 0, "", 0
    local orderRowsChecked = 0
    for _, field in ipairs(settings.sectionOrder) do
        local section = settings[field]
        if Measure(Theme.Font.body, section.title:GetText()) > panelWidth - 24 then settingsFit = false end
        for _, control in ipairs(section.checks or {}) do
            local text = control.label:GetText()
            local need = Measure(Theme.Font.body, text) + 26
            if need > widest then widest, widestLabel = need, text end
            local lines = math.max(1, math.floor((control:GetHeight() - Theme.Size.standard) / (Theme.Font.body + Theme.Space.xxs)) + 1)
            if lines > 1 then wrapped = wrapped + 1 end
            if Measure(Theme.Font.body, text) > (control:GetWidth() - 24) * lines
                or control:GetWidth() > panelWidth - 28 then settingsFit = false end
        end
        for _, button in ipairs({ section.clearButton, section.clearChoicesButton }) do
            if button and (Measure(Theme.Font.body, button.label:GetText()) > button:GetWidth()
                or button:GetWidth() > panelWidth - 28) then settingsFit = false end
        end
        if section.dropdown then
            if Measure(Theme.Font.body, section.label:GetText()) > section.label:GetWidth()
                or section.dropdown:GetWidth() > panelWidth - 28 then settingsFit = false end
        end
        -- Automation priority rows (2026-12-05): rank dropdown + label, the
        -- quest rows with their own checkbox (24 px box and gap).
        for _, row in ipairs(section.orderList or {}) do
            local _, _, _, x, y = row.dropdown:GetPoint(1)
            local labelRoom = row.toggle and row.toggle:GetWidth() - 24 or row.label:GetWidth()
            orderRowsChecked = orderRowsChecked + 1
            if Measure(Theme.Font.body, row.label:GetText()) > labelRoom
                or (row.toggle and x + row.dropdown:GetWidth() + row.toggle:GetWidth() > panelWidth)
                or Measure(Theme.Font.body, row.dropdown.label:GetText()) + 40 > row.dropdown:GetWidth()
                or x + row.dropdown:GetWidth() > panelWidth or -y + row.dropdown:GetHeight() > section:GetHeight() then
                settingsFit = false
            end
        end
    end
    check(settingsFit, "every settings title, checkbox, dropdown and button fits at minimum width " .. tag)
    check(orderRowsChecked == 8, "all eight automation priority rows measured " .. tag)
    widthReport[#widthReport + 1] = string.format(
        "  %-12s window=%d nav=%d controls=%d surface=%d table=%d | footer %s | task %d (header %d) global %d (header %d) char %d x%d chars, %d fit | title %q %d/%d (bare title %d vs %d without button) | settings panel=%d widest check %d, %d wrapped, blocking cols=%d",
        tag, frame:GetWidth(), frame.nav:GetWidth(), windowControls, surface, tableWidth, toolbarUsed,
        instance.taskWidth, questNeed, globalWidth, globalNeed, characterWidth, #(context.characters or {}), columns,
        titleText, titleNeed, frame.title:GetWidth(), bareTitle, withoutControl, panelWidth, widest, wrapped,
        (yqb.SettingsCheckboxColumns(yqb.BlockingOptions, panelWidth)))
    view:ResetWindowSize()
    result.Flush()
end

for _, locale in ipairs({ "zhCN", "enUS" }) do
    local result = Boot("Forever", locale, { YiboNPCInteractDB = { marker = "mists" } })
    local env, yqb = result.env, result.env.YNI
    check(yqb.initialized and result.counts.RegisterPage == 1 and result.counts.RegisterBusinessEntry == 1, "single startup " .. locale)
    check(env.YiboNPCInteractDB.marker == "mists" and yqb.GetDatabase() == env.YiboNPCInteractForeverDB, "isolated store")
    check(yqb.GetProcessMode() == "notify" and yqb.GetLevelFilterExpr() == "", "Forever defaults")
    check(yqb.Initialize() and result.counts.RegisterPage == 1, "repeat init")
    local log = yqb.ReadQuestLog()
    check(#log == 4 and log[1].isDaily and log[2].isWeekly and log[2].isComplete, "native log projection")
    check(log[3].isRecurring == nil and log[4].isRecurring == false, "unknown differs from ordinary")
    check(#yqb.GetCurrentQuestList() == 3, "hide ready-to-turn-in")
    yqb.GetDatabase().filters.showNormal = false
    check(#yqb.GetCurrentQuestList() == 1, "recurring-only filter excludes unknown frequency")
    yqb.GetDatabase().filters.showNormal = true
    rows[1].isCollapsed = true
    local _, hasCollapsed = yqb.GetCurrentQuestList()
    check(hasCollapsed, "collapsed native log is identified")
    rows[1].isCollapsed = nil
    result.Event("GOSSIP_SHOW")
    check(#yqb.GetQuestOffers() == 2, "offers exclude current log")
    yqb.AddBlock(6502, "global", "Drakefire Amulet")
    local popup = env.TEST_PROTECTED_POPUP
    check(popup and not yqb.GetBlockScope(6502), "protected rules require confirmation before saving")
    env.StaticPopupDialogs[popup.key].OnAccept(nil, popup.data)
    check(yqb.GetBlockScope(6502) == "global" and yqb.GetQuestProtection(6502), "protected rule stored and identified")
    check(yqb.GetQuestName(6502) == "Drakefire Amulet", "unaccepted title retained")
    yqb.SetProcessMode("paused")
    check(yqb.IsProcessingPaused(), "pause mode selected")
    yqb.SetProcessMode("notify")
    result.Event("QUEST_DETAIL")
    result.Event("GOSSIP_CLOSED")
    check(#yqb.GetQuestOffers() == 1, "single quest survives gossip-to-detail transition")
    result.Event("QUEST_FINISHED")
    check(#yqb.GetQuestOffers() == 0, "close clears session")
    result.Event("QUEST_ACCEPT_CONFIRM", "Party member", "Shared", 41)
    check(yqb.GetQuestOffers()[1].id == 41, "share uses event ID")
    accepted[41] = true
    result.Event("QUEST_ACCEPTED", 41)
    check(#yqb.GetQuestOffers() == 0, "accepted no longer offered")
    accepted[41] = nil
    result.Core.AccountView:ShowPage("quest-blocker")
    result.Flush()
    check(not result.Core.AccountView._pages["quest-blocker"].lastError and #env.TEST_ERRORS == 0, "account window renders")
    local nextSession = Boot("Forever", locale, { YiboNPCInteractForeverDB = Harness.Copy(yqb.GetDatabase()) })
    check(nextSession.env.YNI.GetBlockScope(6502) == "global", "rule survives reload")

    yqb.AddBlock(45, "global", "Ordinary offer")
    yqb.AddBlock(46, "global", "Locked offer")
    yqb.AddBlock(92742, "char", "Testing the Wells")
    yqb.SetProcessMode("abandon")
    env.TEST_GOSSIP_OPEN = true
    accepted[45] = true
    result.Event("QUEST_ACCEPTED", 45)
    result.Flush()
    check(accepted[45], "auto-accepted quest stays during NPC interaction")
    env.TEST_GOSSIP_OPEN = false
    result.Event("GOSSIP_CLOSED")
    result.Flush()
    check(not accepted[45] and yqb.GetQuestHandlingStatus(45) == "FOREVER.ABANDON_DONE"
        and env.C_QuestLog.GetSelectedQuest() == 42, "ordinary auto-accepted quest removed, selection restored")
    accepted[92742] = true
    env.TEST_WELL_KIT = true
    result.Event("QUEST_ACCEPTED", 92742)
    result.Flush()
    check(not accepted[92742] and not env.TEST_WELL_KIT and not env.TEST_NATIVE_CONFIRM
        and yqb.GetQuestHandlingStatus(92742) == "FOREVER.ABANDON_DONE"
        and env.C_QuestLog.GetSelectedQuest() == 42, "Testing the Wells uses direct abandonment without opening confirmation")
    accepted[46] = true
    result.Event("QUEST_ACCEPTED", 46)
    result.Flush()
    check(accepted[46] and yqb.GetQuestHandlingStatus(46) == "FOREVER.ABANDON_MANUAL", "locked quest reports manual handling")
    accepted[46] = nil
    accepted[45] = true
    result.Event("QUEST_ACCEPTED", 45)
    accepted[45] = nil
    result.Event("QUEST_TURNED_IN", 45)
    result.Flush()
    check(not yqb.GetQuestHandlingStatus(45) and yqb.IsQuestBlocked(45), "normal turn-in preserves rule without claiming abandonment")
    accepted[45] = true
    result.Event("QUEST_ACCEPTED", 45)
    yqb.SetProcessMode("paused")
    result.Flush()
    check(accepted[45], "pause cancels queued abandonment")
    accepted[45] = nil

    env.TEST_AVAILABLE = {
        { questID = 92742, title = "Testing the Wells" },
        { questID = 92744, title = "The Coast Isn't Clear" },
        { questID = 92745, title = "Another unblocked offer" },
    }
    local nativeGossip = env.C_GossipInfo.GetAvailableQuests
    local nativeSelect = env.SelectAvailableQuest
    yqb.SetProcessMode("direct")
    result.Event("GOSSIP_SHOW")
    local ordered = env.C_GossipInfo.GetAvailableQuests()
    check(#ordered == 3 and ordered[1].questID == 92744 and ordered[2].questID == 92745
        and ordered[3].questID == 92742 and env.TEST_AVAILABLE[1].questID == 92742,
        "first-choice automation can continue, order of allowed offers preserved and native data untouched")
    check(yqb.GetQuestOffers()[1].id == 92742, "YQB still sees blocked candidate")
    env.C_GossipInfo.SelectActiveQuest(22)
    env.GetQuestReward()
    check(env.TEST_TURNED_IN == 22, "same NPC active quest turns in normally")
    env.C_GossipInfo.SelectAvailableQuest(92742)
    check(not env.TEST_PICKED, "blocked ID never reaches native gossip selection")
    env.C_GossipInfo.SelectAvailableQuest(ordered[1].questID)
    currentID = env.TEST_PICKED
    env.AcceptQuest()
    check(currentID == 92744 and accepted[92744], "unblocked first eligible offer accepted")
    currentID = 92742
    env.AcceptQuest()
    check(not accepted[92742], "direct quest detail accept denied")
    currentID = 6502
    env.AcceptQuest()
    check(accepted[6502], "known protected quest still passes through")
    accepted[6502] = nil
    result.Event("QUEST_ACCEPT_CONFIRM", "Party member", "Testing the Wells", 92742)
    env.ConfirmAcceptQuest()
    result.Event("QUEST_ACCEPT_CONFIRM", "Party member", "Another quest", 92745)
    env.ConfirmAcceptQuest()
    check(env.TEST_SHARE_ACCEPTS == 1, "only verified matching share ID denied")
    local _, _, _, _, greetingID = env.GetAvailableQuestInfo(1)
    check(greetingID == 92744 and env.GetAvailableTitle(1) == env.TEST_AVAILABLE[2].title,
        "indexed greeting title and quest ID align for the first eligible offer")
    env.TEST_PICKED = nil
    env.SelectAvailableQuest(3)
    check(not env.TEST_PICKED, "indexed greeting blocks Testing the Wells")
    env.SelectAvailableQuest(1)
    check(env.TEST_PICKED == 92744, "indexed greeting selects the same ID that was displayed")
    yqb.SetProcessMode("paused")
    env.SelectAvailableQuest(1)
    check(env.TEST_PICKED == 92744, "mode switch preserves rendered greeting indexes until close")
    result.Event("QUEST_FINISHED")
    check(env.C_GossipInfo.GetAvailableQuests == nativeGossip and env.SelectAvailableQuest == nativeSelect,
        "leaving direct mode restores native APIs")
    accepted[92744] = nil
    local view = result.Core.AccountView
    local labels = locale == "zhCN" and ZH or EN
    view:Toggle("quest-blocker")
    result.Flush()
    local instance = view.frame.instances["quest-blocker"]
    -- No toolbar: the three view filters (日常 / 普通 / 隐藏已完成) live in
    -- the footer beside 「+ 全局」; no function switch is on the page.
    local footerTexts = table.concat(CollectTexts(instance.addPanel), "\n")
    local functionLabelFound = false
    for _, key in ipairs(FUNCTION_LABEL_KEYS) do
        if footerTexts:find(yqb.T(key), 1, true) then functionLabelFound = true end
    end
    check(instance.toolbar == nil and CountFooterCheckboxes(instance) == 3 and not instance.processingChecks and not functionLabelFound
        and instance.daily:GetParent() == instance.addPanel and instance.addGlobal:GetParent() == instance.addPanel
        and instance.daily.label:GetText() == yqb.T("PAGE.DAILY") and instance.normal.label:GetText() == yqb.T("PAGE.NORMAL")
        and instance.hideComplete.label:GetText() == yqb.T("PAGE.HIDE_COMPLETE"),
        "footer holds the view filters, no toolbar and none of 自动拒绝/自动放弃/暂停 " .. locale)
    -- Filters keep their behaviour and saved keys.
    local filterDB = yqb.GetDatabase().filters
    local savedFilters = { filterDB.showDaily, filterDB.showNormal, filterDB.hideComplete }
    local filterKeys = { "showDaily", "showNormal", "hideComplete" }
    local filtersToggle = true
    for index, control in ipairs({ instance.daily, instance.normal, instance.hideComplete }) do
        local before = control:GetChecked()
        control:GetScript("OnClick")(control)
        filtersToggle = filtersToggle and control:GetChecked() == not before and filterDB[filterKeys[index]] == not before
        control:GetScript("OnClick")(control)
        filtersToggle = filtersToggle and filterDB[filterKeys[index]] == savedFilters[index]
    end
    result.Flush()
    check(filtersToggle, "footer filters toggle showDaily/showNormal/hideComplete " .. locale)    -- Header, group and cell tooltip texts (literal zh/en, never raw keys).
    local blockedCount = #yqb.GetBlockedQuestList()
    check(instance.headerTask:GetText() == labels.quest and instance.headerGlobal:GetText() == labels.global,
        "matrix header reads 屏蔽任务 / 全局屏蔽 " .. locale)
    local groupTitle = instance.rows[1].task:GetText()
    check(groupTitle == string.format(labels.blocked, blockedCount) and not IsRawKey(groupTitle),
        "Forever blocked group title is real text " .. locale .. ": " .. tostring(groupTitle))
    local anyRaw = false
    for index = 1, instance.rowCount do
        if IsRawKey(instance.rows[index].task:GetText()) then anyRaw = true end
    end
    check(not anyRaw, "no matrix row shows a raw locale key " .. locale)
    local questRow = instance.rows[2]
    local currentName = env.YiboCore.Characters:FormatName(env.YiboCore.Characters:GetCurrent({ identityOnly = true }), { nameMode = "short" })
    local cell = questRow and questRow.cells[1]
    check(questRow and questRow.global.tooltipText == yqb.T("PAGE.TOOLTIP_BLOCK_GLOBAL")
        and questRow.global.tooltipText:find(labels.tipGlobal, 1, true)
        and cell and cell.tooltipText == yqb.T("PAGE.TOOLTIP_BLOCK_CHARACTER", currentName)
        and cell.tooltipText:find(currentName, 1, true) and not IsRawKey(cell.tooltipText),
        "global and character cells explain what checking does " .. locale)
    env.GameTooltip.lines = nil
    questRow.global:Fire("OnEnter")
    local tipLines = {}
    for _, line in ipairs(env.GameTooltip.lines or {}) do tipLines[#tipLines + 1] = line.text end
    check(tipLines[1] == questRow.global.tooltipTitle and tipLines[2] == questRow.global.tooltipText,
        "hovering a matrix cell shows its tooltip " .. locale)
    questRow.global:Fire("OnLeave")
    -- Main-page title-bar pause button.
    local pauseButton = instance.pauseButton
    local function Paused() return yqb.GetRuntimeSettings().paused == true end
    local wasPaused = Paused()
    check(view.frame.pageTitleControl == pauseButton and pauseButton:IsShown()
        and pauseButton:GetParent() == view.frame.titleBar and select(2, pauseButton:GetPoint(1)) == view.frame.controls
        and pauseButton.state == (wasPaused and "selected" or "default"),
        "main page shows the pause button left of the window controls " .. locale)
    -- Record the icon tint: running green (success), paused red (limitReached).
    local tintIcon, lastTint = pauseButton.icon, nil
    local originalTint = tintIcon.SetVertexColor
    tintIcon.SetVertexColor = function(self, r, g, b, a)
        lastTint = { r, g, b }
        if originalTint then return originalTint(self, r, g, b, a) end
    end
    local function TintIs(key)
        local want = result.Core.UITheme.Colors[key]
        return lastTint and lastTint[1] == want[1] and lastTint[2] == want[2] and lastTint[3] == want[3]
    end
    pauseButton:GetScript("OnClick")(pauseButton)
    result.Flush()
    check(Paused() == not wasPaused and pauseButton.state == (wasPaused and "default" or "selected"),
        "main title-bar pause button toggles paused " .. locale)
    check(TintIs(Paused() and "limitReached" or "success"),
        "pause icon tint follows state (running green, paused red) " .. locale)
    pauseButton:GetScript("OnClick")(pauseButton)
    result.Flush()
    check(Paused() == wasPaused and TintIs(Paused() and "limitReached" or "success"),
        "pause icon tint switches back " .. locale)
    pauseButton:GetScript("OnClick")(pauseButton)
    result.Flush()
    tintIcon.SetVertexColor = originalTint
    local settings = OpenSettings(result)
    CheckSectionOrder(settings, false, labels, locale)
    -- Settings: no 运行 section and no pause checkbox anywhere; the title-bar
    -- button (main window + hover) is the only pause control.
    local pauseCheck = false
    for _, field in ipairs(settings.sectionOrder) do
        for _, control in ipairs(settings[field].checks or {}) do
            if control.optionKey == "paused" then pauseCheck = true end
        end
    end
    local settingsTexts = table.concat(CollectTexts(settings), "\n")
    check(settings.runSection == nil and not pauseCheck and yqb.RunOptions == nil and yqb.LayoutRunSection == nil
        and not settingsTexts:find(locale == "zhCN" and "暂停全部处理" or "Pause all handling", 1, true),
        "settings has no 运行 section or pause checkbox " .. locale)
    local blockChecks = settings.blockingSection.checks
    check(#blockChecks == 3 and blockChecks[1].optionKey == "autoReject" and blockChecks[2].optionKey == "autoAbandon",
        "settings 任务屏蔽 holds 自动拒绝/自动放弃/聊天提示 " .. locale)
    check(not view.frame.pageTitleControl, "settings workbench has no pause title control " .. locale)
    local function Click(control) control:GetScript("OnClick")(control) end
    -- Pause sync is now between the main title bar and the hover title bar.
    view:Toggle("quest-blocker")
    result.Flush()
    if not Paused() then pauseButton:GetScript("OnClick")(pauseButton); result.Flush() end
    check(Paused() and view.frame.pageTitleControl == pauseButton and pauseButton.state == "selected",
        "main title-bar button pauses " .. locale)
    local fields = view:GetFieldDefinitions("quest-blocker")
    check(view:MoveField("quest-blocker", fields, fields, "characters", "global", false),
        "character block can move before the global column " .. locale)
    result.Flush()
    check(instance.characterColumnsX < instance.globalColumnX, "saved field order moves the actual main columns " .. locale)
    view.frame:Hide()
    view:ShowPreview("quest-blocker")
    check(instance.characterColumnsX < instance.globalColumnX, "hover follows the same column order " .. locale)
    view:ResetFieldOrder("quest-blocker")
    check(view.frame.pageTitleControl == pauseButton and pauseButton.state == "selected"
        and pauseButton:GetParent() == view.frame.titleBar, "hover preview shows the same paused state " .. locale)
    -- Resume from the hover title bar; the main window reflects it.
    pauseButton:GetScript("OnClick")(pauseButton)
    result.Flush()
    check(not Paused() and pauseButton.state == "default", "hover title-bar button resumes " .. locale)
    view:HidePreview()
    view:Toggle("quest-blocker")
    result.Flush()
    check(view.frame.pageTitleControl == pauseButton and pauseButton.state == "default",
        "hover resume appears on the main title-bar button " .. locale)
    settings = OpenSettings(result)
    blockChecks = settings.blockingSection.checks
    if not blockChecks[1]:GetChecked() then Click(blockChecks[1]) end
    if not blockChecks[2]:GetChecked() then Click(blockChecks[2]) end
    check(blockChecks[1]:GetChecked() and blockChecks[2]:GetChecked()
        and yqb.IsAutoRejectEnabled() and yqb.IsAutoAbandonEnabled(), "both automation checkboxes apply independently")
    currentID = 92742
    env.AcceptQuest()
    check(not accepted[92742], "reject works with abandonment enabled")
    accepted[45] = true
    result.Event("QUEST_ACCEPTED", 45)
    result.Flush()
    check(not accepted[45], "abandonment works with rejection enabled")
    view:Toggle("quest-blocker")
    result.Flush()
    pauseButton:GetScript("OnClick")(pauseButton)
    result.Flush()
    local runtime = yqb.GetRuntimeSettings()
    check(runtime.autoReject and runtime.autoAbandon and runtime.paused
        and not yqb.IsAutoRejectEnabled() and not yqb.IsAutoAbandonEnabled(), "pause preserves both choices")
    check(pauseButton.state == "selected" and view.frame.pageTitleControl == pauseButton
        and CountFooterCheckboxes(instance) == 3, "paused state shows on the main title-bar button")
    pauseButton:GetScript("OnClick")(pauseButton)
    result.Flush()
    settings = OpenSettings(result)
    check(not Paused() and settings.blockingSection.checks[1]:GetChecked() and settings.blockingSection.checks[2]:GetChecked(),
        "title-bar resume keeps both choices")
    view:Toggle("quest-blocker")
    result.Flush()
    pauseButton:GetScript("OnClick")(pauseButton)
    result.Flush()    local resumed = Boot("Forever", locale, { YiboNPCInteractForeverDB = Harness.Copy(yqb.GetDatabase()) }).env.YNI
    resumed.SetProcessingOption("paused", false)
    check(resumed.IsAutoRejectEnabled() and resumed.IsAutoAbandonEnabled(), "both choices resume after reload and unpause")
    CheckPreviewPause(result)
    CheckWidths(result, locale, "Forever")
    currentID = 6502
end

for _, locale in ipairs({ "zhCN", "enUS" }) do
    local mists = Harness.Boot({
        client = "Mists", locale = locale, coreRoot = mistsCorePackageRoot or "YiboCore",
        coreManifest = not mistsCorePackageRoot and "YiboCore_Mists.toc" or nil,
        addon = "YiboNPCInteract", registrationOwner = "YiboQuestBlocker", addonRoot = mistsPackageRoot or "YiboNPCInteract",
        addonManifest = not mistsPackageRoot and "YiboNPCInteract_Mists.toc" or nil,
        -- Fixture gap only: the settings host hides FontStrings via GetRegions.
        configure = function(env) getmetatable(env.UIParent).__index.GetRegions = function() return end end,
    })
    if locale == "zhCN" then CheckPreviewPause(mists) end
    local labels = locale == "zhCN" and ZH or EN
    mists.env.YNI.AddBlock(31, "global", "Optional")
    mists.Core.AccountView:Toggle("quest-blocker")
    mists.Flush()
    local instance = mists.Core.AccountView.frame.instances["quest-blocker"]
    check(instance.rows[1].task:GetText() == string.format(labels.blocked, #mists.env.YNI.GetBlockedQuestList())
        and instance.headerTask:GetText() == labels.quest and instance.headerGlobal:GetText() == labels.global
        and CountFooterCheckboxes(instance) == 3 and instance.toolbar == nil, "Mists header, group title and footer filters " .. locale)
    CheckSectionOrder(OpenSettings(mists), true, labels, "Mists " .. locale)
    CheckWidths(mists, locale, "Mists")
    check(#mists.env.TEST_ERRORS == 0, "Mists renders without Lua errors " .. locale)
end
print("Width check at Core accountMinimumWidth (Core MeasureText):")
for _, line in ipairs(widthReport) do print(line) end

local wrong = Boot("Mists", "enUS", { YiboNPCInteractForeverDB = { marker = "forever" } })
check(not wrong.env.YNI.initialized and wrong.env.YiboNPCInteractForeverDB.marker == "forever"
    and wrong.counts.RegisterPage == 0, "wrong client does not initialize")

local oldCore = Harness.Boot({
    client = "Mists", coreRoot = "YiboCore", coreManifest = "YiboCore_Mists.toc",
    addon = "YiboNPCInteract", addonRoot = "YiboNPCInteract", addonManifest = "YiboNPCInteract_Mists.toc",
    afterCore = function(_, core) core.Capabilities._items["account-entry"] = 2 end,
})
check(not oldCore.env.YNI.initialized and not oldCore.env.YiboNPCInteractDB
    and oldCore.counts.RegisterPage == 0, "Core without stateful business entry support stops before writing the store")

for _, savedMode in ipairs({ "paused", "notify", "abandon", "direct" }) do
    local oldSave = { schemaVersion = 1, settings = { runtime = { processMode = savedMode } },
        globalBlocked = { [92742] = true } }
    local upgraded = Boot("Forever", "zhCN", { YiboNPCInteractForeverDB = oldSave })
    check(upgraded.env.YNI.GetProcessMode() == savedMode and upgraded.env.YNI.IsQuestBlocked(92742),
        "previous rule and selected mode survive upgrade: " .. savedMode)
    if savedMode == "direct" then
        check(not upgraded.env.YNI.IsAutoAbandonEnabled(), "Forever legacy direct did not imply abandonment")
    end
end

os.exit(checker.Report() and 0 or 1)
