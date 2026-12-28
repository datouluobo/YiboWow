local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local dual = { "YiboAltoBoss", "YiboAutoOpen", "YiboBuilds", "YiboCrafting", "YiboCurrency", "YiboMail", "YiboQuestBlocker", "YiboReputation", "YiboVault" }
local mists = { "YiboMounts", "YiboLegendary", "YiboTaskHub", "YiboTodo" }

local function Configure(env)
    env.Enum = env.Enum or {}
    env.Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
    env.C_QuestLog.GetInfo = function() end
    env.C_QuestLog.IsComplete = function() return false end
    env.C_QuestLog.IsRepeatableQuest = function() return false end
    env.C_QuestLog.IsOnQuest = function() return false end
    env.C_QuestLog.GetTitleForQuestID = function() end
    env.GetQuestID = function() end
    env.GetTitleText = function() end
    env.UIParent:SetSize(1280, 720)
    env.UnitLevel = function() return 90 end
    local methods = getmetatable(env.UIParent).__index
    methods.SetInventoryItem = function() return false end
    methods.GetSpell = function() end
    methods.HasFocus = function(self) return self.focused == true end
    methods.Disable = function(self) self:SetEnabled(false) end
    methods.Enable = function(self) self:SetEnabled(true) end
    function methods:IsEnabled() return self.enabled ~= false end
    local create = env.CreateFrame
    function env.CreateFrame(...)
        local frame = create(...)
        frame.enabled = nil
        return frame
    end
    local texture, fontString = methods.CreateTexture, methods.CreateFontString
    local function Region(createRegion, self, ...)
        local region = createRegion(self, ...)
        self.regions = self.regions or {}
        self.regions[#self.regions + 1] = region
        return region
    end
    function methods:CreateTexture(...) return Region(texture, self, ...) end
    function methods:CreateFontString(...) return Region(fontString, self, ...) end
    function methods:GetRegions() return unpack(self.regions or {}) end
    env.C_Map.GetMapChildrenInfo = function() return {} end
    env.C_Map.GetMapInfo = function() return nil end
    env.CreateVector2D = function(x, y)
        return { x = x, y = y, GetXY = function(self) return self.x, self.y end,
            SetXY = function(self, newX, newY) self.x, self.y = newX, newY end }
    end
end

local function Run(target, language)
    local addons = {}
    if target ~= "Retail" then
        for _, name in ipairs(dual) do
            addons[#addons + 1] = { root = name, name = name, manifest = name .. "_" .. target .. ".toc" }
        end
    end
    if target == "Mists" then
        for _, name in ipairs(mists) do addons[#addons + 1] = { root = name, name = name } end
    end
    local session = Harness.Boot({
        client = target, coreRoot = "YiboCore", addons = addons, locale = language, configure = Configure,
        coreManifest = "YiboCore_" .. (target == "Retail" and "Mainline" or target) .. ".toc",
    })
    local core, env = session.Core, session.env
    if target ~= "Forever" then
        local archive = "_NonRelease/_Archive/YiboBeastPaths/"
        local namespace = {}
        setfenv(assert(loadfile(archive .. target .. "/Target.lua")), env)("YiboBeastPaths", namespace)
        assert(namespace.YBP_TARGET_OK, target)
        -- Load the offline page directly. The universal bundle also has a game-only tracker.
        for _, name in ipairs({ "OfflinePetSnapshot", "OfflinePetCoreGate", "OfflinePetPage", "OfflinePetRenderer" }) do
            local chunk = assert(loadfile(archive .. "Common/" .. name .. ".lua"))
            setfenv(chunk, env)
            chunk("YiboBeastPaths", namespace)
        end
        assert(core:RegisterAddon("YiboBeastPaths", { requiredAPI = 13 }))
        local function Text(key) return key end
        assert(namespace.OfflinePetPage.New(core, {}, target, namespace.CreateOfflinePetRenderer(core, Text), Text):Start())
    end

    local view = core.AccountView
    view:Toggle("overview")
    local frame = view.frame
    local pages = {}
    for id in pairs(view._pages) do if id ~= "settings" then pages[#pages + 1] = id end end
    table.sort(pages)
    local expectedWidth, expectedHeight = 800, 544
    local function CheckVisit(route, id, notices)
        local label = string.format("%s %s %d×%d %s", target, language, expectedWidth, expectedHeight, route)
        assert(view.activePageID == id, label .. " route")
        if id == "mail-inbox" or id == "taskhub" or id == "vault-items" or id == "todo" then
            assert(not view._pages[id].lastError, label .. " " .. tostring(view._pages[id].lastError))
        end
        assert(frame:GetWidth() == expectedWidth and frame:GetHeight() == expectedHeight, label .. " window size")
        local host = frame.pageViewport
        if host and host:IsShown() then
            assert(expectedWidth < 800 and host.instance == frame.instances[id] and not host.horizontal:IsShown(),
                label .. " overflow")
        end
        assert(#env.TEST_MESSAGES == notices, label .. " " .. tostring(env.TEST_MESSAGES[notices + 1]))
    end
    local function VisitPage(id)
        local notices = #env.TEST_MESSAGES
        view:ShowPage(id)
        CheckVisit(id, id, notices)
    end
    for _, id in ipairs(pages) do VisitPage(id) end
    local function Choose(dropdown, value)
        dropdown:GetScript("OnClick")(dropdown)
        for _, button in ipairs(dropdown.menu.buttons) do
            if button:IsShown() and button.option.value == value then
                button:GetScript("OnClick")(button)
                return button
            end
        end
        error("Missing dropdown option " .. value)
    end
    VisitPage("characters")
    local originalSort = view:GetDefaultCharacterSort()
    Choose(frame.sortButton, "name:desc")
    assert(view:GetDefaultCharacterSort().mode == "name" and view:GetDefaultCharacterSort().direction == "desc",
        "the archive chooses an explicit shared sort mode and direction")
    view:SetDefaultCharacterSort(originalSort)
    if target ~= "Retail" then
        VisitPage("vault-items")
        Choose(frame.sortButton, "level:asc")
        assert(view:GetPageCharacterSort("vault-items").direction == "asc"
            and view:GetPageCharacterSort("vault-items").mode == "level"
            and view:GetDefaultCharacterSort().mode == originalSort.mode, "a business page sorts independently")
        Choose(frame.sortButton, "inherit")
        assert(view:GetPageCharacterSort("vault-items").mode == "inherit", "the menu restores shared sorting")
    end

    view:ShowSettings("sorting")
    local archiveSettings = view._sessionArchiveFilters
    local profileSelectors = {}
    for _, row in ipairs(frame.instances.settings.rows) do
        if row:IsShown() and row.dropdown and row.label then
            profileSelectors[row.label:GetText()] = row.dropdown
        end
    end
    local originalTableProfile, originalHoverProfile = archiveSettings.page.profile, archiveSettings.preview.profile
    Choose(profileSelectors[core:Text("CORE.TABLE_FILTER")], "missing")
    assert(archiveSettings.page.profile == "missing" and archiveSettings.preview.profile == originalHoverProfile,
        "archive table filtering does not change hover filtering")
    Choose(profileSelectors[core:Text("CORE.HOVER_FILTER")], "profiled")
    assert(archiveSettings.page.profile == "missing" and archiveSettings.preview.profile == "profiled",
        "archive hover selects its own filter directly")
    archiveSettings.page.profile, archiveSettings.preview.profile = originalTableProfile, originalHoverProfile

    if target == "Forever" then
        VisitPage("builds")
        local builds = frame.instances.builds
        local buildsPage = env.YiboBuilds.AccountPage
        local buildsContext = view:BuildContext(view._pages.builds)
        local current = core.Characters:GetCurrent({ identityOnly = true })
        local store = env.YiboBuilds.Store
        local slots = {}
        for slot = 1, 19 do slots[slot] = { itemID = 0 } end
        assert(store:WriteSnapshot(current.id, "equipment", nil, { slots = slots, observedAt = 1 }))
        buildsContext.characters = { current }
        buildsContext.surfaceAvailableWidth = 860
        buildsPage:Refresh(builds, buildsContext)
        assert(builds.roster:IsShown() and not builds.roster.picker:IsShown() and builds.doll:IsShown()
            and not builds.heading:IsShown(),
            "Forever Builds keeps the roster and equipment without repeating the selected name")
        buildsContext.surfaceAvailableWidth = 550
        buildsPage:Refresh(builds, buildsContext)
        assert(not builds.roster:IsShown() and builds.roster.picker:IsShown()
            and builds.roster.picker.value == current.id and not builds.heading:IsShown(),
            "Forever Builds uses only the picker when roster and equipment no longer fit")
        buildsContext.surfaceAvailableWidth = 860
        buildsPage:Refresh(builds, buildsContext)
        assert(builds.roster:IsShown() and builds.selectedCharacterID == current.id,
            "Forever Builds restores the roster and retains the selection")
        VisitPage("vault-items")
        local addon, vault = env.YiboVault, frame.instances["vault-items"]
        local query, source = addon.Items.Query, addon.db.settings.foreverSource
        local guildTabs = {}
        for i = 1, 8 do guildTabs[tostring(i)] = {
            completedScan = true, status = i == 8 and "stale" or "known",
            location = { tabName = "Guild Material " .. i },
        } end
        addon.Items.Query = function() return { records = {}, transitRecords = {}, coverage = {
            ["guild-bank"] = { fixture = { locations = guildTabs } },
        } } end
        addon.db.settings.foreverSource = "guild-bank"
        local context = view:BuildContext(view._pages["vault-items"])
        context.characters = { core.Characters:GetCurrent({ identityOnly = true }) }
        vault.browse.normal.owner = core.Characters:GetCurrentID()
        local normalMinimum = core.UITheme.Geometry.accountMinimumWidth
        assert(view:SetWindowDimension("width", normalMinimum))
        assert(frame:GetWidth() == normalMinimum and vault.rosterScroll:IsShown(),
            "Forever Vault retains its roster at the real outer-window minimum")
        view:ResetWindowSize()
        local screenWidth = env.UIParent:GetWidth()
        env.UIParent:SetWidth(620)
        context.surfaceAvailableWidth = 470
        addon.AccountPage:Refresh(vault, context)
        local dropdown = vault.guildTabDropdown
        assert(vault.ownerPicker:IsShown() and not vault.rosterScroll:IsShown()
            and vault.ownerPicker.value == context.characters[1].id and vault.heading == nil
            and vault.search:GetWidth() == vault.gridWidth,
            "Compact Forever Vault keeps the owner in the picker and uses the full detail width for search")
        assert(dropdown:IsShown() and dropdown.value == "all" and not vault.container:IsShown(),
            "the Forever narrow guild view replaces its tabs with an all-tabs selector")
        Choose(dropdown, 8)
        addon.AccountPage:Refresh(vault, context)
        assert(dropdown.value == 8 and dropdown.label:GetText() == addon:T("GUILD.TAB_SELECTION", "Guild Material 8"),
            "a cached tab keeps its selection and uses the same compact caption")
        env.UIParent:SetWidth(screenWidth)
        context.surfaceAvailableWidth = 640
        addon.AccountPage:Refresh(vault, context)
        assert(not vault.ownerPicker:IsShown() and vault.rosterScroll:IsShown()
            and vault.rosterButtons[1].state == "selected" and dropdown.value == 8,
            "Forever Vault restores the roster at an ordinary width and retains both selections")
        context.surfaceAvailableWidth = 1500
        addon.AccountPage:Refresh(vault, context)
        assert(not dropdown:IsShown() and vault.guildTabs[9].state == "selected", "widening preserves the guild selection")
        assert(not vault.ownerPicker:IsShown() and vault.rosterScroll:IsShown()
            and vault.rosterButtons[1].state == "selected" and vault.heading == nil
            and vault.search:GetWidth() == vault.gridWidth,
            "Wide Forever Vault labels the selected owner in the roster and aligns search with the detail grid")
        addon.Items.Query, addon.db.settings.foreverSource = query, source
        vault.selectedGuildTab = nil
    end

    local settings = { "general", "core", "sorting", "bar", "display" }
    for _, page in ipairs(view:GetRegisteredPages()) do
        if not page.internal then settings[#settings + 1] = page.id end
    end
    for _, panel in ipairs(core:GetRegisteredSettingsPanels()) do
        settings[#settings + 1] = "addon-settings:" .. panel.id
    end
    for _, id in ipairs(settings) do
        local notices = #env.TEST_MESSAGES
        view:ShowSettings(id)
        CheckVisit("settings/" .. id, "settings", notices)
    end

    local taskWorkWidth, taskSourceWidth
    if target == "Mists" then
        local builds, taskHub, mail = env.YiboBuilds, env.YiboTaskHub, env.YiboMail
        local snapshot, calls = taskHub.Snapshot.Build, 0
        taskHub.Snapshot.Build = function(...)
            calls = calls + 1
            return snapshot(...)
        end
        VisitPage("taskhub")
        assert(calls == 2, "TaskHub batches scope admission and shares the rendered snapshot with measurement")
        taskHub.Snapshot.Build = snapshot
        local hasCapability = core.HasCapability
        core.HasCapability = function(self, name, minimum)
            if name == "account-surface-realm-scope" then return minimum <= 1 end
            return hasCapability(self, name, minimum)
        end
        assert(not taskHub.CoreIntegration:CheckCore(), "TaskHub requires the batch realm-scope contract")
        core.HasCapability = hasCapability
        for _, id in ipairs({ "legendary", "addon-settings:mounts" }) do
            view:ShowSettings(id)
            local objects = #env.TEST_FRAMES
            for _ = 1, 20 do view:RefreshPage() end
            assert(#env.TEST_FRAMES == objects, id .. " settings reuse controls on refresh")
        end
        VisitPage("alto-lockouts")
        local lockouts = frame.instances["alto-lockouts"]
        local filters = lockouts.lockoutFilters
        local _, _, _, _, filterY = filters:GetPoint(1)
        local tabHeight = env.YAB.GetBusinessTabHeight()
        local expectedFilterY = language == "zhCN"
            and -(core.UITheme.Geometry.mainInset + (core.UITheme.Size.action - core.UITheme.Size.standard) / 2)
            or -tabHeight
        assert(filters:IsShown() and filterY == expectedFilterY,
            "lockout filters share the tabs when they fit and move together to a second row otherwise")
        for index, count in ipairs({ 6, 9, 9 }) do
            local notices = #env.TEST_MESSAGES
            local button = assert(filters.kind.menu.buttons[index + 1])
            button:GetScript("OnClick")(button)
            CheckVisit("lockouts/" .. button.option.value, "alto-lockouts", notices)
            local shown, pager = 0, lockouts.yiboColumnPager
            repeat
                for column = 2, #lockouts.headers do
                    if lockouts.headers[column]:IsShown() then shown = shown + 1 end
                end
                assert(shown <= count, "dungeon pages do not overrun the category")
                if not pager.next:IsShown() or pager.next.state == "disabled" then break end
                pager.next:GetScript("OnClick")(pager.next)
                CheckVisit("lockouts next", "alto-lockouts", notices)
            until shown == count
            assert(shown == count,
                string.format("%s Pandaria difficulty %s displays %d of %d dungeon columns",
                    language, button.option.value, shown, count))
        end
        local header = lockouts.headers[1]
        VisitPage("alto-lockouts")
        assert(lockouts.headers[1] == header, "lockout refresh reuses rendered headers")
        local current = assert(core.Characters:GetCurrent({ identityOnly = true }))
        local record = builds.Snapshot:EnsureCharacter(current)
        record.lastActiveSlot = "primary"
        local slot = record.slots.primary
        slot.observedEquipment = { slots = {
            [tostring(env.INVSLOT_HEAD or 1)] = { gems = { { socketType = "red" } }, enchant = { state = "uninstalled" } },
        } }
        VisitPage(builds.PAGE_ID)
        local instance = frame.instances[builds.PAGE_ID]
        assert(instance.buildsCompact and instance.buildsEquipment:IsShown() and not instance.buildsBuild:IsShown())
        local equipment = instance.buildsEquipment
        local head, wrist = equipment.items[env.INVSLOT_HEAD or 1], equipment.items[env.INVSLOT_WRIST or 9]
        local weapon = equipment.items[env.INVSLOT_MAINHAND or 16]
        local _, _, _, _, wristY = wrist:GetPoint(1)
        local _, _, _, _, weaponY = weapon:GetPoint(1)
        assert(equipment.layoutHeight + wristY - wrist:GetHeight() > weaponY + weapon:GetHeight(),
            "last side slot has clearance above the weapons")
        assert(head.gems[1]:IsShown() and head.enchant:IsShown()
            and head.gems[1]:GetHeight() + head.enchant:GetHeight() < head:GetHeight(),
            "the socket and enhancement tracks fit the equipment slot height")
        local savePoint = instance.buildsConfirm:GetPoint(1)
        assert(instance.buildsConfirm:IsShown() and savePoint == "BOTTOMRIGHT"
            and instance.buildsConfirm:GetParent() == instance.buildsFooter
            and instance.buildsConfirm:GetWidth() < instance.buildsFooter:GetWidth()
            and instance.buildsFooter.status:GetText():find(builds:T("UI.EQUIPMENT_AWAITING_AUTOMATIC_SAVE"), 1, true),
            "pending equipment exposes a compact footer action and full status")
        slot.confirmedEquipment = slot.observedEquipment
        local previousHeight = equipment.layoutHeight
        VisitPage(builds.PAGE_ID)
        assert(not instance.buildsConfirm:IsShown() and equipment.layoutHeight == previousHeight,
            "equipment height stays stable when the save action is no longer needed")
        assert(instance.buildsCharacterPicker:IsShown() and not instance.buildsRoster:IsShown()
            and instance.buildsCharacterPicker.value == current.id, "compact Builds displays its selected role in a dropdown")
        local originalTalents, originalGlyphs = slot.talents, slot.glyphs
        slot.talents = { [6] = { name = "Talent" }, ready = true }
        slot.glyphs = { major = { { name = string.rep("Long glyph ", 8) } } }
        VisitPage(builds.PAGE_ID)
        assert(not view._pages[builds.PAGE_ID].lastError, "the talent readiness flag does not interrupt rendering")
        local talent, glyph = instance.buildsBuild.talents[6], instance.buildsBuild.glyphs[1]
        assert(glyph:GetWidth() > talent:GetWidth(), "long glyph receives width from the shorter talent column")
        assert(talent:GetWidth() >= (talent:GetWidth() + glyph:GetWidth()) * 0.4 - 1, "talent width retains its floor")
        slot.talents, slot.glyphs = originalTalents, originalGlyphs
        VisitPage(builds.PAGE_ID)
        local toggle = instance.buildsToolbar.buildToggle
        for _, pane in ipairs({ "build", "equipment" }) do
            local notices = #env.TEST_MESSAGES
            toggle:GetScript("OnClick")(toggle)
            CheckVisit("builds/" .. pane, builds.PAGE_ID, notices)
            assert(instance.buildsEquipment:IsShown() == (pane == "equipment"))
            assert(instance.buildsBuild:IsShown() == (pane == "build"))
        end
        local readItem = env.GetItemInfo
        local kitNames = {[2304] = "Light Armor Kit", [4265] = "Heavy Armor Kit"}
        local kitIcons = {[2304] = 133611, [4265] = 133610}
        env.GetItemInfo = function(item)
            if kitNames[item] then
                return kitNames[item], "item:" .. item, 1, nil, nil, nil, nil, nil, nil, kitIcons[item]
            end
            return readItem(item)
        end
        local chestID, legsID = env.INVSLOT_CHEST or 5, env.INVSLOT_LEGS or 7
        local gear = slot.observedEquipment.slots
        gear[tostring(chestID)] = {itemID = 1005, itemLink = "item:1005:15:0"}
        gear[tostring(legsID)] = {itemID = 1007, itemLink = "item:1007:17:0", enchant = {state = "installed"}}
        VisitPage(builds.PAGE_ID)
        local chest = equipment.items[chestID]
        assert(chest.enchant.icon:GetTexture() == kitIcons[2304]
            and equipment.items[legsID].enchant.icon:GetTexture() == kitIcons[4265],
            "Mists uses its own light and heavy kit IDs and native item icons")
        chest.enchant:Fire("OnEnter")
        assert(env.GameTooltip.link == "item:2304" and env.GameTooltip.lines[2].text == builds:T("UI.LEATHERWORKING"),
            "kit hover retains the native item tooltip and identifies Leatherworking")
        chest:Fire("OnClick")
        local detail = equipment.detail
        local kitRow
        for _, row in ipairs(detail.rows) do
            if row:IsShown() and row.text:GetText() == builds:T("UI.LEATHERWORKING") .. " · Light Armor Kit" then
                kitRow = row
            end
        end
        assert(detail:IsShown() and kitRow and kitRow.icon:GetTexture() == kitIcons[2304],
            "Mists slot details show the kit icon and Leatherworking")
        gear[tostring(chestID)] = {itemID = 1005, itemLink = "item:1005:24:0", enchant = {state = "installed"}}
        VisitPage(builds.PAGE_ID)
        assert(chest.enchant.icon:GetTexture() == "Interface\\Icons\\Trade_Engraving",
            "non-kit effects restore the ordinary enchant icon on the reused slot")
        env.GetItemInfo = readItem
        local settings = builds:GetSettings()
        settings.previewMatrixMode, settings.previewEquipmentMode, settings.previewSpecMode = "equipment", false, "backup"
        frame:Hide()
        assert(view:ShowPreview(builds.PAGE_ID), "Builds hover opens")
        local wide = view:BuildContext(view._pages[builds.PAGE_ID], { preview = true })
        wide.surfaceAvailableWidth = 1100
        builds.AccountPage.RefreshPreview(instance, wide)
        local modes = instance.buildsPreviewToggle.buttons
        assert(modes[1].state == "selected" and settings.previewSpecMode == "backup",
            "legacy equipment settings do not inherit the backup specialization")
        modes[2]:GetScript("OnClick")(modes[2])
        assert(modes[2].state == "selected", "explicit backup equipment mode remains available")
        modes[4]:GetScript("OnClick")(modes[4])
        assert(modes[4].state == "selected" and settings.previewEquipmentMode == "backup",
            "specialization mode keeps the independent equipment preference")
        local narrow = view:BuildContext(view._pages[builds.PAGE_ID], { preview = true })
        narrow.surfaceAvailableWidth = 360
        builds.AccountPage.RefreshPreview(instance, narrow)
        local dropdown = instance.buildsPreviewDropdown
        assert(frame.pageTitleControl == dropdown and dropdown:IsShown() and not instance.buildsPreviewToggle:IsShown(),
            "a narrow preview replaces all four segments with its dropdown")
        Choose(dropdown, "currentEquipment")
        assert(dropdown.value == "currentEquipment" and settings.previewSpecMode == "backup",
            "changing the compact selector preserves the other preview preference")
        dropdown:GetScript("OnClick")(dropdown)
        local mouseOver = core.Entry.IsMouseOverFrame
        core.Entry.IsMouseOverFrame = function(_, owner) return owner == dropdown.menu end
        assert(core.Entry:IsMouseOverPreview(), "the open title dropdown extends the preview hit area")
        core.Entry.IsMouseOverFrame = mouseOver
        view:Toggle(builds.PAGE_ID)
        assert(not dropdown.menu:IsShown(), "leaving the preview closes its dropdown")
        for _, tab in ipairs({ "goals", "targets", "overview" }) do
            taskHub.AccountPage.activeTab = tab
            VisitPage(taskHub.PAGE_ID)
            if tab == "goals" then
                local goals = frame.instances.taskhub.goals
                assert(goals.role.kind == "character", "the goal role picker uses the shared character style")
                assert(goals.add.kind == "primary" and goals.boss.kind == "secondary",
                    "TaskHub gives the goal list one primary action")
                local savedGoal = assert(taskHub.Goals:Add({
                    providerID = env.YiboVault.GoalTargets.PROVIDER, objectID = 1005,
                    scope = { mode = "character", characterID = core.Characters:GetCurrentID() },
                    conditions = { quantity = 1, storage = "bags", mode = "once", scopeMode = "character" },
                }))
                VisitPage(taskHub.PAGE_ID)
                local row = goals.rows[1]
                assert(row.goal.id == savedGoal.id and row.edit:IsShown() and row.more:IsShown(), "goal keeps edit visible")
                Choose(row.more, "pause")
                assert(taskHub.db.goals.byID[savedGoal.id].state == "paused", "the action menu pauses the goal")
                VisitPage(taskHub.PAGE_ID)
                local show, prompt = core.ItemConfirmation.Show, nil
                core.ItemConfirmation.Show = function(_, options) prompt = options end
                Choose(row.more, "remove")
                assert(prompt and prompt.IsCurrent() and taskHub.db.goals.byID[savedGoal.id].state == "paused",
                    "removal waits for the original confirmation")
                prompt.OnAccept()
                core.ItemConfirmation.Show = show
                assert(taskHub.db.goals.byID[savedGoal.id].state == "removed", "confirmed removal uses the original goal action")
            end
        end
        for _, tab in ipairs({ "overview", "history", "inbox" }) do
            mail.WorkspaceState:Get().tab = tab
            VisitPage(mail.AccountPage.ID)
        end
        local todo = env.YiboTodo
        for _, group in ipairs({ "farm", "nomi", "jewelcrafting-daily", "cooking-daily",
            "fishing-daily", "nat-pagle", "brilltron-4000" }) do
            todo.Settings:SetMonitoringGroupEnabled(group, true, true)
        end
        VisitPage("todo")
        local taskTable = frame.instances.todo
        local row = assert(taskTable.rows[1], "Todo displays the current role")
        local visibleHeaders = 0
        for index, header in ipairs(taskTable.headers) do
            if header:IsShown() then
                visibleHeaders = visibleHeaders + 1
                if index > 1 then
                    assert(row.cells[index - 1]:IsShown(), "Todo project cell matches the shown header")
                    assert(row.cells[index - 1]:GetWidth() == header:GetWidth(), "Todo project cell and header share width")
                end
            end
        end
        assert(visibleHeaders > 1, "Todo displays project columns")
        local restore = {}
        for id in pairs(todo.Catalog.monitoringGroups) do
            if id ~= "brilltron-4000" and todo.Settings:IsMonitoringGroupEnabled(id) then
                restore[#restore + 1] = id
                todo.Settings:SetMonitoringGroupEnabled(id, false, true)
            end
        end
        VisitPage("todo")
        local summon
        for _, cell in ipairs(taskTable.rows[1].cells) do
            for _, icon in ipairs(cell.icons or {}) do
                if icon:IsShown() and icon.summonItemID then summon = icon end
            end
        end
        assert(summon, "unclaimed Blingtron is visible on the current character row")
        local bagCount, collected, usable, duration, combat = 0, true, true, 0, false
        local oldItem, oldContainer, oldHasToy, oldCombat = env.C_Item, env.C_Container, env.PlayerHasToy, env.InCombatLockdown
        env.C_Item = {
            IsUsableItem = function(id) assert(id == 87214); return usable end,
            GetItemCount = function(id, includeBank) assert(id == 87214 and not includeBank); return bagCount end,
        }
        env.C_Container = { GetItemCooldown = function(id) assert(id == 87214); return env.GetTime(), duration, 1 end }
        env.PlayerHasToy = function(id) assert(id == 87214); return collected end
        env.InCombatLockdown = function() return combat end
        summon:Fire("PreClick", "LeftButton")
        assert(summon:GetAttribute("type1") == "toy" and summon:GetAttribute("toy1") == 87214, "owned toy uses a secure toy action")
        summon:Fire("PostClick", "LeftButton")
        assert(not summon:GetAttribute("type1") and not summon:GetAttribute("toy1"), "the summon action is scoped to the click")
        collected, bagCount = false, 1
        summon:Fire("PreClick", "LeftButton")
        assert(summon:GetAttribute("type1") == "item" and summon:GetAttribute("item1") == "item:87214", "a usable bag item uses its item ID")
        summon:Fire("PostClick", "LeftButton")
        assert(not summon:GetAttribute("type1") and not summon:GetAttribute("item1"), "the pooled icon retains no item action")
        duration = 60
        summon:Fire("PreClick", "LeftButton")
        assert(not summon:GetAttribute("type1"), "the icon checks current cooldown before each click")
        duration, usable = 0, false
        summon:Fire("PreClick", "LeftButton")
        assert(not summon:GetAttribute("type1"), "an unusable item cannot be summoned")
        usable, bagCount = true, 0
        summon:Fire("PreClick", "LeftButton")
        assert(not summon:GetAttribute("type1"), "an unowned item cannot be summoned")
        bagCount, combat = 1, true
        summon:Fire("PreClick", "LeftButton")
        assert(not summon:GetAttribute("type1"), "combat cannot prepare a protected summon")
        env.C_Item, env.C_Container, env.PlayerHasToy, env.InCombatLockdown = oldItem, oldContainer, oldHasToy, oldCombat
        for _, id in ipairs(restore) do todo.Settings:SetMonitoringGroupEnabled(id, true, true) end
    end
    local navWidth = frame.nav:GetWidth()
    for _, size in ipairs({ { 960, 544 }, { 960, 600 }, { 1100, 600 }, { 1200, 600 }, { 736, 544 } }) do
        expectedWidth, expectedHeight = size[1], size[2]
        assert(view:SetWindowDimension("width", expectedWidth) and view:SetWindowDimension("height", expectedHeight))
        for _, id in ipairs(pages) do VisitPage(id) end
        local theme = core.UITheme
        VisitPage("characters")
        local archive = frame.instances.characters
        local _, archiveParent, archiveAnchor, _, archiveGap = archive.scroll:GetPoint(1)
        assert(archiveParent == archive.listHeader and archiveAnchor == "BOTTOMLEFT" and archiveGap == 0,
            "Character Archive header touches the first row")
        if target ~= "Retail" then
            VisitPage(target == "Mists" and "alto-boss" or "alto-custom")
            local boss = frame.instances[view.activePageID]
            local _, tabLeft, tabTop = boss.businessTabs:GetPoint(1)
            assert(tabLeft == 6 and tabTop == -6, "AltoBoss tabs follow the shared 6-unit inset")
            local _, _, _, _, bossGap = boss.scroll:GetPoint(1)
            assert(bossGap == 0, "AltoBoss header touches the first row")
        end
        if target == "Mists" then
            VisitPage("yibo-beastpaths-offline-pets")
            local pets = frame.instances[view.activePageID]
            assert(pets.characterSelect.kind == "character" and pets.familySelect.kind == "secondary",
                "BeastPaths visually distinguishes the role from the family filter")
            local _, _, _, left, top = pets.characterSelect:GetPoint(1)
            local _, anchor, edge, _, gap = pets.scroll:GetPoint(1)
            assert(left == 6 and top == -6 and anchor == pets.characterSelect
                and edge == "BOTTOMLEFT" and gap == -theme.Space.xs, "BeastPaths toolbar anchors the body")
        end
        for _, id in ipairs(settings) do
            local notices = #env.TEST_MESSAGES
            view:ShowSettings(id)
            CheckVisit("settings/" .. id, "settings", notices)
        end
        if target == "Forever" and expectedWidth == 1100 then
            VisitPage("vault-items")
            local vault = frame.instances["vault-items"]
            local right = 0
            for _, tab in pairs(vault.tabs) do
                if tab:IsShown() then
                    local _, x = tab:GetPoint(1)
                    right = math.max(right, x + tab:GetWidth())
                end
            end
            local stripWidth = right - vault.rosterScroll:GetWidth() - theme.Geometry.mainInset - theme.Space.sm
            assert(stripWidth > 0 and stripWidth < vault.gridWidth and vault.content:GetWidth() == vault.gridWidth,
                "Forever Vault source strip hugs its tabs while the grid fills the detail width")
        end
        if target == "Mists" and expectedWidth == 960 and expectedHeight == 600 then
            VisitPage("taskhub")
            local header = frame.instances.taskhub.overview.header
            taskWorkWidth, taskSourceWidth = header.cells[2]:GetWidth(), header.cells[4]:GetWidth()
        end
        if target == "Mists" and expectedWidth == 1100 then
            VisitPage("todo")
            local tableView = frame.instances.todo
            local context = view:BuildContext("todo")
            local inset = core.UITheme:GetMatrixInsets(false)
            local availableWidth = expectedWidth - frame.nav:GetWidth() - 3 - inset.left - inset.right
            assert(math.abs(tableView.header:GetWidth() - availableWidth) < 0.01
                and tableView.header:GetWidth() == tableView.rows[1]:GetWidth(), "Todo fills the hosted content width")
            local naturalName = core.UITheme:GetCharacterRowHeaderWidth(true, context, context.characters)
            assert(tableView.headers[1]:GetWidth() > naturalName, "Todo grows the character column first")
            local _, _, _, _, todoGap = tableView.scroll:GetPoint(1)
            assert(todoGap == 0, "Todo header or account summary touches the first row")
            local _, _, _, firstX = tableView.headers[1]:GetPoint(1)
            local _, _, _, secondX = tableView.headers[2]:GetPoint(1)
            assert(secondX == firstX + tableView.headers[1]:GetWidth() + theme.Space.xxs,
                "Todo project groups use the shared narrow matrix gap")
            local wideRow, checkedCooking = tableView.rows[1], false
            for index, header in ipairs(tableView.headers) do
                if header:IsShown() and header.label:GetText() == env.YiboTodo:T("COLUMN.COOKING") then
                    local cell = wideRow.cells[index - 1]
                    assert(cell:GetWidth() > 4 * 22 + 3 * 3 and cell.icons[1]:GetWidth() == 22,
                        "extra width goes to a dense project column without resizing icons")
                    checkedCooking = true
                end
            end
            assert(checkedCooking, "wide Todo fixture includes the dense cooking column")
            VisitPage("taskhub")
            local hub = frame.instances.taskhub.overview
            assert(hub.header.cells[2]:GetWidth() >= taskWorkWidth
                and hub.header.cells[2]:GetWidth() <= hub.header:GetWidth() * 0.36
                and hub.header.cells[4]:GetWidth() > taskSourceWidth,
                "TaskHub caps the work column and gives extra space to supporting columns")
        end
        if target == "Mists" and expectedWidth == 1200 then
            VisitPage("builds")
            local instance = frame.instances.builds
            assert(not instance.buildsCompact, "wide layouts show both Builds panes")
            local rosterRow = instance.buildsRoster.rows[1]
            assert(instance.buildsRoster:IsShown() and not instance.buildsCharacterPicker:IsShown()
                and rosterRow.realm:IsShown() and rosterRow.realm:GetText() == core.Characters:GetCurrent({ identityOnly = true }).realm,
                "the wide cross-realm roster returns with realm on its own line")
            local expandedWidth = instance.buildsEquipment:GetWidth() + instance.buildsBuild.layoutWidth + core.UITheme.Space.sm
            local toggle = instance.buildsToolbar.buildToggle
            local notices = #env.TEST_MESSAGES
            toggle:GetScript("OnClick")(toggle)
            CheckVisit("builds/folded", "builds", notices)
            assert(not instance.buildsBuild:IsShown()
                and math.abs(instance.buildsEquipment:GetWidth() - expandedWidth) < 0.01,
                "the folded equipment pane fills the detail width")
            toggle:GetScript("OnClick")(toggle)
            CheckVisit("builds/expanded", "builds", notices)
            assert(instance.buildsBuild:IsShown(), "expanding restores the talents and glyphs pane")
        end
        assert(frame.nav:GetWidth() == navWidth, "resizing keeps the navigation divider fixed")
    end
    print(string.format("%s %s: %d main routes, %d settings routes%s",
        target, language, #pages, #settings, target == "Mists" and ", Builds/TaskHub/Mail/Todo subviews" or ""))
end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    for _, language in ipairs({ "zhCN", "enUS" }) do Run(target, language) end
end
