-- Run with CompareBusinessPages.py. Real Forever manifests, simulated WoW APIs/frames.
local workspace = ...
local Boot = dofile("_NonRelease/CoreForever/Harness.lua")
local records = {}
local function record(...)
    local values = {}
    for i = 1, select("#", ...) do values[i] = tostring(select(i, ...)) end
    records[#records + 1] = table.concat(values, " ")
end
local function shown(frames)
    local result = {}
    for _, frame in ipairs(frames) do if frame:IsShown() then result[#result + 1] = frame end end
    return result
end
local function same(a, b)
    return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end
local function run(locale)
    local e, core, fire, tick, load = Boot(true, nil, nil, function(env)
        env.GetLocale = function() return locale end
        local methods = getmetatable(env.UIParent).__index
        function methods:SetBackdropColor(...) self.fill = {...} end
        function methods:SetColorTexture(...) self.tint = {...} end
    end)
    local function flush()
        for i = 1, 20 do if #e.TEST_TIMERS == 0 then return end; tick() end
        error("timer loop")
    end
    e.TEST_GUID = "Player-Test-1"
    e.IsLoggedIn = function() return true end
    e.GetMoney = function() return 123456 end
    e.C_Item.GetItemInfo = function(id) if id == 1234 then return "Token" end end
    e.C_Item.GetItemCount = function(id) if id == 1234 then return 3 end end
    local factions = {}
    for i, id in ipairs({72, 9999}) do
        factions[i] = { factionID=id, name="Faction"..id, reaction=5, currentReactionThreshold=3000,
            nextReactionThreshold=9000, currentStanding=i == 1 and 4500 or -100,
            isHeader=false, isHeaderWithRep=false, isAccountWide=i == 2 }
    end
    e.C_Reputation = {
        GetNumFactions=function() return #factions end,
        GetFactionDataByIndex=function(i) return factions[i] end,
        GetFactionDataByID=function(id) for _, f in ipairs(factions) do if f.factionID == id then return f end end end,
    }
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN")
    for _, name in ipairs({"YiboCurrency", "YiboReputation"}) do
        for line in io.lines(name.."/"..name.."_Forever.toc") do
            line = line:gsub("\r", "")
            if line:match("%.lua$") then load(name.."/"..line:gsub("\\", "/"), name) end
        end
        fire("ADDON_LOADED", name)
        assert(e[name].initialized, name)
    end
    local view, colors = core.AccountView, core.UITheme.Colors
    local pager, update = {}, view.UpdateColumnPager
    function view:UpdateColumnPager(parent, id, key, info, ...)
        pager[id] = { key=key, info=info }
        return update(self, parent, id, key, info, ...)
    end
    local function open(id)
        view:ShowPage(id); flush()
        assert(view.activePageID == id)
        return assert(view.frame.instances[id])
    end
    local currency = e.YiboCurrency
    e.SlashCmdList.YCU(""); flush()
    local p = open("currency")
    local total = p.currencyRows[1].cells[2]
    assert(total:GetText() == currency:T("FOREVER.CUSTOM_UNKNOWN"))
    record(locale, "unknown", total:GetText())
    p = open("reputation")
    assert(#shown(p.matrixRows) == 0 and p.matrixEmpty:IsShown())
    record(locale, "empty", p.matrixEmpty:GetText())
    currency:GetSettings().customItems = { [1234]="Token" }
    fire("PLAYER_ENTERING_WORLD"); flush()
    local db = core.Database:GetDB().characters
    for i = 2, 9 do
        local alt = core.Defaults:Copy(db.byID[e.TEST_GUID])
        alt.id, alt.name, alt.seenOrder = "Player-Test-"..i, "Alt"..i, i
        db.byID[alt.id] = alt
        local snapshot = core.Defaults:Copy(e.YiboReputation.Store.db.characters[e.TEST_GUID])
        snapshot.factions[9999] = nil
        snapshot.factions[72].value = 3000 + i * 100
        e.YiboReputation.Store.db.characters[alt.id] = snapshot
        currency.Store.db.characters[alt.id] = { moneyCopper=i == 2 and 0 or 20000, observedAt=e.GetServerTime() }
    end
    core.Characters:InvalidateAllCache()
    for _, id in ipairs({"characters", "currency", "reputation"}) do
        p = open(id)
        local archive, money = id == "characters", id == "currency"
        local pages = pager[id].info.pages
        for page = 1, pages do
            if pager[id].info.page ~= page then view:SetColumnPage(id, pager[id].key, page, pages); flush() end
            local info = pager[id].info
            assert(info.page == page and info.pages == pages)
            local headers = shown(archive and p.listHeader.dynamicCells or money and p.currencyHeaders or p.matrixHeaders)
            local rows = shown(archive and p.rows or money and p.currencyRows or p.matrixRows)
            local scroll = archive and p.scroll or money and p.currencyScroll or p.matrixScroll
            assert(#rows == (archive and 9 or 2) and #headers > 1, id.." rows="..#rows.." headers="..#headers)
            record("page", locale, id, page.."/"..pages, #rows.."x"..#headers, info.first, info.last, info.total,
                scroll.contentHeight, scroll:GetVerticalScroll())
            if workspace and archive then assert(same(p.listHeader.bg.tint, colors.toolbar), "archive toolbar") end
            local current, class = false, e.RAID_CLASS_COLORS.DRUID
            local classColor = { class.r, class.g, class.b }
            for j, header in ipairs(headers) do
                local label = archive and header or header.label
                current = current or label:GetText() == "ProbeCharacter"
                record("header", j, label:GetText(), header:GetWidth(), label.fontSize, label.justifyH,
                    same(label.textColor, classColor))
                if not archive then assert(same(header.fill, colors.toolbar), id.." toolbar") end
            end
            if not archive then
                local outline = money and p.__yiboCurrentCharacterOutline or p.currentCharacterOutline
                assert(outline:IsShown() == current, id.." current column")
                record("column", outline:IsShown(), current and outline.points[1][4])
            end
            for i, row in ipairs(rows) do
                local cells = shown(archive and row.dynamicCells or row.cells)
                assert(#cells == #headers, id.." cell count")
                record("row", i, row:GetHeight(), archive and row.__yiboCurrentCharacterOutline:IsShown(),
                    money and row.entry.id or row.matrixNode and row.matrixNode.factionID)
                assert(same(row.fill, i % 2 == 0 and colors.alternate or colors.row), id.." stripe")
                if workspace then
                    assert(row.columnTints[2]:IsShown() and not row.columnTints[1]:IsShown(), id.." tint")
                    assert(same(row.__yiboPixelBorder.color, p.matrixLineColor or colors.matrixLine), id.." rule")
                end
                if archive then
                    assert(row.__yiboCurrentCharacterOutline:IsShown() == (cells[1]:GetText() == "ProbeCharacter"), "current row")
                end
                for j, cell in ipairs(cells) do
                    record("cell", j, cell:GetText(), cell:GetWidth(), cell.fontSize, cell.justifyH,
                        same(cell.textColor, colors.muted), same(cell.textColor, classColor))
                    if row.displays and j > 1 then
                        local value = row.displays[j - 1]
                        record("state", value.fraction, value.muted, row.progressBars[j].base:IsShown(), table.concat(value.details, "|"))
                    end
                end
            end
        end
    end
end
run("zhCN"); run("enUS")
return table.concat(records, "\n")
