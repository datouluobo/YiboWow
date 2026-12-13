local addonName, P = ...
-- 0.1.0 (2026-12-13): first Mists (MoP Classic 5.5.x) transmog evidence probe for YiboTransmog Mists.
-- Structure follows YiboTransmogForeverProbe 0.1.3; Mists additions:
--   /ytmm api   inventory of C_Transmog* / C_Item / C_Container functions, events, enums and chat globals
--               (Mists is the old architecture; the classic API export is not a usable list).
--   watch       equippable items looted / received / equipped are tracked automatically: appearance state
--               (has, permanent, conditional) at entry, +3 s, +15 s and on every collection event, equip or
--               bag change, with trade / refund timers from the native tooltip. Answers "own loot only",
--               "temporary until bound", "removed on trade/refund" and grey/white collectability.
--   chat        native collection system lines (ERR_LEARN/REVOKE_TRANSMOG_S) are matched and compared with
--               SOURCE_ADDED / REMOVED so event reliability can be judged.
local VERSION, MAX_SAMPLES, MAX_LIST, MAX_SOURCES, MAX_BAG_ITEMS, MAX_SETS = "0.1.0", 24, 4096, 24, 48, 40
local MAX_CAT_SCAN, MAX_CAT_ROWS, MAX_ADDED, MAX_EVENTS, MAX_WATCH, MAX_TIMELINE, MAX_CHAT = 800, 12, 200, 64, 32, 400, 60
local db, session, inWorld, reportWindow, scanTip
local function pack(...) return { n = select("#", ...), ... } end
local function restricted(value)
    if type(issecretvalue) ~= "function" then return false end
    local ok, result = pcall(issecretvalue, value)
    return not ok or result == true
end
local function clean(value, depth, seen)
    if restricted(value) then return "<restricted>" end
    local kind = type(value)
    if kind == "nil" then return "<nil>" end
    if kind == "boolean" then return value end
    if kind == "string" then return string.sub(value, 1, 2048) end
    if kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then return "<non-finite>" end
        return value
    end
    if kind ~= "table" then return "<" .. kind .. ">" end
    if depth >= 6 then return "<depth-limit>" end
    if seen[value] then return "<cycle>" end
    seen[value] = true
    local result, count = {}, 0
    for key, item in pairs(value) do
        count = count + 1
        if count > MAX_LIST then result.__truncated = true; break end
        if not restricted(key) and (type(key) == "string" or type(key) == "number") then
            result[key] = clean(item, depth + 1, seen)
        end
    end
    seen[value] = nil
    return result
end
local function safe(value)
    local ok, result = pcall(clean, value, 0, {})
    if ok then return result end
    return "<unreadable>"
end
local function resolve(path)
    local value = _G
    for segment in string.gmatch(path, "[^.]+") do
        if type(value) ~= "table" then return nil end
        value = value[segment]
    end
    return value
end
-- Call sites below are a fixed read-only whitelist. Slash input is only an item ID/link or category number.
-- No filter, outfit, favorite, situation, CVar, set-collection or transmogrify setters are called.
local function read(path, ...)
    local fn = resolve(path)
    if type(fn) ~= "function" then return { status = "missing" } end
    local raw = pack(pcall(fn, ...))
    if not raw[1] then return { status = "error", error = safe(raw[2]) } end
    local result = { status = "returned_unverified", n = raw.n - 1, values = {}, types = {} }
    for i = 2, raw.n do
        result.values[i - 1] = safe(raw[i])
        result.types[i - 1] = restricted(raw[i]) and "restricted" or type(raw[i])
    end
    return result
end
local function first(result) return result and result.values and result.values[1] end
local function value(result, index) return result and result.values and result.values[index] end
local function positive(v)
    return type(v) == "number" and v > 0 and v < 2147483648 and v == math.floor(v)
end
local function counter(v)
    return type(v) == "number" and v >= 0 and v <= 9007199254740990 and v == math.floor(v)
end
local function now() return first(read("GetTime")) end
local function after(delay, fn)
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then C_Timer.After(delay, fn) end
end
local function validStore(store)
    if store == nil then return true end
    if type(store) ~= "table" or store.schema ~= 1 or type(store.samples) ~= "table"
        or not counter(store.nextSample) or not counter(store.sessions) or #store.samples > MAX_SAMPLES then return false end
    local count = 0
    for index, sample in pairs(store.samples) do
        count = count + 1
        if not positive(index) or index > #store.samples or type(sample) ~= "table"
            or not positive(sample.id) or sample.id > store.nextSample then return false end
    end
    return count == #store.samples
end
local function say(key, ...)
    print("|cff20e070[YiboTransmogMistsProbe]|r " .. string.format(P.text[key], ...))
end
-- Runtime identity is the product ID; the Interface number is only recorded.
local function isMists()
    return type(WOW_PROJECT_MISTS_CLASSIC) == "number" and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC
end

------------------------------------------------------------------------------------------------------------------------
-- API inventory
------------------------------------------------------------------------------------------------------------------------
-- What YiboTransmog Forever/Collection.lua needs (REQUIRED / OPTIONAL) plus everything the Mists design table lists.
local API_REQUIRED = {
    "C_TransmogCollection.GetCategoryAppearances", "C_TransmogCollection.GetAllAppearanceSources",
    "C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance", "C_TransmogCollection.GetSourceInfo",
    "C_TransmogCollection.GetItemInfo", "C_Item.GetItemInfoInstant",
}
local API_OPTIONAL = {
    "C_TransmogCollection.GetAppearanceInfoBySource", "C_TransmogCollection.GetAppearanceSourceDrops",
    "C_TransmogCollection.GetAppearanceSources", "C_TransmogCollection.GetAppearanceSourceInfo",
    "C_TransmogCollection.GetCategoryInfo", "C_TransmogCollection.GetCategoryCollectedCount",
    "C_TransmogCollection.GetCategoryTotal", "C_TransmogCollection.GetFilteredCategoryCollectedCount",
    "C_TransmogCollection.GetFilteredCategoryTotal", "C_TransmogCollection.PlayerCanCollectSource",
    "C_TransmogCollection.AccountCanCollectSource", "C_TransmogCollection.PlayerKnowsSource",
    "C_TransmogCollection.PlayerHasTransmog", "C_TransmogCollection.PlayerHasTransmogByItemInfo",
    "C_TransmogCollection.GetSourceRequiredHoliday", "C_TransmogCollection.GetNumTransmogSources",
    "C_TransmogCollection.HasAnyAppearance", "C_TransmogCollection.GetLatestAppearance",
    "C_TransmogCollection.GetClassFilter", "C_TransmogCollection.GetCollectedShown",
    "C_TransmogCollection.GetUncollectedShown", "C_TransmogCollection.IsUsingDefaultFilters",
    "C_TransmogCollection.GetIllusions", "C_TransmogCollection.GetIllusionInfo",
    "C_TransmogCollection.GetAppearanceCameraID", "C_TransmogCollection.IsAppearanceHiddenVisual",
    "C_TransmogSets.GetAllSets", "C_TransmogSets.GetBaseSets", "C_TransmogSets.GetBaseSetsCounts",
    "C_TransmogSets.GetFullBaseSetsCounts", "C_TransmogSets.GetVariantSets", "C_TransmogSets.GetSetInfo",
    "C_TransmogSets.GetSetPrimaryAppearances", "C_TransmogSets.GetAllSourceIDs",
    "C_TransmogSets.GetSetsContainingSourceID", "C_TransmogSets.GetValidBaseSetsCountsForCharacter",
    "C_TransmogSets.HasUsableSets", "C_TransmogSets.GetTransmogSetsClassFilter",
    "C_Transmog.IsAtTransmogNPC", "C_Transmog.GetSlotInfo", "C_Transmog.GetSlotVisualInfo",
    "C_TransmogOutfitInfo.IsTransmogEnabled",
    "C_Item.GetItemInfo", "C_Item.RequestLoadItemDataByID", "C_Item.IsItemDataCachedByID", "C_Item.IsBound",
    "C_Item.GetItemLearnTransmogSet", "C_Item.DoesItemExist",
    "C_Container.GetContainerNumSlots", "C_Container.GetContainerItemInfo",
    "C_Container.GetContainerItemPurchaseInfo", "C_Container.GetContainerItemLink",
    "C_TooltipInfo.GetBagItem", "C_TooltipInfo.GetInventoryItem", "C_TooltipInfo.GetHyperlink",
    "GetItemInfo", "GetItemInfoInstant", "GetContainerNumSlots", "GetContainerItemInfo",
    "GetContainerItemPurchaseInfo", "GetInventoryItemLink", "GetQuestItemLink", "GetQuestReward",
    "GetNumQuestChoices", "GetNumQuestRewards", "GetQuestItemInfo", "GetQuestID", "GetQuestRewardLinks",
    "GetBuildInfo", "GetServerTime", "debugprofilestop", "issecretvalue", "hooksecurefunc",
}
local API_NAMESPACES = { "C_TransmogCollection", "C_TransmogSets", "C_Transmog", "C_TransmogOutfitInfo" }
local API_EVENTS = {
    "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_COLLECTION_SOURCE_REMOVED", "TRANSMOG_COLLECTION_UPDATED",
    "TRANSMOG_COLLECTION_ITEM_UPDATE", "TRANSMOG_COLLECTION_CAMERA_UPDATE", "TRANSMOG_SOURCE_COLLECTABILITY_UPDATE",
    "TRANSMOG_COSMETIC_COLLECTION_SOURCE_ADDED", "TRANSMOG_SETS_UPDATE_FAVORITE", "TRANSMOG_SEARCH_UPDATED",
    "TRANSMOGRIFY_OPEN", "TRANSMOGRIFY_CLOSE", "TRANSMOGRIFY_UPDATE", "TRANSMOGRIFY_SUCCESS",
    "TRANSMOG_DISPLAYED_OUTFIT_CHANGED", "TRANSMOG_OUTFITS_CHANGED",
    "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
}
local CHAT_GLOBALS = { "ERR_LEARN_TRANSMOG_S", "ERR_REVOKE_TRANSMOG_S", "ERR_LEARN_TRANSMOG_SET_S",
    "BIND_TRADE_TIME_REMAINING", "REFUND_TIME_REMAINING", "TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN",
    "TRANSMOGRIFY_TOOLTIP_APPEARANCE_KNOWN", "TRANSMOGRIFY_TOOLTIP_ITEM_UNKNOWN_APPEARANCE_KNOWN",
    "TRANSMOGRIFY_INVALID_CANNOT_USE", "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_CREATED_SELF", "ITEM_SOULBOUND", "ITEM_BIND_ON_EQUIP", "ITEM_BIND_ON_PICKUP" }

local function collectApi()
    local a = { required = {}, optional = {}, namespaces = {}, events = {}, enums = {}, globals = {}, missingRequired = {} }
    for _, path in ipairs(API_REQUIRED) do
        local kind = type(resolve(path)); a.required[path] = kind
        if kind ~= "function" then a.missingRequired[#a.missingRequired + 1] = path end
    end
    for _, path in ipairs(API_OPTIONAL) do a.optional[path] = type(resolve(path)) end
    for _, ns in ipairs(API_NAMESPACES) do
        local t, names = resolve(ns), {}
        if type(t) == "table" then
            for k, v in pairs(t) do if type(k) == "string" and type(v) == "function" then names[#names + 1] = k end end
            table.sort(names)
            a.namespaces[ns] = names
        else
            a.namespaces[ns] = "<" .. type(t) .. ">"
        end
    end
    -- RegisterEvent on an unknown event raises; a throwaway frame keeps the real handler untouched.
    local f = CreateFrame("Frame")
    for _, event in ipairs(API_EVENTS) do
        local ok = pcall(f.RegisterEvent, f, event)
        a.events[event] = ok and "ok" or "unknown"
    end
    f:UnregisterAllEvents()
    for _, name in ipairs({ "TransmogCollectionType", "TransmogSource", "TransmogSlot", "TransmogModification",
        "ItemArmorSubclass", "ItemWeaponSubclass", "TransmogType" }) do
        local e = type(Enum) == "table" and Enum[name]
        a.enums[name] = type(e) == "table" and safe(e) or "<" .. type(e) .. ">"
    end
    for _, name in ipairs(CHAT_GLOBALS) do a.globals[name] = safe(_G[name]) end
    return a
end

------------------------------------------------------------------------------------------------------------------------
-- Per-source / per-item rows
------------------------------------------------------------------------------------------------------------------------
local function sourceRow(sourceID)
    return { sourceID = sourceID, info = read("C_TransmogCollection.GetSourceInfo", sourceID),
        bySource = read("C_TransmogCollection.GetAppearanceInfoBySource", sourceID),
        sourceInfo = read("C_TransmogCollection.GetAppearanceSourceInfo", sourceID),
        playerCan = read("C_TransmogCollection.PlayerCanCollectSource", sourceID),
        accountCan = read("C_TransmogCollection.AccountCanCollectSource", sourceID),
        known = read("C_TransmogCollection.PlayerKnowsSource", sourceID),
        has = read("C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance", sourceID),
        drops = read("C_TransmogCollection.GetAppearanceSourceDrops", sourceID),
        holiday = read("C_TransmogCollection.GetSourceRequiredHoliday", sourceID),
        sets = read("C_TransmogSets.GetSetsContainingSourceID", sourceID) }
end
local function itemRow(ref)
    local row = { ref = safe(ref), info = read("C_Item.GetItemInfo", ref), instant = read("C_Item.GetItemInfoInstant", ref),
        tmog = read("C_TransmogCollection.GetItemInfo", ref),
        hasByInfo = read("C_TransmogCollection.PlayerHasTransmogByItemInfo", ref),
        learnSet = read("C_Item.GetItemLearnTransmogSet", ref) }
    if row.info.status == "missing" then row.info = read("GetItemInfo", ref) end
    if row.instant.status == "missing" then row.instant = read("GetItemInfoInstant", ref) end
    local itemID = first(row.instant)
    if positive(itemID) then
        row.has = read("C_TransmogCollection.PlayerHasTransmog", itemID)
        if first(row.info) == nil then row.requestedLoad = read("C_Item.RequestLoadItemDataByID", itemID).status end
    end
    local appearanceID, sourceID = value(row.tmog, 1), value(row.tmog, 2)
    if positive(sourceID) then row.source = sourceRow(sourceID) end
    if positive(appearanceID) then
        row.allSources, row.others = read("C_TransmogCollection.GetAllAppearanceSources", appearanceID), {}
        local list = first(row.allSources)
        if type(list) == "table" then
            for i = 1, math.min(#list, MAX_SOURCES) do
                local id = list[i]
                if positive(id) and id ~= sourceID then
                    row.others[#row.others + 1] = { sourceID = id, info = read("C_TransmogCollection.GetSourceInfo", id),
                        has = read("C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance", id) }
                end
            end
            row.othersTruncated = #list > MAX_SOURCES or nil
        end
    end
    return row
end

-- Native tooltip lines that describe trade / refund windows and the transmog collection hint. Read-only:
-- a private hidden GameTooltip is filled with SetBagItem / SetInventoryItem / SetHyperlink and only read.
local function formatPattern(text)
    if type(text) ~= "string" or text == "" then return nil end
    local marked = string.gsub(text, "%%%d?%$?[sd]", "\001")
    local escaped = string.gsub(marked, "([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    escaped = string.gsub(escaped, "\001", ".+")
    return "^" .. escaped .. "$"
end
local TIP_KEYS = { "BIND_TRADE_TIME_REMAINING", "REFUND_TIME_REMAINING", "TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN",
    "TRANSMOGRIFY_TOOLTIP_APPEARANCE_KNOWN", "TRANSMOGRIFY_TOOLTIP_ITEM_UNKNOWN_APPEARANCE_KNOWN", "ITEM_SOULBOUND",
    "ITEM_BIND_ON_EQUIP", "ITEM_BIND_ON_PICKUP", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND" }
local function tooltipFacts(kind, a, b)
    local facts, lines = {}, {}
    local api = kind == "bag" and resolve("C_TooltipInfo.GetBagItem") or kind == "inv" and resolve("C_TooltipInfo.GetInventoryItem")
    if type(api) == "function" then
        local ok, data = pcall(api, a, b)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, l in ipairs(data.lines) do if type(l) == "table" and type(l.leftText) == "string" then lines[#lines + 1] = l.leftText end end
            facts.via = "C_TooltipInfo"
        end
    end
    if #lines == 0 and type(CreateFrame) == "function" then
        if not scanTip then
            local ok, tip = pcall(CreateFrame, "GameTooltip", "YiboTransmogMistsProbeTip", nil, "GameTooltipTemplate")
            if ok then scanTip = tip end
        end
        if scanTip then
            local ok = pcall(function()
                scanTip:SetOwner(WorldFrame, "ANCHOR_NONE"); scanTip:ClearLines()
                if kind == "bag" then scanTip:SetBagItem(a, b) elseif kind == "inv" then scanTip:SetInventoryItem("player", a)
                else scanTip:SetHyperlink(a) end
                for i = 1, math.min(scanTip:NumLines() or 0, 40) do
                    local fs = _G["YiboTransmogMistsProbeTipTextLeft" .. i]
                    local text = fs and fs:GetText()
                    if type(text) == "string" then lines[#lines + 1] = text end
                end
                scanTip:Hide()
            end)
            facts.via = ok and "GameTooltip" or "tooltip-error"
        end
    end
    for _, key in ipairs(TIP_KEYS) do
        local pattern = formatPattern(_G[key])
        if pattern then
            for _, text in ipairs(lines) do
                if string.find(text, pattern) then facts[key] = string.sub(text, 1, 160); break end
            end
        end
    end
    facts.lineCount = #lines
    return facts
end

------------------------------------------------------------------------------------------------------------------------
-- Categories, sets, display
------------------------------------------------------------------------------------------------------------------------
local function categoryIDs()
    local ids, enum = {}, type(Enum) == "table" and Enum.TransmogCollectionType
    if type(enum) == "table" then
        for _, id in pairs(enum) do if positive(id) then ids[#ids + 1] = id end end
    end
    if #ids == 0 then for id = 1, 29 do ids[id] = id end end
    table.sort(ids)
    return ids
end
local function collectCategories()
    local rows = {}
    for _, id in ipairs(categoryIDs()) do
        rows[#rows + 1] = { id = id, info = read("C_TransmogCollection.GetCategoryInfo", id),
            collected = read("C_TransmogCollection.GetCategoryCollectedCount", id),
            total = read("C_TransmogCollection.GetCategoryTotal", id),
            filteredCollected = read("C_TransmogCollection.GetFilteredCategoryCollectedCount", id),
            filteredTotal = read("C_TransmogCollection.GetFilteredCategoryTotal", id) }
    end
    return rows
end
local function collectSets()
    local all = read("C_TransmogSets.GetAllSets")
    local s = { all = { status = all.status, n = all.n }, base = read("C_TransmogSets.GetBaseSetsCounts"),
        fullBase = read("C_TransmogSets.GetFullBaseSetsCounts"),
        validBase = read("C_TransmogSets.GetValidBaseSetsCountsForCharacter"), usable = read("C_TransmogSets.HasUsableSets"),
        classFilter = read("C_TransmogSets.GetTransmogSetsClassFilter"),
        count = 0, collected = 0, hidden = 0, valid = 0, limited = 0, variants = 0, byExpansion = {}, rows = {} }
    local list = first(all)
    if type(list) ~= "table" then return s end
    for _, set in ipairs(list) do
        if type(set) == "table" then
            s.count = s.count + 1
            if set.collected == true then s.collected = s.collected + 1 end
            if set.hiddenUntilCollected == true then s.hidden = s.hidden + 1 end
            if set.validForCharacter == true then s.valid = s.valid + 1 end
            if set.limitedTimeSet == true then s.limited = s.limited + 1 end
            if positive(set.baseSetID) then s.variants = s.variants + 1 end
            local key = tostring(set.expansionID)
            s.byExpansion[key] = (s.byExpansion[key] or 0) + 1
            if #s.rows < MAX_SETS then
                s.rows[#s.rows + 1] = { setID = set.setID, name = set.name, label = set.label, baseSetID = set.baseSetID,
                    expansionID = set.expansionID, patchID = set.patchID, classMask = set.classMask, collected = set.collected,
                    validForCharacter = set.validForCharacter, hiddenUntilCollected = set.hiddenUntilCollected,
                    requiredFaction = set.requiredFaction }
            end
        end
    end
    local firstSet = s.rows[1] and s.rows[1].setID
    if positive(firstSet) then
        s.firstPrimary = read("C_TransmogSets.GetSetPrimaryAppearances", firstSet)
        s.firstSources = read("C_TransmogSets.GetAllSourceIDs", firstSet)
    end
    return s
end
local function collectDisplay()
    return { transmogEnabled = read("C_TransmogOutfitInfo.IsTransmogEnabled"), atNPC = read("C_Transmog.IsAtTransmogNPC"),
        collectedShown = read("C_TransmogCollection.GetCollectedShown"),
        uncollectedShown = read("C_TransmogCollection.GetUncollectedShown"),
        defaultFilters = read("C_TransmogCollection.IsUsingDefaultFilters"),
        classFilter = read("C_TransmogCollection.GetClassFilter"),
        illusions = (function()
            local r = read("C_TransmogCollection.GetIllusions")
            local list = first(r)
            return { status = r.status, count = type(list) == "table" and #list or nil,
                sample = type(list) == "table" and safe(list[1]) or nil }
        end)() }
end

local function collectCategory(id)
    local list = read("C_TransmogCollection.GetCategoryAppearances", id)
    local c = { id = id, info = read("C_TransmogCollection.GetCategoryInfo", id), status = list.status, total = 0, collected = 0,
        usable = 0, hidden = 0, scanned = 0, sourceTypes = {}, sourceCollected = 0, sourceTotal = 0, collectedRows = {}, missingRows = {},
        firstRaw = nil }
    local appearances = first(list)
    if type(appearances) ~= "table" then return c end
    c.total = #appearances
    c.firstRaw = safe(appearances[1])
    for i, a in ipairs(appearances) do
        if type(a) == "table" then
            if a.isCollected == true then c.collected = c.collected + 1 end
            if a.isUsable == true then c.usable = c.usable + 1 end
            if a.isHideVisual == true then c.hidden = c.hidden + 1 end
            if i <= MAX_CAT_SCAN and positive(a.visualID) then
                c.scanned = c.scanned + 1
                local sources = first(read("C_TransmogCollection.GetAppearanceSources", a.visualID, id))
                local brief = {}
                if type(sources) == "table" then
                    for _, src in ipairs(sources) do
                        if type(src) == "table" then
                            local key = tostring(src.sourceType)
                            c.sourceTypes[key] = (c.sourceTypes[key] or 0) + 1
                            c.sourceTotal = c.sourceTotal + 1
                            if src.isCollected == true then c.sourceCollected = c.sourceCollected + 1 end
                            if #brief < 4 then
                                brief[#brief + 1] = { sourceID = src.sourceID, itemID = src.itemID, name = src.name, quality = src.quality,
                                    sourceType = src.sourceType, isCollected = src.isCollected, playerCanCollect = src.playerCanCollect,
                                    isValidSourceForPlayer = src.isValidSourceForPlayer, useError = src.useError }
                            end
                        end
                    end
                end
                local rows = a.isCollected == true and c.collectedRows or c.missingRows
                if #rows < MAX_CAT_ROWS then
                    rows[#rows + 1] = { visualID = a.visualID, isCollected = a.isCollected, isUsable = a.isUsable,
                        canDisplayOnPlayer = a.canDisplayOnPlayer, minIlvl = a.minIlvl, hasRequiredHoliday = a.hasRequiredHoliday,
                        sourceCount = type(sources) == "table" and #sources or nil, sources = brief }
                end
            end
        end
    end
    c.scanTruncated = c.total > MAX_CAT_SCAN or nil
    return c
end

local function collectBags()
    local rows, scanned = {}, 0
    local numSlots = resolve("C_Container.GetContainerNumSlots") and "C_Container.GetContainerNumSlots" or "GetContainerNumSlots"
    local itemInfo = resolve("C_Container.GetContainerItemInfo") and "C_Container.GetContainerItemInfo" or "GetContainerItemInfo"
    local purchase = resolve("C_Container.GetContainerItemPurchaseInfo") and "C_Container.GetContainerItemPurchaseInfo"
        or "GetContainerItemPurchaseInfo"
    for bag = 0, 4 do
        local slots = first(read(numSlots, bag))
        if counter(slots) then
            for slot = 1, slots do
                local res = read(itemInfo, bag, slot)
                local info, link, quality, bound = first(res), nil, nil, nil
                if type(info) == "table" then link, quality, bound = info.hyperlink, info.quality, info.isBound
                else link, quality, bound = value(res, 7), value(res, 4), value(res, 11) end
                if type(link) == "string" and #rows < MAX_BAG_ITEMS then
                    scanned = scanned + 1
                    local inst = read("C_Item.GetItemInfoInstant", link)
                    if inst.status == "missing" then inst = read("GetItemInfoInstant", link) end
                    local classID = value(inst, 6)
                    if classID == 2 or classID == 4 then
                        local r = itemRow(link)
                        r.bag, r.slot, r.quality, r.isBound = bag, slot, quality, bound
                        r.purchase = read(purchase, bag, slot, false)
                        r.tip = tooltipFacts("bag", bag, slot)
                        rows[#rows + 1] = r
                    end
                end
            end
        end
    end
    return rows, scanned
end

------------------------------------------------------------------------------------------------------------------------
-- Class scan (same method as Forever T6)
------------------------------------------------------------------------------------------------------------------------
local classScan
local function armorSubclass(sourceID)
    local info = first(read("C_TransmogCollection.GetSourceInfo", sourceID))
    local itemID = type(info) == "table" and info.itemID
    if not positive(itemID) then return "noitem", nil end
    local instant = read("C_Item.GetItemInfoInstant", itemID)
    if instant.status == "missing" then instant = read("GetItemInfoInstant", itemID) end
    return tostring(value(instant, 6)) .. "." .. tostring(value(instant, 7)), info
end
local function bump(map, key) map[key] = (map[key] or 0) + 1 end
local function timeCategory(appearances)
    local clock = type(debugprofilestop) == "function" and debugprofilestop
    local get = resolve("C_TransmogCollection.GetAllAppearanceSources")
    local has = resolve("C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance")
    if not clock or type(get) ~= "function" or type(has) ~= "function" then return nil end
    local started, count, calls = clock(), 0, 0
    local ok = pcall(function()
        for _, a in ipairs(appearances) do
            local ids = get(a.visualID)
            for _, sid in ipairs(ids or {}) do
                calls = calls + 1
                if has(sid) then count = count + 1; break end
            end
        end
    end)
    return { ms = clock() - started, accountHas = count, hasCalls = calls, ok = ok }
end
local function classCategory(id)
    local r = { id = id, info = read("C_TransmogCollection.GetCategoryInfo", id),
        collected = first(read("C_TransmogCollection.GetCategoryCollectedCount", id)),
        total = first(read("C_TransmogCollection.GetCategoryTotal", id)),
        filteredCollected = first(read("C_TransmogCollection.GetFilteredCategoryCollectedCount", id)),
        filteredTotal = first(read("C_TransmogCollection.GetFilteredCategoryTotal", id)),
        listed = 0, listedCollected = 0, usable = 0, hideVisual = 0, accountHas = 0, accountHasNotCollected = 0,
        collectedNotAccount = 0, noSources = 0, sub = {}, subAccountHas = {}, subListedCollected = {},
        diffRows = {}, oddRows = {} }
    local list = read("C_TransmogCollection.GetCategoryAppearances", id)
    r.listStatus = list.status
    local appearances = first(list)
    if type(appearances) ~= "table" then return r end
    for _, a in ipairs(appearances) do
        if type(a) == "table" and positive(a.visualID) then
            r.listed = r.listed + 1
            if a.isUsable == true then r.usable = r.usable + 1 end
            if a.isHideVisual == true then r.hideVisual = r.hideVisual + 1 end
            local ids = first(read("C_TransmogCollection.GetAllAppearanceSources", a.visualID))
            local hasAny, sub, info = false, "nosource", nil
            if type(ids) == "table" and #ids > 0 then
                sub, info = armorSubclass(ids[1])
                for _, sid in ipairs(ids) do
                    if first(read("C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance", sid)) == true then hasAny = true; break end
                end
            else
                r.noSources = r.noSources + 1
            end
            bump(r.sub, sub)
            if a.isCollected == true then r.listedCollected = r.listedCollected + 1; bump(r.subListedCollected, sub) end
            if hasAny then r.accountHas = r.accountHas + 1; bump(r.subAccountHas, sub) end
            local row = { visualID = a.visualID, sub = sub, isCollected = a.isCollected, isUsable = a.isUsable,
                hide = a.isHideVisual, itemID = type(info) == "table" and info.itemID or nil,
                name = type(info) == "table" and info.name or nil, sources = type(ids) == "table" and #ids or nil }
            if hasAny and a.isCollected ~= true then
                r.accountHasNotCollected = r.accountHasNotCollected + 1
                if #r.diffRows < 8 then r.diffRows[#r.diffRows + 1] = row end
            elseif a.isCollected == true and not hasAny then
                r.collectedNotAccount = r.collectedNotAccount + 1
                if #r.oddRows < 4 then r.oddRows[#r.oddRows + 1] = row end
            end
        end
    end
    r.timing = timeCategory(appearances)
    return r
end
local function startClassScan(only)
    if classScan then say("class_busy"); return end
    if not db then say("unavailable"); return end
    if not inWorld then say("not_ready"); return end
    if type(C_Timer) ~= "table" or type(C_Timer.After) ~= "function" then say("unavailable"); return end
    local ids = only and { only } or categoryIDs()
    classScan = { player = { classID = value(read("UnitClass", "player"), 3), level = first(read("UnitLevel", "player")) },
        classFilter = first(read("C_TransmogCollection.GetClassFilter")),
        setsClassFilter = first(read("C_TransmogSets.GetTransmogSetsClassFilter")),
        collectedShown = first(read("C_TransmogCollection.GetCollectedShown")),
        uncollectedShown = first(read("C_TransmogCollection.GetUncollectedShown")),
        defaultFilters = first(read("C_TransmogCollection.IsUsingDefaultFilters")),
        numSources = first(read("C_TransmogCollection.GetNumTransmogSources")),
        rows = {}, totalMs = 0, pending = ids, nextIndex = 1 }
    say("class_start", #ids)
    local function step()
        local scan = classScan
        if not scan then return end
        if not inWorld then classScan = nil; say("not_ready"); return end
        local id = scan.pending[scan.nextIndex]
        if not id then
            scan.pending, scan.nextIndex = nil, nil
            classScan = nil
            P.capture("class", scan)
            return
        end
        local ok, row = pcall(classCategory, id)
        if not ok then row = { id = id, error = safe(row) } end
        if row.timing and type(row.timing.ms) == "number" then scan.totalMs = scan.totalMs + row.timing.ms end
        scan.rows[#scan.rows + 1] = row
        scan.nextIndex = scan.nextIndex + 1
        C_Timer.After(0, step)
    end
    C_Timer.After(0, step)
end

------------------------------------------------------------------------------------------------------------------------
-- Watch list: timeline of appearance state for items the player just obtained
------------------------------------------------------------------------------------------------------------------------
local function sourceState(sourceID)
    local b = first(read("C_TransmogCollection.GetAppearanceInfoBySource", sourceID))
    local i = first(read("C_TransmogCollection.GetSourceInfo", sourceID))
    return { has = first(read("C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance", sourceID)),
        srcCollected = type(i) == "table" and i.isCollected or nil,
        appCollected = type(b) == "table" and b.appearanceIsCollected or nil,
        permanent = type(b) == "table" and b.sourceIsCollectedPermanent or nil,
        conditional = type(b) == "table" and b.sourceIsCollectedConditional or nil,
        playerCan = value(read("C_TransmogCollection.PlayerCanCollectSource", sourceID), 2) }
end
local function stateKey(s)
    return table.concat({ tostring(s.has), tostring(s.srcCollected), tostring(s.appCollected), tostring(s.permanent),
        tostring(s.conditional), tostring(s.bound), tostring(s.trade), tostring(s.refund), tostring(s.where) }, "|")
end
-- Locates the watched item in bags or equipment so binding and timers can be read.
local function locate(itemID)
    for slot = 1, 19 do
        local link = first(read("GetInventoryItemLink", "player", slot))
        if type(link) == "string" and tonumber(string.match(link, "item:(%d+)")) == itemID then return "inv", slot end
    end
    local numSlots = resolve("C_Container.GetContainerNumSlots") and "C_Container.GetContainerNumSlots" or "GetContainerNumSlots"
    local linkFn = resolve("C_Container.GetContainerItemLink") and "C_Container.GetContainerItemLink" or "GetContainerItemLink"
    for bag = 0, 4 do
        local slots = first(read(numSlots, bag))
        if counter(slots) then
            for slot = 1, slots do
                local link = first(read(linkFn, bag, slot))
                if type(link) == "string" and tonumber(string.match(link, "item:(%d+)")) == itemID then return "bag", bag, slot end
            end
        end
    end
end
local function timeline(entry, reason)
    local s = sourceState(entry.sourceID)
    local where, a, b = locate(entry.itemID)
    s.where = where and (where == "inv" and ("inv" .. a) or ("bag" .. a .. ":" .. b)) or "gone"
    if where then
        local tip = tooltipFacts(where, a, b)
        s.bound = tip.ITEM_SOULBOUND and "soulbound" or tip.ITEM_BIND_ON_EQUIP and "boe" or tip.ITEM_BIND_ON_PICKUP and "bop"
            or (tip.ITEM_ACCOUNTBOUND or tip.ITEM_BNETACCOUNTBOUND) and "account" or nil
        s.trade, s.refund = tip.BIND_TRADE_TIME_REMAINING, tip.REFUND_TIME_REMAINING
        s.tipHint = tip.TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN and "unknown" or tip.TRANSMOGRIFY_TOOLTIP_APPEARANCE_KNOWN and "known"
            or tip.TRANSMOGRIFY_TOOLTIP_ITEM_UNKNOWN_APPEARANCE_KNOWN and "itemUnknown" or nil
    end
    local key = stateKey(s)
    if key == entry.lastKey and reason ~= "entry" then return end
    entry.lastKey = key
    s.reason, s.clock, s.watchID = reason, now(), entry.id
    s.itemID, s.sourceID, s.name = entry.itemID, entry.sourceID, entry.name
    local log = session.timeline
    log[#log + 1] = s
    while #log > MAX_TIMELINE do table.remove(log, 1) end
end
local function watchLink(link, via)
    if not session or type(link) ~= "string" then return end
    local itemID = tonumber(string.match(link, "item:(%d+)"))
    if not positive(itemID) then return end
    local tm = read("C_TransmogCollection.GetItemInfo", link)
    local appearanceID, sourceID = value(tm, 1), value(tm, 2)
    local info = read("C_Item.GetItemInfo", link)
    if info.status == "missing" then info = read("GetItemInfo", link) end
    for _, e in ipairs(session.watch) do
        if e.sourceID == sourceID and e.itemID == itemID then timeline(e, via); return end
    end
    if not positive(sourceID) then
        session.noAppearance = session.noAppearance + 1
        return
    end
    if #session.watch >= MAX_WATCH then table.remove(session.watch, 1) end
    session.nextWatch = session.nextWatch + 1
    local entry = { id = session.nextWatch, itemID = itemID, sourceID = sourceID, appearanceID = appearanceID, via = via,
        link = link, name = value(info, 1), quality = value(info, 3), bindType = value(info, 14), clock = now() }
    session.watch[#session.watch + 1] = entry
    timeline(entry, "entry:" .. via)
    after(3, function() if session then timeline(entry, "+3s") end end)
    after(15, function() if session then timeline(entry, "+15s") end end)
end
local function refreshWatch(reason)
    if not session then return end
    for _, e in ipairs(session.watch) do timeline(e, reason) end
end

------------------------------------------------------------------------------------------------------------------------
-- Chat lines
------------------------------------------------------------------------------------------------------------------------
local chatPatterns
local function buildChatPatterns()
    chatPatterns = {}
    for _, key in ipairs({ "ERR_LEARN_TRANSMOG_S", "ERR_REVOKE_TRANSMOG_S", "ERR_LEARN_TRANSMOG_SET_S" }) do
        local p = formatPattern(_G[key])
        if p then chatPatterns[#chatPatterns + 1] = { key = key, pattern = p } end
    end
end
local function onSystemChat(message)
    if type(message) ~= "string" then return end
    if not chatPatterns then buildChatPatterns() end
    local plain = string.gsub(string.gsub(message, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
    for _, cp in ipairs(chatPatterns) do
        if string.find(message, cp.pattern) or string.find(plain, cp.pattern) then
            local link = string.match(message, "(|c.-|Hitem:.-|h.-|h|r)") or string.match(message, "(|Hitem:.-|h.-|h)")
            local tm = link and read("C_TransmogCollection.GetItemInfo", link)
            local sourceID = tm and value(tm, 2)
            local rec = { key = cp.key, clock = now(), link = link and string.sub(link, 1, 200), sourceID = sourceID,
                state = positive(sourceID) and sourceState(sourceID) or nil }
            session.chatTotal = session.chatTotal + 1
            if #session.chat < MAX_CHAT then session.chat[#session.chat + 1] = rec end
            if link then watchLink(link, "chat") end
            return
        end
    end
end
local function onLootChat(message, ...)
    if type(message) ~= "string" then return end
    -- Only lines about the player: LOOT_ITEM_SELF* / PUSHED / CREATED share "You" prefixes; the player name
    -- argument is compared when present.
    local who = select(1, ...)
    if type(who) ~= "string" or who == "" then who = select(4, ...) end
    local me = first(read("UnitName", "player"))
    if type(who) == "string" and who ~= "" and type(me) == "string" and who ~= me and not string.find(who, me, 1, true) then
        session.lootOthers = session.lootOthers + 1
        return
    end
    for link in string.gmatch(message, "|Hitem:.-|h.-|h") do
        local inst = read("C_Item.GetItemInfoInstant", link)
        if inst.status == "missing" then inst = read("GetItemInfoInstant", link) end
        local classID = value(inst, 6)
        if classID == 2 or classID == 4 then watchLink(link, "loot") end
    end
end

------------------------------------------------------------------------------------------------------------------------
-- Quest rewards (Mists: only the chosen reward should unlock)
------------------------------------------------------------------------------------------------------------------------
local QUEST_API = { "GetQuestID", "GetNumQuestChoices", "GetNumQuestRewards", "GetQuestItemInfo", "GetQuestItemLink",
    "GetQuestReward", "hooksecurefunc", "C_Timer.After" }
local function collectQuest()
    local q = { questID = read("GetQuestID"), title = read("GetTitleText"), choices = read("GetNumQuestChoices"),
        rewards = read("GetNumQuestRewards"), money = read("GetRewardMoney"), choiceRows = {}, rewardRows = {}, api = {} }
    for _, name in ipairs(QUEST_API) do q.api[name] = type(resolve(name)) end
    for _, kind in ipairs({ "choice", "reward" }) do
        local n = first(kind == "choice" and q.choices or q.rewards)
        local target = kind == "choice" and q.choiceRows or q.rewardRows
        if counter(n) then
            for i = 1, math.min(n, 10) do
                local link = first(read("GetQuestItemLink", kind, i))
                local r = type(link) == "string" and itemRow(link) or { ref = "<no-link>" }
                r.index, r.questItemInfo = i, read("GetQuestItemInfo", kind, i)
                target[#target + 1] = r
            end
        end
    end
    return q
end
local function field(t, key) if type(t) == "table" then return t[key] end end
local function pendingFrom(sampleID, q)
    local p = { sampleID = sampleID, questID = first(q.questID), title = first(q.title), clock = now(), rows = {} }
    for _, group in ipairs({ { "choice", q.choiceRows }, { "reward", q.rewardRows } }) do
        for _, r in ipairs(group[2]) do
            local src = r.source
            local b = src and first(src.bySource)
            local pc = src and src.playerCan
            p.rows[#p.rows + 1] = { kind = group[1], index = r.index, itemID = first(r.instant), name = value(r.info, 1),
                appearanceID = value(r.tmog, 1), sourceID = value(r.tmog, 2), usable = value(r.questItemInfo, 5),
                armor = value(r.instant, 6) == 4 and value(r.instant, 7) or nil,
                hadSource = src and first(src.has), hadAppearance = field(b, "appearanceIsCollected"),
                playerCan = pc and value(pc, 2) }
        end
    end
    return p
end
local function addedSince(sourceID, clock)
    for _, a in ipairs(session.added) do
        if a.sourceID == sourceID and type(a.clock) == "number" and (type(clock) ~= "number" or a.clock >= clock - 0.5) then
            return a.event
        end
    end
end
local function collectVerify()
    local p = session.pendingQuest
    if not p or not p.turnedIn then return nil end
    local t = p.turnedIn
    local v = { questID = p.questID, title = p.title, sampleID = p.sampleID, turnedInQuestID = t.questID,
        chosen = t.chosen, fallbackChoice = t.fallbackChoice, turnInClock = t.clock, rows = {},
        unchosenEligible = 0, unchosenUnlocked = 0, chosenUnlocked = 0 }
    local chosen = positive(t.chosen) and t.chosen or (positive(t.fallbackChoice) and t.fallbackChoice) or nil
    v.chosenUsed = chosen
    for _, row in ipairs(p.rows) do
        local r = { kind = row.kind, index = row.index, itemID = row.itemID, name = row.name, sourceID = row.sourceID,
            appearanceID = row.appearanceID, usable = row.usable, playerCan = row.playerCan, armor = row.armor,
            hadSource = row.hadSource, hadAppearance = row.hadAppearance,
            isChosen = row.kind == "choice" and chosen ~= nil and row.index == chosen or nil }
        if positive(row.sourceID) then
            local st = sourceState(row.sourceID)
            r.hasNow, r.appearanceNow, r.permanent, r.conditional = st.has, st.appCollected, st.permanent, st.conditional
            r.addedEvent = addedSince(row.sourceID, p.clock)
            if row.hadSource == true then r.verdict = "already-had"
            elseif r.hasNow == true or r.addedEvent then r.verdict = "unlocked"
            elseif r.hasNow == false then r.verdict = "not-unlocked"
            else r.verdict = "unknown" end
            if row.kind == "choice" and row.hadSource ~= true then
                if r.isChosen then
                    if r.verdict == "unlocked" then v.chosenUnlocked = v.chosenUnlocked + 1 end
                else
                    v.unchosenEligible = v.unchosenEligible + 1
                    if r.verdict == "unlocked" then v.unchosenUnlocked = v.unchosenUnlocked + 1 end
                end
            end
        else
            r.verdict = "no-appearance"
        end
        v.rows[#v.rows + 1] = r
    end
    return v
end

------------------------------------------------------------------------------------------------------------------------
-- Samples
------------------------------------------------------------------------------------------------------------------------
local function base(kind)
    return { probeVersion = VERSION, kind = kind, capturedAt = read("GetServerTime"), monotonicTime = read("GetTime"),
        build = read("GetBuildInfo"), locale = read("GetLocale"), projectID = safe(WOW_PROJECT_ID),
        mistsID = safe(WOW_PROJECT_MISTS_CLASSIC), guid = read("UnitGUID", "player"), name = read("UnitFullName", "player"),
        level = read("UnitLevel", "player"), class = read("UnitClass", "player"), sessionID = session.id,
        observationsOnly = true,
        location = { map = read("C_Map.GetBestMapForUnit", "player"), instance = read("GetInstanceInfo"),
            zone = read("GetRealZoneText") },
        numSources = read("C_TransmogCollection.GetNumTransmogSources"), hasAny = read("C_TransmogCollection.HasAnyAppearance"),
        latest = read("C_TransmogCollection.GetLatestAppearance"),
        added = safe(session.added), addedTotal = session.addedTotal, eventCounts = safe(session.counts),
        events = safe(session.events), registration = safe(P.registration),
        chat = safe(session.chat), chatTotal = session.chatTotal, watch = safe(session.watch),
        timeline = safe(session.timeline), noAppearance = session.noAppearance, lootOthers = session.lootOthers }
end
local function capture(kind, arg)
    if not db then say("unavailable"); return end
    if not inWorld then say("not_ready"); return end
    local s, rows = base(kind), 0
    if kind == "api" then
        s.api = collectApi(); rows = #s.api.missingRequired
    elseif kind == "scan" then
        s.api = collectApi(); s.display, s.categories, s.sets = collectDisplay(), collectCategories(), collectSets()
        rows = #s.categories
    elseif kind == "item" then
        s.items = { itemRow(arg) }; s.items[1].tip = tooltipFacts("link", arg); rows = 1
    elseif kind == "cat" then
        s.category = collectCategory(arg); rows = s.category.total
    elseif kind == "bags" then
        s.items, s.bagItemsSeen = collectBags(); rows = #s.items
    elseif kind == "quest" or kind == "quest-auto" then
        s.quest = collectQuest(); rows = #s.quest.choiceRows + #s.quest.rewardRows
    elseif kind == "class" then
        s.classScan = arg; rows = #arg.rows
    elseif kind == "verify" then
        s.verify = collectVerify()
        if not s.verify then say("no_pending"); return end
        rows = #s.verify.rows
    elseif kind == "watch" then
        rows = #session.timeline
    end
    db.nextSample = db.nextSample + 1; s.id = db.nextSample
    if s.quest then session.pendingQuest, session.chosen = pendingFrom(s.id, s.quest), nil end
    db.samples[#db.samples + 1] = s
    while #db.samples > MAX_SAMPLES do table.remove(db.samples, 1) end
    say("sampled", s.id, kind, rows)
    return s
end

------------------------------------------------------------------------------------------------------------------------
-- Report
------------------------------------------------------------------------------------------------------------------------
local function str(v) if type(v) == "table" then return "<table>" end return tostring(v) end
local function line(out, ...) local p = {} for i = 1, select("#", ...) do p[i] = str((select(i, ...))) end out[#out + 1] = table.concat(p, " ") end
local function sorted(map)
    local parts = {}
    for k, v in pairs(map or {}) do parts[#parts + 1] = tostring(k) .. "=" .. str(v) end
    table.sort(parts)
    return table.concat(parts, " ")
end
local function sourceLine(out, prefix, src)
    local i = first(src.info)
    local b = first(src.bySource)
    line(out, prefix, "source", src.sourceID, "item", type(i) == "table" and i.itemID, type(i) == "table" and i.name,
        "q", type(i) == "table" and i.quality, "type", type(i) == "table" and i.sourceType, "cat", type(i) == "table" and i.categoryID,
        "srcCollected", type(i) == "table" and i.isCollected, "has", first(src.has), "known", first(src.known),
        "playerCan", value(src.playerCan, 1), value(src.playerCan, 2), "accountCan", value(src.accountCan, 1), value(src.accountCan, 2))
    if type(b) == "table" then
        line(out, prefix, "  appearance", b.appearanceID, "appCollected", b.appearanceIsCollected, "srcCollected", b.sourceIsCollected,
            "permanent", b.sourceIsCollectedPermanent, "conditional", b.sourceIsCollectedConditional, "usable", b.appearanceIsUsable,
            "numSources", b.appearanceNumSources, "anyValid", b.isAnySourceValidForPlayer)
    else
        line(out, prefix, "  bySource", src.bySource and src.bySource.status)
    end
    local drops, sets = first(src.drops), first(src.sets)
    line(out, prefix, "  drops", type(drops) == "table" and #drops or src.drops and src.drops.status,
        "holiday", first(src.holiday), "sets", type(sets) == "table" and table.concat(sets, ",") or src.sets and src.sets.status,
        "useError", type(i) == "table" and i.useError, type(i) == "table" and i.useErrorType)
    if type(drops) == "table" then
        for _, d in ipairs(drops) do
            if type(d) == "table" then line(out, prefix, "    drop", d.instance, d.instanceType, d.encounter) end
        end
    end
end
local function tipLine(out, prefix, tip)
    if type(tip) ~= "table" then return end
    line(out, prefix, "tip", tip.via, "lines", tip.lineCount, "bound", tip.ITEM_SOULBOUND and "soulbound" or tip.ITEM_BIND_ON_EQUIP and "boe"
        or tip.ITEM_BIND_ON_PICKUP and "bop" or nil, "trade", tip.BIND_TRADE_TIME_REMAINING, "refund", tip.REFUND_TIME_REMAINING,
        "hint", tip.TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN or tip.TRANSMOGRIFY_TOOLTIP_APPEARANCE_KNOWN
        or tip.TRANSMOGRIFY_TOOLTIP_ITEM_UNKNOWN_APPEARANCE_KNOWN)
end
local function itemLines(out, r)
    line(out, "item", r.ref, "name", value(r.info, 1), "q", value(r.info, 3), "ilvl", value(r.info, 4), "req", value(r.info, 5),
        "equip", value(r.instant, 4), "class", value(r.instant, 6), value(r.instant, 7), "bind", value(r.info, 14),
        "sell", value(r.info, 11), "load", r.requestedLoad)
    line(out, "  tmog", "appearance", value(r.tmog, 1), "source", value(r.tmog, 2), r.tmog and r.tmog.status,
        "has", first(r.has), "hasByInfo", first(r.hasByInfo), "learnSet", first(r.learnSet))
    if r.purchase then line(out, "  purchase", r.purchase.status, "refundSec", value(r.purchase, 3), "money", value(r.purchase, 1)) end
    tipLine(out, " ", r.tip)
    if r.source then sourceLine(out, " ", r.source) end
    for _, o in ipairs(r.others or {}) do
        local i = first(o.info)
        line(out, "  other", o.sourceID, "item", type(i) == "table" and i.itemID, type(i) == "table" and i.name,
            "type", type(i) == "table" and i.sourceType, "collected", type(i) == "table" and i.isCollected, "has", first(o.has))
    end
    if r.othersTruncated then line(out, "  others truncated") end
end
local function apiLines(out, a)
    line(out, "api", "missingRequired", #a.missingRequired, table.concat(a.missingRequired, ","))
    line(out, "  required", sorted(a.required))
    local missing, present = {}, 0
    for k, v in pairs(a.optional) do if v == "function" then present = present + 1 else missing[#missing + 1] = k end end
    table.sort(missing)
    line(out, "  optionalPresent", present, "missing", table.concat(missing, ","))
    for _, ns in ipairs(API_NAMESPACES) do
        local names = a.namespaces[ns]
        line(out, "  ns", ns, type(names) == "table" and (#names .. ": " .. table.concat(names, ",")) or names)
    end
    line(out, "  events", sorted(a.events))
    for name, e in pairs(a.enums) do line(out, "  enum", name, type(e) == "table" and sorted(e) or e) end
    for name, g in pairs(a.globals) do line(out, "  global", name, g) end
end
local function reportText()
    if not db or #db.samples == 0 then return nil end
    local s, out = db.samples[#db.samples], {}
    line(out, "YiboTransmogMistsProbe", VERSION, "sample", s.id, s.kind, "session", s.sessionID)
    line(out, "build", value(s.build, 1), value(s.build, 2), value(s.build, 4), "project", s.projectID, s.mistsID, "locale", first(s.locale))
    line(out, "player", value(s.name, 1), "level", first(s.level), "class", value(s.class, 2))
    line(out, "map", first(s.location.map), "zone", first(s.location.zone), "instance", value(s.location.instance, 1),
        value(s.location.instance, 2), value(s.location.instance, 8))
    line(out, "collection", "numSources", first(s.numSources), s.numSources and s.numSources.status, "hasAny", first(s.hasAny),
        "latest", value(s.latest, 1), value(s.latest, 2))
    if s.api then apiLines(out, s.api) end
    if s.display then
        local d = s.display
        line(out, "display", "transmogEnabled", first(d.transmogEnabled), d.transmogEnabled.status, "atNPC", first(d.atNPC))
        line(out, "  filters", "collected", first(d.collectedShown), "uncollected", first(d.uncollectedShown),
            "default", first(d.defaultFilters), "class", first(d.classFilter))
        line(out, "  illusions", d.illusions.status, d.illusions.count)
    end
    for _, c in ipairs(s.categories or {}) do
        line(out, "cat", c.id, value(c.info, 1), "weapon", value(c.info, 2), "collected", first(c.collected), "total", first(c.total),
            "filtered", first(c.filteredCollected), "/", first(c.filteredTotal))
    end
    if s.sets then
        local t = s.sets
        line(out, "sets", "status", t.all.status, "count", t.count, "collected", t.collected, "variants", t.variants,
            "hiddenUntilCollected", t.hidden, "validForChar", t.valid, "limited", t.limited,
            "base", value(t.base, 1), value(t.base, 2), t.base.status, "fullBase", value(t.fullBase, 1), value(t.fullBase, 2), t.fullBase.status,
            "validBase", value(t.validBase, 1), value(t.validBase, 2))
        line(out, "  byExpansion", sorted(t.byExpansion))
        for _, r in ipairs(t.rows) do
            line(out, "  set", r.setID, r.name, "label", r.label, "base", r.baseSetID, "exp", r.expansionID, "patch", r.patchID,
                "class", r.classMask, "collected", r.collected, "valid", r.validForCharacter, "hidden", r.hiddenUntilCollected)
        end
    end
    if s.category then
        local c = s.category
        line(out, "category", c.id, value(c.info, 1), c.status, "appearances", c.total, "collected", c.collected, "usable", c.usable,
            "hiddenVisual", c.hidden, "scanned", c.scanned, "truncated", c.scanTruncated)
        line(out, "  firstRaw", type(c.firstRaw) == "table" and sorted(c.firstRaw) or c.firstRaw)
        line(out, "  sources", c.sourceCollected, "/", c.sourceTotal, "byType", sorted(c.sourceTypes))
        for _, group in ipairs({ { "have", c.collectedRows }, { "miss", c.missingRows } }) do
            for _, r in ipairs(group[2]) do
                line(out, "  " .. group[1], r.visualID, "usable", r.isUsable, "display", r.canDisplayOnPlayer, "minIlvl", r.minIlvl,
                    "holiday", r.hasRequiredHoliday, "sources", r.sourceCount)
                for _, src in ipairs(r.sources) do
                    line(out, "    src", src.sourceID, "item", src.itemID, src.name, "q", src.quality, "type", src.sourceType,
                        "collected", src.isCollected, "playerCan", src.playerCanCollect, "valid", src.isValidSourceForPlayer, "err", src.useError)
                end
            end
        end
    end
    if s.classScan then
        local c = s.classScan
        line(out, "class", "player", c.player.classID, "level", c.player.level, "classFilter", c.classFilter,
            "setsClassFilter", c.setsClassFilter, "shown", c.collectedShown, c.uncollectedShown, "default", c.defaultFilters,
            "numSources", c.numSources, "accountAlgoMs", string.format("%.1f", c.totalMs or 0))
        for _, r in ipairs(c.rows) do
            if r.error then line(out, "  ccat", r.id, "error", r.error)
            else
                local t = r.timing or {}
                line(out, "  ccat", r.id, value(r.info, 1), "native", r.collected, "/", r.total, "filtered", r.filteredCollected, "/",
                    r.filteredTotal, "list", r.listed, r.listStatus, "listCollected", r.listedCollected, "usable", r.usable,
                    "hide", r.hideVisual, "account", r.accountHas, "acctNotList", r.accountHasNotCollected,
                    "listNotAcct", r.collectedNotAccount, "noSrc", r.noSources,
                    "ms", type(t.ms) == "number" and string.format("%.1f", t.ms) or nil, "calls", t.hasCalls)
                line(out, "    sub", sorted(r.sub))
                line(out, "    subAccount", sorted(r.subAccountHas), "| subList", sorted(r.subListedCollected))
                for _, d in ipairs(r.diffRows) do
                    line(out, "    acctOnly", d.visualID, d.sub, "item", d.itemID, d.name, "usable", d.isUsable, "sources", d.sources)
                end
                for _, d in ipairs(r.oddRows) do
                    line(out, "    listOnly", d.visualID, d.sub, "item", d.itemID, d.name, "hide", d.hide, "sources", d.sources)
                end
            end
        end
    end
    if s.quest then
        local q = s.quest
        line(out, "quest", first(q.questID), first(q.title), "choices", first(q.choices), "rewards", first(q.rewards), "money", first(q.money))
        line(out, "questApi", sorted(q.api))
        for _, group in ipairs({ { "choice", q.choiceRows }, { "reward", q.rewardRows } }) do
            for _, r in ipairs(group[2]) do
                line(out, group[1], r.index, "usable", value(r.questItemInfo, 5))
                if r.info then itemLines(out, r) end
            end
        end
    end
    if s.verify then
        local v = s.verify
        line(out, "verify", "quest", v.questID, v.title, "turnedIn", v.turnedInQuestID, "fromSample", v.sampleID,
            "chosen", v.chosen, "fallback", v.fallbackChoice, "used", v.chosenUsed)
        line(out, "verify", "unchosenUnlocked", v.unchosenUnlocked, "/", v.unchosenEligible, "chosenUnlocked", v.chosenUnlocked)
        for _, r in ipairs(v.rows) do
            line(out, "  " .. r.kind, r.index, r.name, "item", r.itemID, "armor", r.armor, "source", r.sourceID, "chosen", r.isChosen,
                "usable", r.usable, "playerCan", r.playerCan, "before", r.hadSource, r.hadAppearance,
                "now", r.hasNow, r.appearanceNow, "perm", r.permanent, "cond", r.conditional, "event", r.addedEvent, "=>", r.verdict)
        end
    end
    if s.items and not s.quest then
        if s.bagItemsSeen then line(out, "bags", "itemsSeen", s.bagItemsSeen, "equippable", #s.items) end
        for _, r in ipairs(s.items) do
            if r.bag then line(out, "bagSlot", r.bag, r.slot, "quality", r.quality, "bound", r.isBound) end
            itemLines(out, r)
        end
    end
    -- Always-on evidence: watched items, timeline, chat vs events.
    local watch = type(s.watch) == "table" and s.watch or {}
    line(out, "watch", "items", #watch, "noAppearanceLoot", s.noAppearance, "lootOthersIgnored", s.lootOthers)
    for _, w in ipairs(watch) do
        line(out, "  w" .. tostring(w.id), w.via, "item", w.itemID, w.name, "q", w.quality, "bindType", w.bindType, "source", w.sourceID,
            "appearance", w.appearanceID)
    end
    local tl = type(s.timeline) == "table" and s.timeline or {}
    line(out, "timeline", #tl)
    for _, t in ipairs(tl) do
        line(out, "  t", string.format("%.1f", tonumber(t.clock) or 0), "w" .. tostring(t.watchID), t.reason, "has", t.has,
            "src", t.srcCollected, "app", t.appCollected, "perm", t.permanent, "cond", t.conditional, "playerCan", t.playerCan,
            "where", t.where, "bound", t.bound, "trade", t.trade, "refund", t.refund, "hint", t.tipHint)
    end
    line(out, "chat", "matched", s.chatTotal)
    for _, c in ipairs(type(s.chat) == "table" and s.chat or {}) do
        local st = type(c.state) == "table" and c.state or {}
        line(out, "  chat", c.key, string.format("%.1f", tonumber(c.clock) or 0), "source", c.sourceID, "has", st.has,
            "perm", st.permanent, "cond", st.conditional, c.link)
    end
    line(out, "added", "sessionTotal", s.addedTotal)
    for _, a in ipairs(type(s.added) == "table" and s.added or {}) do
        line(out, "  added", a.event, string.format("%.1f", tonumber(a.clock) or 0), a.sourceID, "item", a.itemID, a.name,
            "type", a.sourceType, "perm", a.permanent, "cond", a.conditional)
    end
    line(out, "events", sorted(s.eventCounts))
    line(out, "registration", sorted(s.registration))
    return table.concat(out, "\n")
end
local function report()
    local content = reportText()
    if not content then say("no_sample"); return end
    if not reportWindow then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(760, 520); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.04, 0.04, 0.04, 0.98)
        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -14); title:SetText(P.text.title)
        local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        close:SetSize(90, 24); close:SetPoint("BOTTOM", 0, 10); close:SetText(P.text.close)
        close:SetScript("OnClick", function() f:Hide() end)
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 16, -40); scroll:SetPoint("BOTTOMRIGHT", -34, 44)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(690); edit:SetMaxLetters(0); edit:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(edit); f.edit = edit; reportWindow = f
    end
    reportWindow:Show(); reportWindow.edit:SetText(content); reportWindow.edit:SetFocus(); reportWindow.edit:HighlightText()
end

------------------------------------------------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------------------------------------------------
local ADDED_EVENTS = { TRANSMOG_COLLECTION_SOURCE_ADDED = true, TRANSMOG_COLLECTION_SOURCE_REMOVED = true,
    TRANSMOG_COSMETIC_COLLECTION_SOURCE_ADDED = true }
local frame = CreateFrame("Frame")
P.registration = {}
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
    "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_COLLECTION_SOURCE_REMOVED", "TRANSMOG_COSMETIC_COLLECTION_SOURCE_ADDED",
    "TRANSMOG_COLLECTION_UPDATED", "TRANSMOG_COLLECTION_ITEM_UPDATE", "TRANSMOG_SOURCE_COLLECTABILITY_UPDATE",
    "TRANSMOGRIFY_OPEN", "TRANSMOGRIFY_CLOSE", "QUEST_DETAIL", "QUEST_COMPLETE", "QUEST_TURNED_IN",
    "LOOT_OPENED", "LOOT_CLOSED", "CHAT_MSG_LOOT", "CHAT_MSG_SYSTEM", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "TRADE_CLOSED", "TRADE_ACCEPT_UPDATE", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP" }) do
    local ok, err = pcall(frame.RegisterEvent, frame, event)
    P.registration[event] = ok and "registered" or safe(err)
end
local bagPending = false
frame:SetScript("OnEvent", function(_, event, ...)
    local arg = ...
    if event == "ADDON_LOADED" and arg == addonName then
        if session then return end
        if not isMists() then say("unavailable"); return end
        local existing = YiboTransmogMistsProbeDB
        if not validStore(existing) then say("unavailable"); return end
        YiboTransmogMistsProbeDB = existing or { schema = 1, nextSample = 0, sessions = 0, samples = {} }
        db = YiboTransmogMistsProbeDB; db.sessions = db.sessions + 1
        session = { id = db.sessions, events = {}, counts = {}, added = {}, addedTotal = 0, watch = {}, nextWatch = 0,
            timeline = {}, chat = {}, chatTotal = 0, noAppearance = 0, lootOthers = 0 }
        say("ready")
        local missing = {}
        for _, path in ipairs(API_REQUIRED) do if type(resolve(path)) ~= "function" then missing[#missing + 1] = path end end
        if #missing > 0 then say("missing_core", table.concat(missing, ", ")) end
    end
    if not session or (event == "ADDON_LOADED" and arg ~= addonName) then return end
    if event == "PLAYER_ENTERING_WORLD" then inWorld = true end
    if event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        inWorld = false
        -- Keep the session evidence (watch timeline, chat, events) even if the user never ran a command.
        if event == "PLAYER_LOGOUT" and db and (#session.timeline > 0 or session.addedTotal > 0 or session.chatTotal > 0) then
            local s = base("logout"); db.nextSample = db.nextSample + 1; s.id = db.nextSample
            db.samples[#db.samples + 1] = s
            while #db.samples > MAX_SAMPLES do table.remove(db.samples, 1) end
        end
    end
    session.counts[event] = (session.counts[event] or 0) + 1
    if ADDED_EVENTS[event] then
        session.addedTotal = session.addedTotal + 1
        if #session.added < MAX_ADDED then
            local info = positive(arg) and first(read("C_TransmogCollection.GetSourceInfo", arg))
            local st = positive(arg) and sourceState(arg) or {}
            session.added[#session.added + 1] = { event = event, sourceID = safe(arg), clock = now(),
                itemID = type(info) == "table" and info.itemID or nil, name = type(info) == "table" and info.name or nil,
                sourceType = type(info) == "table" and info.sourceType or nil, permanent = st.permanent, conditional = st.conditional }
        end
        refreshWatch(event == "TRANSMOG_COLLECTION_SOURCE_REMOVED" and "removed" or "added")
        return
    end
    if event == "CHAT_MSG_SYSTEM" then onSystemChat(arg); return end
    if event == "CHAT_MSG_LOOT" then onLootChat(...) end
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        local slot = arg
        local link = positive(slot) and first(read("GetInventoryItemLink", "player", slot))
        if type(link) == "string" then watchLink(link, "equip") end
        refreshWatch("equip")
    end
    if event == "BAG_UPDATE_DELAYED" and not bagPending then
        bagPending = true
        after(1, function() bagPending = false; refreshWatch("bags") end)
        return
    end
    if event == "MERCHANT_CLOSED" or event == "TRADE_CLOSED" then
        after(2, function() refreshWatch(event == "MERCHANT_CLOSED" and "merchantClosed" or "tradeClosed") end)
    end
    if (event == "CHAT_MSG_LOOT" or event == "TRANSMOG_COLLECTION_UPDATED") and session.counts[event] > 16 then return end
    session.events[#session.events + 1] = { event = event, clock = now(), args = safe(pack(...)) }
    while #session.events > MAX_EVENTS do table.remove(session.events, 1) end
    if event == "QUEST_COMPLETE" and inWorld and db then
        local items = (tonumber(first(read("GetNumQuestChoices"))) or 0) + (tonumber(first(read("GetNumQuestRewards"))) or 0)
        if items > 0 then capture("quest-auto") end
    end
    local p = session.pendingQuest
    if event == "QUEST_TURNED_IN" and p and not p.turnedIn and (not positive(p.questID) or p.questID == arg) then
        p.turnedIn = { questID = safe(arg), clock = now(), chosen = session.chosen and session.chosen.choice,
            fallbackChoice = QuestInfoFrame and safe(QuestInfoFrame.itemChoice) or nil }
        after(3, function() if inWorld then capture("verify") end end)
    end
end)
-- Post-hook only records the chosen index; the original GetQuestReward runs unchanged.
if type(hooksecurefunc) == "function" and type(GetQuestReward) == "function" then
    P.registration.GetQuestRewardHook = select(1, pcall(hooksecurefunc, "GetQuestReward", function(choice)
        if session then session.chosen = { choice = safe(choice), clock = now() } end
    end)) and "hooked" or "failed"
else
    P.registration.GetQuestRewardHook = "unavailable"
end
SLASH_YIBOTRANSMOGMISTSPROBE1 = "/ytmm"
SlashCmdList.YIBOTRANSMOGMISTSPROBE = function(message)
    local command, argument = string.match(message or "", "^%s*(%S*)%s*(.-)%s*$")
    command = string.lower(command or "")
    if command == "report" then
        local ok, err = pcall(report); if not ok then say("report_error", tostring(err)) end
    elseif command == "api" or command == "scan" or command == "bags" or command == "verify" or command == "watch" then
        capture(command)
    elseif command == "quest" then
        if not (QuestFrame and QuestFrame:IsShown()) then say("no_quest"); return end
        capture("quest")
    elseif command == "item" then
        local id = tonumber(argument)
        local link = string.match(argument or "", "|H(item:[^|]+)|h")
        if positive(id) then capture("item", id)
        elseif link then capture("item", argument)
        else say("invalid") end
    elseif command == "cat" then
        local id = tonumber(argument)
        if not positive(id) then say("invalid"); return end
        capture("cat", id)
    elseif command == "class" then
        local id = tonumber(argument)
        if argument ~= "" and not positive(id) then say("invalid"); return end
        startClassScan(id)
    else say("help") end
end
P.capture, P.reportText = capture, reportText
