-- Run from the repository root; real Core, TOCs, provider discovery and display model.
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local provider = "YiboBuilds:readings"
local function Test(target, locale)
    local config, branch, spec, power, now = 101, 1, 262, 27585, 10000
    local reads, scans = 0, 0
    local s = Harness.Boot({ client = target, locale = locale, coreRoot = "YiboCore", coreManifest = "YiboCore_" .. target .. ".toc",
        addons = {{ name = "YiboBuilds", root = "YiboBuilds", manifest = "YiboBuilds_" .. target .. ".toc" }},
        configure = function(e)
            local methods = getmetatable(e.UIParent).__index
            methods.SetAlpha = function(self, alpha) self.actualAlpha = alpha end
            methods.SetInventoryItem = function() end
            methods.NumLines = function() return 0 end
            e.GetServerTime = function() return now end
            e.GetAverageItemLevel = function() return 530, 518.8 end
            e.UnitStat = function(_, index) return 1, 20000 + index end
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
            e.GetSpellCritChance = function(school)
                if target == "Forever" then assert(not school); return 20.14 end
                assert(school >= 2 and school <= 7)
                return school == 6 and 20.14 or 23
            end
            e.GetMasteryEffect = function() return branch == 3 and 74.01 or 49.34, 2 end
            e.GetSpellHitModifier = function() return 1 end
            e.GetHitModifier = function() return 0 end
            e.CR_HIT_MELEE = 6
            e.GetCombatRatingBonus = function(index) return index == 8 and 13.92 or 7.77 end
            e.UnitSpellHaste = function() return branch == 3 and 14.89 or 20.64 end
            e.CR_HIT_SPELL = 8
            e.GetCombatRating = function(index) return index == 8 and 4732 or 2641 end
            e.GetManaRegen = function() return 15, 7 end
            e.GetExpertisePercent = function() error("unavailable") end
        end })
    local core, e = s.Core, s.env
    local r, id = core.FloatingReadings, core.Characters:GetCurrentID()
    local db = target == "Mists" and e.YiboBuildsDB or e.YiboBuildsForeverDB
    local history = assert(db.stats and db.stats[id], target .. " no stats")
    local first = target == "Mists" and 262 or 101
    assert(history.active == first and history.entries[first].observedAt == now)
    local group = assert(r:Search("", { providerID = provider, limit = 50 }).groups[1])
    assert(group.providerTitle == (locale == "zhCN" and "角色属性" or "Character stats"), group.providerTitle)
    local mop = target == "Mists"
    local expected = mop and 33 or 23
    local total, cursor = #group.rows, group.nextCursor
    while cursor do
        local page = assert(r:Search("", { providerID = provider, cursor = cursor }).groups[1])
        total, cursor = total + #page.rows, page.nextCursor
        assert(total <= expected)
    end
    assert(total == expected and group.rows[1].ref.scope.kind == "current", total)
    local refs = {}
    for i = 1, 6 do refs[i] = group.rows[i].ref end
    local preview = r:Preview(provider, refs)
    for i, text in ipairs({ "27592", "20.64%", "20.14%", "14.92%", "49.34%", "518.8" }) do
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
    local ff, zh = core.FloatingFrames, locale == "zhCN"
    local widget = ff:GetWidget(frame)
    for _, fid in ipairs({ frame, original }) do
        local p = ff:GetWidget(fid).points[1]
        assert(p[1] == "CENTER" and p[2] == e.UIParent and p[3] == "CENTER" and math.abs(p[4]) <= 0.5 and math.abs(p[5]) <= 0.5)
    end
    local names = zh and { "法强", "急速", "暴击", "总命中", "精通", "装等" }
        or { "Spell power", "Haste", "Crit", "Total hit", "Mastery", "ilvl" }
    if mop then table.insert(names, 6, zh and "智力" or "Intellect") end
    for i, name in ipairs(names) do
        local row = widget.rows[i]
        local text = mop and i == 6 and "20004" or preview[mop and i == 7 and 6 or i].text
        assert(row.name.text == name and row.value.text == text and row.value.justifyH == "RIGHT", row.name.text)
    end
    local function Geometry()
        local rect = core.FloatingLayout:GetFrameRect(frame)
        local parts = { widget:GetWidth(), widget:GetHeight(), rect.left, rect.bottom, rect.width, rect.height }
        for _, obj in ipairs({ widget, unpack(widget.rows) }) do
            for _, part in ipairs(obj.points[1]) do parts[#parts + 1] = tostring(part) end
        end
        return table.concat(parts, "|")
    end
    local function Same(a, b)
        if type(a) ~= "table" or type(b) ~= "table" then return a == b end
        for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
        for k in pairs(b) do if a[k] == nil then return false end end
        return true
    end
    local beforeAlt, savedAlt = Geometry(), Harness.Copy(display)
    ff:SetAltDown(true)
    assert(Same(savedAlt, display))
    local firstRow = widget.rows[1]
    assert(Geometry() == beforeAlt and firstRow.value.actualAlpha == 0)
    for _, button in ipairs({ widget.closeButton, widget.collapseButton }) do
        local top = -button.points[1][5]
        assert(top >= firstRow.offsetY and top + button:GetHeight() <= firstRow.offsetY + firstRow.rowHeight)
    end
    ff:SetAltDown(false)
    assert(Geometry() == beforeAlt and firstRow.value.actualAlpha == 1 and Same(savedAlt, display))
    assert(ff:GetAppearance(frame, "spacing") == "compact")
    local preset = display.frames[frame]
    preset.layout = { anchor = "LEFT", x = 42, y = 31 }
    local oldCore = Harness.Copy(core.Database:GetDB())
    if not mop then
        local fixed = Harness.Copy(refs[1])
        fixed.itemType, fixed.objectID = "stat", "spellHit"
        now = now + 2
        local index = assert(r:AddItem(original, fixed))
        s.Flush(8)
        local pinned = ff:GetWidget(original).rows[index]
        local saved, snapshot = {}, Harness.Copy(history)
        local function Restricted() return 99999 end
        for _, api in ipairs({ "GetSpellBonusDamage", "GetSpellBonusHealing", "UnitAttackPower", "UnitSpellHaste",
            "GetSpellCritChance", "GetMasteryEffect", "GetCritChance", "GetCombatRating", "GetCombatRatingBonus", "GetManaRegen" }) do
            saved[api], e[api] = e[api], Restricted
        end
        e.GetMasteryEffect = function() error("restricted") end
        e.GetSpellCritChance = nil
        local function Fire(event)
            now = now + 2
            s.Event(event, "player"); s.Flush(8)
        end
        Fire("PLAYER_REGEN_DISABLED")
        for i = 1, 6 do
            local row = widget.rows[i]
            assert(row.value.text == preview[i].text and row.model.state == (i == 6 and "ok" or "stale"), i .. ": " .. row.value.text .. " " .. row.model.state .. " " .. tostring(e.YiboBuilds.StatMonitor.inCombat))
            if i ~= 6 then
                assert(row.model.muted and not row.model.strike and row.model.observedAt == snapshot.entries[first].observedAt)
            end
        end
        assert(pinned.value.text == "4732" and pinned.model.state == "stale")
        e.UnitSpellHaste = function() return 0 end
        e.GetCombatRatingBonus = function() return 4 end
        local modifier = e.GetSpellHitModifier
        e.GetSpellHitModifier = Restricted
        Fire("UNIT_STATS")
        local partialAt = now
        assert(widget.rows[2].value.text == "0.00%" and widget.rows[2].model.state == "ok")
        assert(widget.rows[4].value.text == "4.00%" and widget.rows[4].name.text == (zh and "命中折算" or "Rating hit"))
        assert(pinned.value.text == "4732" and pinned.model.state == "stale")
        e.UnitSpellHaste, e.GetCombatRatingBonus = Restricted, Restricted
        e.GetCombatRating = function() return 0 end
        Fire("COMBAT_RATING_UPDATE")
        assert(widget.rows[2].model.observedAt == partialAt and widget.rows[2].model.state == "stale")
        assert(widget.rows[1].model.observedAt == snapshot.entries[first].observedAt)
        assert(widget.rows[4].value.text == "0" and pinned.value.text == "0" and pinned.model.state == "ok")
        assert(Same(snapshot, history))
        local monitor = e.YiboBuilds.StatMonitor
        local direction = monitor.branch
        monitor.branch = 2
        Fire("UNIT_STATS")
        assert(monitor.live.profile == "melee" and not monitor.live.values.attack)
        monitor.branch = direction
        e.GetSpellBonusDamage = saved.GetSpellBonusDamage
        Fire("UNIT_STATS")
        assert(widget.rows[1].value.text == "27592")
        e.GetSpellBonusDamage = Restricted
        config = 202
        Fire("UNIT_STATS")
        assert(widget.rows[1].value.text == core.FloatingFormat.EMPTY and Same(snapshot, history))
        config, e.GetSpellHitModifier = first, modifier
        for api, fn in pairs(saved) do e[api] = fn end
        Fire("PLAYER_REGEN_ENABLED")
        assert(widget.rows[1].value.text == "27592" and widget.rows[1].model.state == "ok")
        assert(history.entries[first].observedAt == now and not history.entries[first].stale)
        assert(r:RemoveItem(original, index)); s.Flush(8)
        local reload = Harness.Boot({ client = target, locale = locale, coreRoot = "YiboCore", coreManifest = "YiboCore_Forever.toc",
            addons = {{ name = "YiboBuilds", root = "YiboBuilds", manifest = "YiboBuilds_Forever.toc",
                saved = { YiboBuildsForeverDB = Harness.Copy(db) } }},
            configure = function(env)
                env.InCombatLockdown = function() return true end
                env.C_ClassTalents = e.C_ClassTalents
                env.C_Traits = e.C_Traits
                env.GetServerTime = function() return now + 1 end
            end })
        local cold = reload.env.YiboBuilds.StatMonitor
        assert(cold.currentID == id and cold.live.key == first and not cold.live.values.spell)
        assert(cold:History(id).entries[first].observedAt == now)
    end
    s.Event("PLAYER_REGEN_DISABLED"); s.Flush(8)
    assert(widget.actualAlpha == 1 and not ff:IsFrameMouseEnabled(frame))
    assert(ff:GetWidget(original).actualAlpha == 0.3)
    power, now = power + 10, now + 2
    s.Event("UNIT_STATS", "player"); s.Flush(8)
    assert(widget.rows[1].value.text == "27602" and widget.actualAlpha == 1)
    power, now = power - 10, now + 2
    preset.conditions = { combat = "fade" }
    ff:SetAppearance(frame, "alpha", 0.8); s.Flush(8)
    assert(widget.actualAlpha == 0.8 * 0.3)
    preset.conditions = nil
    display.defaults.conditions = { combat = "fade" }
    ff:SetAppearance(frame, "alpha", nil); s.Flush(8)
    assert(widget.actualAlpha == 0.3)
    display.defaults.conditions = nil
    s.Event("PLAYER_REGEN_ENABLED"); s.Flush(8)
    assert(#preset.items == #names and preset.name == group.providerTitle)
    local legacyTemplate = core.Contracts:Call(core.NAME, r:GetProvider(provider), "FrameTemplate", {})
    assert(#legacyTemplate.refs == 6 and legacyTemplate.refs[1].itemType == "auto")
    local defaults = { "spell", "castSpeed", "spellCrit", "spellAccuracy", "mastery", "intellect", "level" }
    for i, item in ipairs(preset.items) do
        assert(item.ref.providerID == provider and item.ref.itemType == (mop and "stat" or "auto"))
        assert(item.ref.scope.kind == "current" and item.ref.objectID == (mop and defaults[i] or i))
    end
    local rating = Harness.Copy(refs[4])
    rating.itemType, rating.objectID = "stat", "spellHit"
    assert(r:Preview(provider, { rating })[1].text == "4732")
    local crit = e.GetSpellCritChance
    e.GetSpellHitModifier, e.GetSpellCritChance = nil, function() error("unavailable") end
    now = now + 2; s.Event("COMBAT_RATING_UPDATE"); s.Flush(8)
    assert(widget.rows[3].value.text == core.FloatingFormat.EMPTY)
    assert(widget.rows[4].name.text == (zh and "命中折算" or "Rating hit") and widget.rows[4].value.text == "13.92%")
    e.GetSpellCritChance, e.GetCombatRatingBonus = crit, function(index) if index == 6 then return 7.77 end end
    now = now + 2; s.Event("PLAYER_EQUIPMENT_CHANGED", 1); s.Flush(8)
    assert(widget.rows[4].value.text == (mop and core.FloatingFormat.EMPTY or "4732") and widget.rows[3].value.text == "20.14%")
    local ap = zh and "攻强" or "AP"
    assert(group.rows[9].title == (zh and "近战攻强" or "Melee AP"))
    assert(group.rows[10].title == (zh and "远程攻强" or "Ranged AP"))
    if target == "Mists" then
        local function Switch(nextSpec)
            spec, now = nextSpec, now + 2
            s.Event("PLAYER_SPECIALIZATION_CHANGED", "player"); s.Flush(8)
            assert(history.active == spec)
        end
        local count = 0
        for specID, list in pairs(e.YiboBuilds.StatMonitor.defaults) do
            local seen = {}
            for _, field in ipairs(list) do
                assert(not seen[field] and (field ~= "block" or specID == 66 or specID == 73))
                seen[field] = true
            end
            assert(seen.mastery and seen.level and #list <= r.LIMITS.itemsPerFrame)
            count = count + 1
        end
        assert(count == 34)
        e.UnitRangedAttackPower = function() return 42000, 10, -5 end
        Switch(253)
        assert(widget.rows[1].name.text == ap and widget.rows[1].value.text == "42005")
        e.GetMeleeHaste = function() return 13.94 end
        e.GetCritChance = function() return 22.38 end
        e.GetExpertisePercent = function() return 7.16 end
        e.GetBlockChance = function() return 22.1 end
        e.GetDodgeChance = function() return 5 end
        e.GetParryChance = function() return 23.7 end
        Switch(71)
        assert(widget.rows[1].name.text == ap and widget.rows[1].value.text == "27600")
        Switch(73)
        local tank = zh and { "格挡", "躲闪", "招架", "精通", "总命中", "精准", "耐力", "力量", "装等" }
            or { "Block", "Dodge", "Parry", "Mastery", "Total hit", "Expertise", "Stamina", "Strength", "ilvl" }
        for i, value in ipairs({ "22.10%", "5.00%", "23.70%", "49.34%", "7.77%", "7.16%", "20003", "20001", "518.8" }) do
            assert(widget.rows[i].name.text == tank[i] and widget.rows[i].value.text == value, tank[i])
        end
        e.GetBlockChance, e.GetDodgeChance, e.GetParryChance = nil, function() return 99999 end, function() error("restricted") end
        Switch(73)
        for i = 1, 3 do assert(widget.rows[i].value.text == core.FloatingFormat.EMPTY) end
        e.GetExpertisePercent = nil
        Switch(71)
        assert(widget.rows[1].name.text == ap and widget.rows[2].value.text == "13.94%")
        assert(widget.rows[3].value.text == "22.38%" and widget.rows[4].value.text == "7.77%")
        local function Action(index, action)
            Control("floating.item:" .. index)[action]:Fire("OnClick"); s.Flush(8)
        end
        Action(1, "down")
        Action(2, "remove")
        assert(#preset.items == 7 and preset.items[1].ref.objectID == "speed")
        Control("floating.search").input.onSearch("stamina"); s.Flush(8)
        local add = Control("floating.result:" .. provider .. ":1")
        assert(add.choice.ref.objectID == "stamina")
        add.add:Fire("OnClick"); s.Flush(8)
        assert(#preset.items == 8 and preset.items[8].ref.objectID == "stamina")
        Switch(72)
        assert(preset.items[1].ref.objectID == "attack" and preset.items[8].ref.objectID == "level")
        Action(1, "remove")
        Switch(71)
        assert(preset.items[1].ref.objectID == "speed" and preset.items[8].ref.objectID == "stamina")
        Action(2, "up")
        assert(preset.items[1].ref.objectID == "crit")
        Control("floating.profileReset"):Fire("OnClick"); s.Flush(8)
        assert(preset.items[1].ref.objectID == "attack" and preset.items[8].ref.objectID == "level")
        Switch(72)
        assert(#preset.items == 7 and preset.items[1].ref.objectID == "strength")
        local limit = r.LIMITS.items
        r.LIMITS.items = 9
        Switch(73)
        assert(r:TemplateError(preset) == "total-limit" and not widget:IsShown())
        assert(r:RemoveItem(original, 1)); s.Flush(8)
        assert(preset.templateKey == "73" and widget:IsShown())
        r.LIMITS.items = limit
        assert(r:AddItem(original, refs[1])); s.Flush(8)
        Switch(72)
        assert(core.FloatingLayout:Enter())
        Switch(73)
        assert(preset.templateKey == "72")
        core.FloatingLayout:Exit(false); s.Flush(8)
        preset = display.frames[frame]
        assert(preset.templateKey == "73" and #preset.items == 9)
        for _, tankID in ipairs({ 66, 250, 104, 268 }) do
            Switch(tankID)
            local seen = {}
            for i, item in ipairs(preset.items) do
                assert(not seen[item.ref.objectID] and widget.rows[i]:IsShown())
                seen[item.ref.objectID] = true
            end
            assert(seen.dodge and seen.mastery and seen.accuracy and seen.expertise)
            assert((not not seen.block) == (tankID == 66) and (not not seen.parry) == (tankID ~= 104))
        end
        Switch(262)
        assert(#preset.items == 7 and not widget.rows[8]:IsShown())
    end
    local pin = Harness.Copy(refs[1])
    pin.scope = { kind = "character", characterID = id }
    now = now + 2
    assert(r:AddItem(frame, pin)); s.Flush(8)
    assert(widget.rows[1].name.text ~= names[1] and widget.rows[#names + 1].name.text ~= names[1])
    assert(r:RemoveItem(frame, #names + 1))
    assert(r:RenameFrame(frame, "Custom"))
    assert(r:RemoveItem(frame, 6))
    settings.floatingState.selected = original
    Click()
    assert(settings.floatingState.selected == frame and #display.frameOrder == 2)
    assert(ff:GetLayout(frame).anchor == "LEFT" and ff:GetLayout(frame).x == 42)
    assert(display.frames[frame].name == "Custom" and #display.frames[frame].items == #names - 1)
    local function Item() return r:GetDisplay(frame).items[1] end
    assert(Item().text == "27592", Item().state)
    power = 100
    e.GetCritChance = function() return 22.38 end
    config, branch, spec, now = 202, 2, 103, now + 2
    s.Event("PLAYER_TALENT_UPDATE")
    s.Flush(8)
    assert(Item().title == ap, Item().title)
    -- Simulate a proportional outlined font: the same byte count can grow
    -- past both a cached template and the initial percentage reserve.
    local function Ink(text)
        local width = text:GetStringWidth()
        if text.yiboFont.flags ~= "" then width = width + 5 end
        if text.text == "22.38%" then width = width + 6 * text.fontSize end
        return width
    end
    widget.widthProbe.GetUnboundedStringWidth = Ink
    e.GetMeleeHaste = function() return 13.94 end
    ff:SetAppearance(frame, "background", false)
    for _, align in ipairs({ "compact", "split" }) do
        ff:SetAppearance(frame, "align", align)
        e.GetCritChance = function() return 11.11 end
        now = now + 2; s.Event("UNIT_STATS", "player"); s.Flush(8)
        ff:InvalidateLayout(frame); s.Flush(8)
        local narrow = widget:GetWidth()
        e.GetCritChance = function() return 22.38 end
        now = now + 2; s.Event("UNIT_STATS", "player"); s.Flush(8)
        local wide = widget:GetWidth()
        assert(wide > narrow and widget.rows[2].value.text == "13.94%")
        for i = 2, 3 do
            local value = widget.rows[i].value
            assert(value.yiboFont.flags ~= "" and value:GetWidth() >= Ink(value) + 2, value.text)
        end
        e.GetCritChance = function() return 1.11 end
        now = now + 2; s.Event("UNIT_STATS", "player"); s.Flush(8)
        assert(widget:GetWidth() == wide)
    end
    e.GetCritChance = function() return 22.38 end
    now = now + 2; s.Event("UNIT_STATS", "player"); s.Flush(8)
    assert(Item().text == "115" and history.entries[first].values.spell == 27592)
    assert(history.active == (target == "Mists" and 103 or 202))
    assert(widget.rows[3].value.text == "22.38%" and widget.rows[4].value.text == "7.77%")
    e.GetCritChance = function() return 0 end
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
    if mop then assert(widget.rows[2].value.text == "20004" and widget.rows[3].value.text == "20005") end
    assert(widget.rows[mop and 4 or 2].value.text == "14.89%" and widget.rows[mop and 6 or 3].value.text == "20.14%")
    assert(widget.rows[mop and 7 or 4].value.text == "35" and widget.rows[5].value.text == "74.01%")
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
    if mop then
        local function Reload(coreSaved, nextSpec)
            local session = Harness.Boot({ coreSaved = Harness.Copy(coreSaved), client = target, locale = locale,
                coreRoot = "YiboCore", coreManifest = "YiboCore_Mists.toc",
                addons = {{ name = "YiboBuilds", root = "YiboBuilds", manifest = "YiboBuilds_Mists.toc" }},
                configure = function(env)
                    local methods = getmetatable(env.UIParent).__index
                    methods.SetInventoryItem = function() end
                    methods.NumLines = function() return 0 end
                    env.GetSpecialization = function() return 1 end
                    env.GetSpecializationInfo = function() return nextSpec, "Test" end
                    env.GetServerTime = function() return now end
                end })
            session.Flush(8)
            return session.Core.Database:GetDB().settings.floatingDisplay.frames[frame], session.Core
        end
        local legacy = Harness.Copy(oldCore)
        local old = legacy.settings.floatingDisplay.frames[frame]
        old.templateKey, old.items, old.appearance = nil, {}, { background = false }
        for i, ref in ipairs(refs) do old.items[i] = { ref = ref } end
        local migrated = Reload(legacy, 73)
        assert(#migrated.items == 9 and migrated.items[1].ref.objectID == "block")
        assert(migrated.appearance.background == false and migrated.layout.x == 42)
        old.items[1] = { ref = rating }
        old.items[2] = { ref = pin }
        local edited, loaded = Reload(legacy, 73)
        assert(#edited.items == 6 and edited.items[1].ref.objectID == "spellHit" and edited.templateEdited)
        local away, awayCore = Reload(loaded.Database:GetDB(), 71)
        assert(#away.items == 8 and away.items[1].ref.objectID == "attack")
        local back = Reload(awayCore.Database:GetDB(), 73)
        assert(#back.items == 6 and back.items[1].ref.objectID == "spellHit" and back.items[2].ref.scope.characterID == id)
        assert(awayCore.FloatingReadings:RemoveCharacterRefs(id) == 1)
        assert(#away.templateLists["73"] == 5)
    end
    local saved = Harness.Copy(db)
    local sv = target == "Mists" and "YiboBuildsDB" or "YiboBuildsForeverDB"
    local other = Harness.Boot({ coreSaved = oldCore, client = target, locale = locale, coreRoot = "YiboCore", coreManifest = "YiboCore_" .. target .. ".toc",
        addons = {{ name = "YiboBuilds", root = "YiboBuilds", manifest = "YiboBuilds_" .. target .. ".toc", saved = { [sv] = saved } }},
        configure = function(env)
            env.TEST_GUID = "Player-4800-0ABCDEF2"
            local methods = getmetatable(env.UIParent).__index
            methods.SetInventoryItem = function() end
            methods.NumLines = function() return 0 end
        end })
    local restored = other.Core.FloatingFrames:GetWidget(frame)
    local layout = other.Core.FloatingFrames:GetLayout(frame)
    assert(layout.anchor == "LEFT" and layout.x == 42 and layout.y == 31)
    assert(restored.points[1][1] == "LEFT" and math.abs(restored.points[1][4] - 42) <= 0.5)
    assert(other.Core.FloatingFrames:GetConditions(frame).combat == "show")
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
