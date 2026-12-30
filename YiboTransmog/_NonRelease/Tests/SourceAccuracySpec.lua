-- Run independently from the repository root with Lua 5.1.
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local function Run(target, project)
    local world = M.NewWorld()
    -- Synthetic source IDs. Only item, progress and current ownership are example inputs.
    local group = {}
    for i = 1, 9 do group[i] = { id = 100 + i, itemID = 200 + i, owned = i <= 6 } end
    group[1].itemID, group[9].itemID = 55576, 55576
    M.AddAppearance(world, 1, 10, group)
    M.AddAppearance(world, 1, 20, { { id = 201, itemID = 301 }, { id = 202, itemID = 302 },
        { id = 203, itemID = 10223, owned = true }, { id = 204, itemID = 304 } })
    M.AddAppearance(world, 1, 30, { { id = 301, itemID = 401 }, { id = 302, itemID = 402, owned = "conditional" } })
    M.InstallWoW(world, { projectID = project })
    _G.WOW_PROJECT_MISTS_CLASSIC, _G.WOW_PROJECT_MAINLINE = 19, 1
    if project == 19 then
        _G.GetBuildInfo = function() return "5.5.4", "71317", "", 50504 end
    elseif project == 1 then
        _G.GetBuildInfo = function() return "12.1.7", "71423", "", 120107 end
        _G.UnitClass = function() return "Druid", "DRUID", 11 end
        _G.C_SpecializationInfo = { GetAllClassIDs = function() return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 } end }
        local filter = 11
        C_TransmogCollection.GetClassFilter = function() return filter end
        C_TransmogCollection.SetClassFilter = function(id) filter = id end
    end
    M.InstallCore()
    local addon = M.LoadAddon("YiboTransmog", "YiboTransmog_" .. target .. ".toc")
    local native, collection = C_TransmogCollection, addon.Collection
    local function Equal(actual, expected, label) M.equal(actual, expected, target .. ": " .. label) end
    Equal(addon.Index:ResolveItem(401), "uncollected", "cold index excludes temporary sibling")
    local list = native.GetAllAppearanceSources
    native.GetAllAppearanceSources = function() return { 201, 202 } end
    Equal(addon.Index:ResolveItem(401), "unknown", "current missing from native list")
    native.GetAllAppearanceSources = list
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    M.RunTimers()
    M.check(addon.initialized and addon.Index:IsReady(), target .. " initialized")

    local variant = "|Hitem:55576:0:0:0:0:0:-9|h[Variant]|h"
    local itemInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(ref) return itemInfo(ref == variant and 55576 or ref) end
    local instant, appearance = C_Item.GetItemInfoInstant, native.GetItemInfo
    C_Item.GetItemInfoInstant = function(ref) return instant(ref == variant and 55576 or ref) end
    native.GetItemInfo = function(ref)
        if ref == variant then return 10, 109 end
        if ref == 55576 then return 10, 101 end
        return appearance(ref)
    end
    local function Hover(id, link)
        local tip, lines = M.NewRegion("Frame"), {}
        function tip:GetItem() return "item", nil, id end
        function tip:AddLine(text) lines[#lines + 1] = { text } end
        function tip:AddDoubleLine(text, right) lines[#lines + 1] = { text, right } end
        addon.ItemHooks:Apply(tip, { id = id, hyperlink = link })
        return lines[1] and lines[1][1], lines[2] and lines[2][2]
    end
    -- Legacy tooltips can expose the exact link only on GetItem.
    _G.TooltipUtil = { GetDisplayedItem = function() return "item", nil, 55576 end }
    local legacy = { GetItem = function() return "item", variant, 55576 end }
    Equal(collection:ReadTooltipItem(legacy), variant, "legacy tooltip keeps modifiers")
    _G.TooltipUtil = nil
    local headline, mark = Hover(55576, variant)
    Equal(headline, "幻化：同外观已收集    来源 6/9（另1条）", "variant progress")
    Equal(mark, "|A:common-icon-redx:14:14|a", "current variant missing")
    Equal(Hover(55576), "幻化：已收集    来源 6/9（另1条）", "base item remains distinct")
    headline, mark = Hover(10223, variant)
    Equal(headline, "幻化：已收集    来源 1/4", "ignore unrelated hyperlink")
    Equal(mark, "|A:common-icon-checkmark:14:14|a", "current source owned")
    local hooks = addon.ItemHooks
    for _, limit in ipairs({ 0, 1, 4, 8 }) do
        addon.Store.db.settings.sourceLimit = limit
        Equal(hooks.BadgeIcon(variant), hooks.OTHER_SOURCE_ICON, "missing current, limit " .. limit)
        Equal(hooks.BadgeIcon(10223, true), hooks.PARTIAL_OWNED_ICON, "owned current, limit " .. limit)
        M.check(Hover(55576, variant):find("6/9", 1, true), "progress independent of limit")
    end
    local temporary = addon.Hints:TooltipLines(addon.Hints:Describe(401))
    M.check(temporary[1].text:find("0/2", 1, true), "temporary not counted as permanent")
    Equal(temporary[#temporary].right, "临时入藏", "temporary sibling not checked")
    world.secretSources[109] = true
    M.now = M.now + 1
    headline, mark = Hover(55576, variant)
    Equal(headline, "幻化：未知    来源 6/9（1 个未知）（另1条）", "unknown disclosed")
    Equal(mark, "未知", "unknown has no negative mark")
    world.secretSources[109] = nil
    Equal(Hover(55576, variant), "幻化：同外观已收集    来源 6/9（另1条）", "unknown retries")
    local flags = native.GetAppearanceInfoBySource
    native.GetAppearanceInfoBySource = function() error("unreadable") end
    Equal(collection:GetSourceState(203), nil, "failed state read is not permanent")
    native.GetAppearanceInfoBySource = flags
    Equal(collection:GetSourceState(203), "permanent", "read recovers")
end

Run("Mists", 19)
Run("Forever", 18)
Run("Mainline", 1)
M.finish("SourceAccuracySpec")
