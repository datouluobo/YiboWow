-- Run from the repository root; real Core, TOCs, provider discovery and display model.
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local provider = "YiboBuilds:readings"
local function Test(target, locale)
    local config, branch, spec, power, now = 101, 1, 102, 100, 10000
    local reads, scans = 0, 0
    local s = Harness.Boot({ client = target, locale = locale, coreRoot = "YiboCore", coreManifest = "YiboCore_" .. target .. ".toc",
        addons = {{ name = "YiboBuilds", root = "YiboBuilds", manifest = "YiboBuilds_" .. target .. ".toc" }},
        configure = function(e)
            local methods = getmetatable(e.UIParent).__index
            methods.SetInventoryItem = function() end
            methods.NumLines = function() return 0 end
            e.GetServerTime = function() return now end
            e.GetAverageItemLevel = function() return 300, 212.5 end
            e.GetSpecialization = function() return 1 end
            e.GetSpecializationInfo = function() return spec, "Test" end
            e.C_ClassTalents = { GetActiveConfigID = function() return config end }
            e.C_Traits = {
                GetConfigInfo = function() return { treeIDs = { 1 } } end,
                GetTreeNodes = function() scans = scans + 1; return { 1, 2, 3 } end,
                GetTreeCurrencyInfo = function() return {{ spentInTree = 2, quantity = 0 }} end,
                GetNodeInfo = function(_, id)
                    return { posX = ({ 1020, 5020, 9080 })[id], posY = 100, ranksPurchased = branch == id and 2 or 0 }
                end,
            }
            e.issecretvalue = function(v) return v == 99999 end
            e.GetSpellBonusDamage = function(school) return power + school end
            e.GetSpellBonusHealing = function() return 500 end
            e.UnitAttackPower = function() reads = reads + 1; return power, 20, -5 end
            e.GetCritChance = function() return 0 end
            e.GetSpellCritChance = function() return 18.25 end
            e.UnitSpellHaste = function() return 8.75 end
            e.CR_HIT_SPELL = 8
            e.GetCombatRating = function(index) return index * 10 end
            e.GetManaRegen = function() return 15, 7 end
            e.GetExpertisePercent = function() error("unavailable") end
        end })
    local core, e = s.Core, s.env
    local r, id = core.FloatingReadings, core.Characters:GetCurrentID()
    local db = target == "Mists" and e.YiboBuildsDB or e.YiboBuildsForeverDB
    local history = assert(db.stats and db.stats[id], target .. " no stats")
    local first = target == "Mists" and 102 or 101
    assert(history.active == first and history.entries[first].observedAt == now)
    local group = assert(r:Search("", { providerID = provider, limit = 50 }).groups[1])
    assert(group.providerTitle == (locale == "zhCN" and "角色属性" or "Character stats"), group.providerTitle)
    local total, cursor = #group.rows, group.nextCursor
    while cursor do
        local page = assert(r:Search("", { providerID = provider, cursor = cursor }).groups[1])
        total, cursor = total + #page.rows, page.nextCursor
        assert(total <= 22)
    end
    assert(total == 22 and group.rows[1].ref.scope.kind == "current", total)
    local refs = {}
    for i = 1, 6 do refs[i] = group.rows[i].ref end
    local preview = r:Preview(provider, refs)
    for i, text in ipairs({ "107", "8.75%", "18.25%", "80", "35", "212.5" }) do
        assert(preview[i].text == text, target .. " " .. i .. " " .. group.rows[i].title .. ": " .. tostring(preview[i].text))
    end
    r:SetClock(function() return now end)
    core.AccountView:ShowSettings("floating")
    s.Flush()
    local settings = core.AccountView.frame.instances.settings
    local function Control(key)
        assert(not core.AccountView._pages.settings.lastError, core.AccountView._pages.settings.lastError)
        for _, row in ipairs(settings.rows) do
            if row:IsShown() and row.settingKey == key then return row end
        end
        error(key)
    end
    Control("floating.new"):Fire("OnClick")
    s.Flush()
    local frame = assert(settings.floatingState.selected)
    local result = Control("floating.result:" .. provider .. ":1")
    assert(result.choice.ref.scope.kind == "current")
    result.add:Fire("OnClick")
    s.Flush(8)
    assert(r:IsFrameVisible(frame), "added frame must be visible")
    local original = frame
    local display = core.Database:GetDB().settings.floatingDisplay
    assert(r:RenameFrame(original, group.providerTitle))
    core.FloatingFrames:SetEnabled(false)
    core.AccountView:RefreshPage(); s.Flush()
    local key = "floating.template:" .. provider
    local function Click()
        Control(key):Fire("OnClick"); s.Flush(8)
    end
    for limit, value in pairs({ frames = 1, items = 6, itemsPerFrame = 5 }) do
        local savedLimit = r.LIMITS[limit]
        r.LIMITS[limit] = value
        Click()
        assert(not display.enabled and #display.frameOrder == 1 and settings.floatingState.selected == original)
        r.LIMITS[limit] = savedLimit
    end
    now = now + 1
    Click()
    frame = assert(settings.floatingState.selected)
    assert(frame ~= original and display.enabled and #display.frameOrder == 2)
    assert(#display.frames[original].items == 1 and display.frames[original].name == group.providerTitle)
    assert(r:IsFrameVisible(frame) and core.FloatingFrames:GetWidget(frame):IsShown())
    assert(core.FloatingFrames:GetLayout(frame).anchor ~= core.FloatingFrames:GetLayout(original).anchor)
    assert(#display.frames[frame].items == 6 and display.frames[frame].name == group.providerTitle)
    for i, item in ipairs(display.frames[frame].items) do
        assert(item.ref.providerID == provider and item.ref.itemType == "auto" and item.ref.objectID == i)
        assert(item.ref.scope.kind == "current" and r:GetDisplay(frame).items[i].text == preview[i].text)
    end
    assert(r:RenameFrame(frame, "Custom"))
    assert(r:RemoveItem(frame, 6))
    settings.floatingState.selected = original
    Click()
    assert(settings.floatingState.selected == frame and #display.frameOrder == 2)
    assert(display.frames[frame].name == "Custom" and #display.frames[frame].items == 5)
    local function Item() return r:GetDisplay(frame).items[1] end
    assert(Item().text == "107", Item().state)
    config, branch, spec, now = 202, 2, 103, now + 2
    s.Event("PLAYER_TALENT_UPDATE")
    s.Flush(8)
    assert(Item().title == (locale == "zhCN" and "近战攻强" or "Melee AP"), Item().title)
    assert(Item().text == "115" and history.entries[first].values.spell == 107)
    assert(history.active == (target == "Mists" and 103 or 202))
    local before, trees = reads, scans
    power, now = 200, now + 2
    s.Event("UNIT_AURA", "target")
    s.Flush(4)
    assert(reads == before)
    for i = 1, 100 do s.Event("UNIT_STATS", "player") end
    s.Flush(8)
    assert(reads == before + 1 and scans == trees and Item().text == "215", Item().text)
    power, now = 99999, now + 2
    s.Event("UNIT_ATTACK_POWER", "player")
    s.Flush(8)
    assert(Item().state == "unrecorded", Item().state)
    local values = history.entries[history.active].values
    assert(values.attack == nil and values.expertise == nil and values.crit == 0)
    spec, branch, now = 105, 3, now + 2
    s.Event("PLAYER_TALENT_UPDATE")
    s.Flush(8)
    assert(Item().text == "500", Item().text)
    local fixed = assert(r:Search("spell", { providerID = provider }).groups[1])
    local spell
    for _, row in ipairs(fixed.rows) do if row.ref.objectID == "spell" then spell = row.ref end end
    assert(spell and r:Preview(provider, { spell })[1].text == "100006")
    core.FloatingFrames:SetEnabled(false)
    assert(r:DeleteFrame(frame))
    s.Flush()
    local button = Control(key)
    assert(core.Contracts:Unregister("YiboBuilds", e.YiboBuilds.StatMonitor.ref))
    button:Fire("OnClick"); s.Flush(8)
    assert(not display.enabled and #display.frameOrder == 1 and display.frameOrder[1] == original)
    assert(not pcall(Control, key), "missing provider must hide template")
    e.YiboBuilds.StatMonitor.ref = nil
    e.YiboBuilds.StatMonitor:RegisterProvider(); s.Flush(8)
    Click()
    assert(display.enabled and #display.frameOrder == 2)
    local saved = Harness.Copy(db)
    local sv = target == "Mists" and "YiboBuildsDB" or "YiboBuildsForeverDB"
    local other = Harness.Boot({ client = target, locale = locale, coreRoot = "YiboCore", coreManifest = "YiboCore_" .. target .. ".toc",
        addons = {{ name = "YiboBuilds", root = "YiboBuilds", manifest = "YiboBuilds_" .. target .. ".toc", saved = { [sv] = saved } }},
        configure = function(env)
            env.TEST_GUID = "Player-4800-0ABCDEF2"
            local methods = getmetatable(env.UIParent).__index
            methods.SetInventoryItem = function() end
            methods.NumLines = function() return 0 end
        end })
    local offline = Harness.Copy(refs[1])
    offline.scope = { kind = "character", characterID = id }
    local previews = other.Core.FloatingReadings:Preview(provider, { offline, refs[1] })
    assert(previews[1].state == "stale" and previews[1].text == "500")
    assert(previews[2].state == "unrecorded")
    local monitor = other.env.YiboBuilds.StatMonitor
    monitor:Delete(id, { replay = true, deletedAt = now - 1 })
    assert(saved.stats[id].entries[first] == nil and saved.stats[id].entries[history.active])
    monitor:Delete(id)
    assert(saved.stats[id] == nil)
    print("StatMonitor passed", target, locale)
end
for _, target in ipairs({ "Mists", "Forever" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do Test(target, locale) end
end
