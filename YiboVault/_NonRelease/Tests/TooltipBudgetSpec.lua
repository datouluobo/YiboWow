-- Run from the repository root with Lua 5.1. Simulate native tooltip layout
-- committing on Show, not necessarily between two AddLine calls.
local function Replay(target)
    local hooks, callbacks, post = {}, {}
    local height, base, revision, queries = 500, 348, 1, 0
    local holders = { { id = "A", name = "Alpha" }, { id = "B", name = "Beta" }, { id = "C", name = "Gamma" } }
    local tip = { lines = {}, shown = true }
    function tip:HookScript(event, fn)
        hooks[event] = hooks[event] or {}
        table.insert(hooks[event], fn)
    end
    function tip:Fire(event)
        for _, fn in ipairs(hooks[event] or {}) do fn(self) end
    end
    function tip:GetItem() return "食谱：煮蟹爪", self.link or "item:2698" end
    function tip:GetOwner() return self.owner end
    function tip:NumLines() return #self.lines end
    function tip:AddLine(text) table.insert(self.lines, text) end
    function tip:AddDoubleLine(left, right) self:AddLine(left .. " / " .. right) end
    function tip:IsShown() return self.shown end
    function tip:GetHeight() return self.height end
    function tip:Show() self.height = base + #self.lines * 17 end
    function tip:IsOwned(owner) return self.owner == owner end
    function tip:SetOwner(owner) self.owner = owner end
    function tip:SetHyperlink() self.lines = {}; self:Fire("OnTooltipCleared"); self:Show() end
    local function Flush()
        while #callbacks > 0 do table.remove(callbacks, 1)() end
    end
    _G.GameTooltip, _G.UIParent = tip, { GetHeight = function() return height end }
    _G.C_Timer = { After = function(_, callback) table.insert(callbacks, callback) end }
    _G.Enum = { TooltipDataType = { Item = 1 } }
    _G.TooltipDataProcessor = { AddTooltipPostCall = function(_, callback) post = callback end }
    _G.YiboVault = {
        db = { settings = {} }, GoalTargets = {}, IsGuildHidden = function() return false end,
        AccountPage = { GetTooltipScope = function()
            return { mode = "characters", characterIDs = { "A", "B", "C" } }, holders
        end },
        Core = { Characters = { GetCurrent = function() return holders[1] end } },
        Items = { GetRevision = function() return revision end, Query = function(_, options)
            assert(options.itemID == 2698)
            queries = queries + 1
            local records, bags = {}, {}
            for i, holder in ipairs(holders) do
                records[i] = { characterID = holder.id, source = "bags", quantity = 1 }
                local locations = {}
                for id = 0, 4 do locations[tostring(id)] = { status = "known" } end
                bags[holder.id] = { locations = locations }
            end
            return { records = records, coverage = { bags = bags } }
        end },
    }
    local vault = dofile("YiboVault/_NonRelease/Tests/Fixture.lua").Install()
    if target == "Forever" then dofile("YiboVault/Forever/Tooltip.lua") end
    dofile("YiboVault/Tooltip.lua")
    vault.Tooltip:Install()
    local function Refresh(first, stale)
        tip.lines = {}
        tip:Fire("OnTooltipCleared")
        if not stale then tip:Show() end
        local function Other() tip:AddLine("Recipe addon"); tip:Show() end
        if first then Other() end
        if target == "Forever" then post(tip, { id = 2698 }) else tip:Fire("OnTooltipSetItem") end
        if not first then Other() end
        tip:Fire("OnShow")
        Flush()
        local text = table.concat(tip.lines, "\n")
        assert(text:find("账号库存 / |cff20e0703|r", 1, true), text)
        local _, headers = text:gsub("账号库存", "")
        assert(headers == 1 and text:find("Recipe addon", 1, true), text)
        return text, tip:GetHeight()
    end
    local function Check(text, count)
        local _, rows = text:gsub(" / |cff20e0701|r%[", "")
        assert(rows == count, target .. " expected " .. count .. " detail rows:\n" .. text)
        assert((text:match("另有 (%d+) 名角色") or "0") == tostring(3 - count), text)
        for i = 1, count do assert(text:find(holders[i].name .. " / ", 1, true), text) end
    end
    -- At 500 UI units, 440 safe - 60 reserved - 348 native leaves
    -- one row before the recipe addon and zero after it.
    for _, space in ipairs({ 500, 520, 600, 500 }) do
        height = space
        local expected = space == 500 and 0 or space == 520 and 1 or 3
        local previous
        for i = 1, 12 do
            local text, pixels = Refresh(i % 2 == 0, i % 3 == 0)
            Check(text, expected)
            assert(pixels == ({ [0] = 416, [1] = 433, [3] = 450 })[expected], text)
            assert(not previous or pixels == previous, "tooltip height changed on refresh")
            previous = pixels
        end
    end
    base = 300
    Check(Refresh(false), 3)
    base = 348
    Check(Refresh(true), 0)
    assert(queries == 1, "layout changes should reuse the inventory query")
    -- A longer recipe block can consume the entire apparent free space
    -- even when the first callback sees 20+ rows available.
    height, base = 1000, 460
    for _, first in ipairs({ true, false }) do
        tip:SetHyperlink()
        if not first then post(tip, { id = 2698 }) end
        for i = 1, 21 do tip:AddLine("Recipe row " .. i) end
        tip:Show()
        if first then post(tip, { id = 2698 }) end
        Flush()
        Check(table.concat(tip.lines, "\n"), 0)
        assert(tip:GetHeight() == 868)
    end
    height, base = 500, 348
    tip:SetHyperlink(); tip:Fire("OnTooltipSetItem")
    tip.link = "item:123"
    Flush()
    assert(#tip.lines == 0, "late callback after item switch")
    tip.link = nil
    tip:SetHyperlink(); tip:Fire("OnTooltipSetItem")
    tip:SetOwner({})
    Flush()
    assert(#tip.lines == 0, "late callback after owner switch")
    tip:SetHyperlink(); tip:Fire("OnTooltipSetItem")
    tip:Fire("OnHide"); tip.shown, tip.lines = false, {}
    Flush()
    assert(#tip.lines == 0, "late callback after hide")
    if target == "Forever" then
        tip.shown = true
        vault:ShowStorageTooltip({ record = { itemID = 2698 }, locationText = "Bags" })
        Flush()
        Check(table.concat(tip.lines, "\n"), 0)
        assert(tip.lines[1] == "Bags")
    end
    print(target .. " 2698: 48 refreshes, 0/1/3/0 rows, total 3, native resize and hide passed")
end
Replay("Mists")
Replay("Forever")
