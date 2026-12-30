local _, Addon = ...

-- Native collection queries shared by Mists and Forever. Every C_TransmogCollection / C_Item / player
-- query of the addon lives here; Common modules only consume the stable
-- structures below. An unreadable value is returned as nil plus a reason
-- ("missing" API, "error", "secret", "invalid", "pending" item data); callers
-- turn that into the unknown state, never into zero or uncollected.
local Collection = {}
Addon.Collection = Collection

-- Functions the data layer needs. Probe() checks them once at startup; a
-- missing required one stops the data layer (status "unavailable").
local REQUIRED = {
    "C_TransmogCollection.GetCategoryAppearances",
    "C_TransmogCollection.GetAllAppearanceSources",
    "C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance",
    "C_TransmogCollection.GetSourceInfo",
    "C_TransmogCollection.GetItemInfo",
    "C_Item.GetItemInfoInstant",
}
local OPTIONAL = {
    "C_TransmogCollection.GetAppearanceInfoBySource",
    "C_TransmogCollection.GetAppearanceSourceDrops",
    "C_Item.GetItemInfo",
    "C_Item.RequestLoadItemDataByID",
    "C_Item.IsItemDataCachedByID",
    "GetBuildInfo",
    "debugprofilestop",
}

local function Resolve(path)
    local value = _G
    for segment in string.gmatch(path, "[^.]+") do
        if type(value) ~= "table" then return nil end
        value = value[segment]
    end
    return value
end

local function Secret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function Positive(value)
    return not Secret(value) and type(value) == "number" and value > 0 and value < 2147483648 and value % 1 == 0
end

local function Flag(value)
    if Secret(value) then return nil end
    if value == true then return true elseif value == false then return false end
    return nil
end

-- pcall wrapper: returns ok, ...results. Missing function → false, "missing".
local function Call(fn, ...)
    if type(fn) ~= "function" then return false, "missing" end
    return pcall(fn, ...)
end

function Collection:Probe()
    local missing, optional = {}, {}
    for _, path in ipairs(REQUIRED) do
        if type(Resolve(path)) ~= "function" then missing[#missing + 1] = path end
    end
    for _, path in ipairs(OPTIONAL) do optional[path] = type(Resolve(path)) == "function" end
    local sourceFlags = "C_TransmogCollection.GetAppearanceInfoBySource"
    if Addon.Target.explicitSourceState and not optional[sourceFlags] then
        missing[#missing + 1] = sourceFlags
    end
    self.chatPatterns, self.chatPatternSource = nil, nil
    self.available = #missing == 0
    self.missing, self.optional = missing, optional
    return self.available, missing
end

function Collection:IsAvailable() return self.available == true end
function Collection:HasOptional(path) return self.optional and self.optional[path] == true or false end

-- Clock in milliseconds; nil when the client offers none.
function Collection:Clock()
    if type(debugprofilestop) == "function" then
        local ok, value = pcall(debugprofilestop)
        if ok and type(value) == "number" then return value end
    end
    return nil
end

-- Server time stamp (integer seconds) or nil when unreadable.
function Collection:Now()
    local ok, value = Call(GetServerTime)
    if ok and not Secret(value) and type(value) == "number" and value >= 0 and value % 1 == 0 then return value end
    return nil
end

-- Local calendar helpers for Stats (WoW exposes Lua's os.date / os.time as
-- the globals date / time). Both return nil when unavailable.
function Collection:DateTable(stamp)
    local ok, value = Call(date, "*t", stamp)
    if ok and type(value) == "table" then return value end
    return nil
end

function Collection:MakeTime(fields)
    local ok, value = Call(time, fields)
    if ok and type(value) == "number" then return value end
    return nil
end

-- Build identifier string ("1.60.1.71346") or nil.
function Collection:GetBuild()
    local ok, version, build = Call(GetBuildInfo)
    if not ok or Secret(version) or Secret(build) then return nil end
    if type(version) == "string" and build ~= nil then return version .. "." .. tostring(build) end
    return nil
end

-- Category IDs from Enum.TransmogCollectionType (positive values), falling
-- back to the static catalog. Sorted ascending.
function Collection:GetCategoryIDs()
    local ids, seen = {}, {}
    local enum = type(Enum) == "table" and Enum.TransmogCollectionType
    if type(enum) == "table" then
        for _, id in pairs(enum) do
            if Positive(id) and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
        end
    end
    if #ids == 0 then ids = Addon.Catalog:GetDefaultCategoryIDs() end
    table.sort(ids)
    return ids
end

-- Full (class-independent, T6) appearance list of a category:
-- { { visualID, isCollected, isUsable, isHideVisual }, ... } or nil, reason.
-- isCollected / isUsable describe the CURRENT character only.
function Collection:GetCategoryAppearances(categoryID)
    local ok, list = Call(C_TransmogCollection and C_TransmogCollection.GetCategoryAppearances, categoryID)
    if not ok then return nil, list == "missing" and "missing" or "error" end
    if Secret(list) or type(list) ~= "table" then return nil, "invalid" end
    local rows = {}
    for _, entry in ipairs(list) do
        if type(entry) == "table" and Positive(entry.visualID) then
            rows[#rows + 1] = { visualID = entry.visualID, isCollected = Flag(entry.isCollected),
                isUsable = Flag(entry.isUsable), isHideVisual = Flag(entry.isHideVisual) == true }
        end
    end
    return rows
end

-- Source IDs of an appearance, or nil, reason.
function Collection:GetAppearanceSourceIDs(visualID)
    local ok, list = Call(C_TransmogCollection and C_TransmogCollection.GetAllAppearanceSources, visualID)
    if not ok then return nil, list == "missing" and "missing" or "error" end
    if Secret(list) or type(list) ~= "table" then return nil, "invalid" end
    -- Neither # nor ipairs alone detects a hole before a valid tail.
    local count = 0
    for key, id in pairs(list) do
        if not Positive(key) or not Positive(id) then return nil, "partial" end
        count = count + 1
    end
    if count == 0 then return nil, "empty" end
    if count == 1 and list[1] then return list end
    local ids, seen = {}, {}
    for index = 1, count do
        local id = list[index]
        if not id then return nil, "partial" end
        if not seen[id] then
            ids[#ids + 1], seen[id] = id, true
        end
    end
    return ids
end

-- Raw account-level ownership of one source (true/false) or nil, reason.
-- PlayerHasTransmogItemModifiedAppearance is account-wide in the tested target builds.
function Collection:HasSource(sourceID)
    local ok, value = Call(C_TransmogCollection and C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance, sourceID)
    if not ok then return nil, value == "missing" and "missing" or "error" end
    local flag = Flag(value)
    if flag == nil then return nil, Secret(value) and "secret" or "invalid" end
    return flag
end

-- Fast binding for the index hot loop: returns a function(sourceID) → true |
-- false | nil that skips the reason strings. nil when unavailable.
function Collection:GetHasSourceFunction()
    local fn = C_TransmogCollection and C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance
    if type(fn) ~= "function" then return nil end
    return function(sourceID)
        local ok, value = pcall(fn, sourceID)
        if not ok then return nil end
        return Flag(value)
    end
end

-- { sourceID, visualID, itemID, itemModID, categoryID, sourceType, quality }
-- or nil, reason. Only visible tooltip rows opt into source-specific names.
function Collection:GetSourceInfo(sourceID, includeName)
    local ok, info = Call(C_TransmogCollection and C_TransmogCollection.GetSourceInfo, sourceID)
    if not ok then return nil, info == "missing" and "missing" or "error" end
    if Secret(info) or type(info) ~= "table" then return nil, "invalid" end
    local function Num(value) return (not Secret(value) and type(value) == "number") and value or nil end
    local itemID = Positive(info.itemID) and info.itemID or nil
    return { sourceID = sourceID, visualID = Positive(info.visualID) and info.visualID or nil,
        name = includeName and not Secret(info.name) and type(info.name) == "string" and info.name ~= "" and info.name or nil,
        itemID = itemID, itemModID = Num(info.itemModID),
        categoryID = Positive(info.categoryID) and info.categoryID or nil,
        sourceType = Addon.Catalog:ResolveSourceType(Num(info.sourceType), itemID), quality = Num(info.quality) }
end

-- "permanent" | "conditional" | "none", or nil, reason. Ownership comes from
-- the account-level check; the conditional flag (trade / refund window) from
-- GetAppearanceInfoBySource when the client provides it.
function Collection:GetSourceState(sourceID)
    local has, reason = self:HasSource(sourceID)
    if has == nil then return nil, reason end
    return self:ClassifySource(sourceID, has)
end

-- Classify the same account flag used for tooltip progress, without a second read.
function Collection:ClassifySource(sourceID, has)
    if has == nil then return nil end
    if not has then return Addon.Model.SOURCE.NONE end
    local conditional, reason = self:IsSourceConditional(sourceID)
    if conditional == true then return Addon.Model.SOURCE.CONDITIONAL end
    if conditional == nil and (Addon.Target.explicitSourceState or reason ~= "missing") then
        return nil, reason or "invalid"
    end
    return Addon.Model.SOURCE.PERMANENT
end

-- true when the source is owned only conditionally (trade / refund window),
-- false when readable and not conditional, nil when unreadable or missing.
-- Callers check ownership separately (HasSource).
function Collection:IsSourceConditional(sourceID)
    local fn = C_TransmogCollection and C_TransmogCollection.GetAppearanceInfoBySource
    if type(fn) ~= "function" then return nil, "missing" end
    local ok, info = pcall(fn, sourceID)
    if not ok or Secret(info) or type(info) ~= "table" then return nil, "invalid" end
    local permanent, conditional = Flag(info.sourceIsCollectedPermanent), Flag(info.sourceIsCollectedConditional)
    if permanent == true then return false end
    if Addon.Target.explicitSourceState and conditional ~= true then return nil end
    if conditional == true and permanent ~= true then return true end
    if conditional == nil and permanent == nil then return nil end
    return false
end

-- Classification without item cache: { itemID, classID, subclassID, equipLoc }
-- or nil, reason. GetItemInfoInstant needs no server data.
function Collection:GetItemClass(itemRef)
    local ok, itemID, _, _, equipLoc, _, classID, subclassID = Call(C_Item and C_Item.GetItemInfoInstant, itemRef)
    if not ok then return nil, itemID == "missing" and "missing" or "error" end
    if not Positive(itemID) then return nil, "invalid" end
    local function Num(value) return (not Secret(value) and type(value) == "number") and value or nil end
    return { itemID = itemID, classID = Num(classID), subclassID = Num(subclassID),
        equipLoc = (not Secret(equipLoc) and type(equipLoc) == "string") and equipLoc or nil }
end

-- Equip locations that never carry an appearance (rings, trinkets, …).
local NO_APPEARANCE_SLOTS = { INVTYPE_FINGER = true, INVTYPE_NECK = true, INVTYPE_TRINKET = true,
    INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true,
    INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true, [""] = true }

function Collection:IsItemDataCached(itemID)
    local fn = C_Item and C_Item.IsItemDataCachedByID
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, itemID)
    if not ok then return nil end
    return Flag(value)
end

-- Item (ID or link) → { hasAppearance = true, visualID, sourceID, itemID }
-- or { hasAppearance = false, itemID } or nil, reason ("pending" means item
-- data was requested; ITEM_DATA_LOADED will follow).
function Collection:GetItemAppearance(itemRef)
    local class, reason = self:GetItemClass(itemRef)
    if not class then return nil, reason end
    if class.classID ~= 2 and class.classID ~= 4 then return { hasAppearance = false, itemID = class.itemID } end
    if class.equipLoc and NO_APPEARANCE_SLOTS[class.equipLoc] then
        return { hasAppearance = false, itemID = class.itemID }
    end
    local ok, visualID, sourceID = Call(C_TransmogCollection and C_TransmogCollection.GetItemInfo, itemRef)
    if not ok then return nil, visualID == "missing" and "missing" or "error" end
    if Positive(visualID) and Positive(sourceID) then
        return { hasAppearance = true, visualID = visualID, sourceID = sourceID, itemID = class.itemID }
    end
    local cached = self:IsItemDataCached(class.itemID)
    if cached == false then
        self:RequestItem(class.itemID)
        return nil, "pending"
    end
    if Secret(visualID) or Secret(sourceID) or Positive(visualID) or Positive(sourceID) then
        return nil, "partial"
    end
    if cached == true then return { hasAppearance = false, itemID = class.itemID } end
    return nil, "invalid"
end

-- Lazy item display data: { itemID, name, quality, icon, loaded }.
-- Not-yet-cached items return loaded = false and are requested; the owner
-- fires ITEM_DATA_LOADED when the client delivers them.
function Collection:GetItemDisplay(itemID)
    if not Positive(itemID) then return nil, "invalid" end
    local fn = C_Item and C_Item.GetItemInfo
    local name, quality, icon
    if type(fn) == "function" then
        local ok, n, _, q, _, _, _, _, _, _, tex = pcall(fn, itemID)
        if ok then
            name = (not Secret(n) and type(n) == "string" and n ~= "") and n or nil
            quality = (not Secret(q) and type(q) == "number") and q or nil
            icon = (not Secret(tex) and (type(tex) == "number" or type(tex) == "string")) and tex or nil
        end
    end
    if not name then
        if self.failedItems[itemID] then
            return { itemID = itemID, loaded = false, failed = true, quality = quality, icon = icon }
        end
        self:RequestItem(itemID)
        return { itemID = itemID, loaded = false, quality = quality, icon = icon }
    end
    return { itemID = itemID, name = name, quality = quality, icon = icon, loaded = true }
end

-- Item quality color r, g, b (nil when the client table is missing). Pages
-- use it for item names only (UI guideline 16.3).
function Collection:GetQualityColor(quality)
    if type(quality) ~= "number" then return nil end
    local colors = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS or nil
    local color = colors and colors[quality]
    if type(color) ~= "table" or type(color.r) ~= "number" then return nil end
    return color.r, color.g, color.b
end

-- Localized class name from the client table; the class token otherwise.
function Collection:GetClassName(classFile)
    if type(classFile) ~= "string" then return nil end
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE or nil
    local name = names and names[classFile]
    return type(name) == "string" and name ~= "" and name or classFile
end

-- Native item tooltip on hover. Returns true when shown.
function Collection:ShowItemTooltip(owner, itemID, note)
    local tooltip = GameTooltip
    if not Positive(itemID) or type(tooltip) ~= "table" or type(tooltip.SetItemByID) ~= "function" then return false end
    local ok = pcall(function()
        tooltip:SetOwner(owner, "ANCHOR_RIGHT")
        tooltip:SetItemByID(itemID)
        if note then tooltip:AddLine(note) end
        tooltip:Show()
    end)
    return ok
end

function Collection:HideTooltip()
    if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then GameTooltip:Hide() end
end

-- Session item caches, each capped at ITEM_CACHE_CAP: pendingItems (requested,
-- data not arrived) and failedItems (load failed, shown as unknown). Both
-- are sets plus an insertion-order queue; past the cap the oldest ID is
-- dropped (a dropped pending item is simply requested again when a page
-- asks for it; a dropped failure is retried once).
Collection.ITEM_CACHE_CAP = 256
Collection.pendingItems, Collection.pendingOrder = {}, {}
Collection.failedItems, Collection.failedOrder = {}, {}

-- Adds itemID to set (bounded by order queue). Queue entries whose ID left
-- the set are skipped lazily; the queue is compacted when it doubles.
local function BoundedAdd(set, order, itemID, cap)
    set[itemID] = true
    order[#order + 1] = itemID
    local count = 0
    for _ in pairs(set) do count = count + 1 end
    if count <= cap and #order <= cap * 2 then return end
    local live, seen = {}, {}
    for index = 1, #order do
        local id = order[index]
        if set[id] and not seen[id] then live[#live + 1], seen[id] = id, true end
    end
    local drop = #live - cap
    for index = 1, #order do order[index] = nil end
    for index = 1, #live do
        if index <= drop then set[live[index]] = nil else order[#order + 1] = live[index] end
    end
end

function Collection:RequestItem(itemID)
    if not Positive(itemID) or self.pendingItems[itemID] then return end
    BoundedAdd(self.pendingItems, self.pendingOrder, itemID, self.ITEM_CACHE_CAP)
    local fn = C_Item and C_Item.RequestLoadItemDataByID
    if type(fn) == "function" then pcall(fn, itemID) end
end

-- Called by Bootstrap on item data events. Returns true when the item was one
-- this addon requested (so pages should refresh). A failed load is remembered
-- for the session so pages show "unknown" instead of waiting forever.
function Collection:OnItemData(itemID, success)
    if not Positive(itemID) or not self.pendingItems[itemID] then return false end
    self.pendingItems[itemID] = nil
    if success == false then BoundedAdd(self.failedItems, self.failedOrder, itemID, self.ITEM_CACHE_CAP)
    else self.failedItems[itemID] = nil end
    return true
end

function Collection:CountPendingItems()
    local count = 0
    for _ in pairs(self.pendingItems) do count = count + 1 end
    return count
end

function Collection:CountFailedItems()
    local count = 0
    for _ in pairs(self.failedItems) do count = count + 1 end
    return count
end

-- Current-character flags of the appearance behind a source, from
-- GetAppearanceInfoBySource: { collected, usable } (each true/false/nil) or
-- nil when the function is missing or unreadable.
function Collection:GetCurrentCharacterFlags(sourceID)
    local fn = C_TransmogCollection and C_TransmogCollection.GetAppearanceInfoBySource
    if type(fn) ~= "function" then return nil end
    local ok, info = pcall(fn, sourceID)
    if not ok or Secret(info) or type(info) ~= "table" then return nil end
    return { collected = Flag(info.appearanceIsCollected), usable = Flag(info.appearanceIsUsable) }
end

-- Item hints (Common/Hints.lua) ----------------------------------------------

-- { quality, bindType, sellPrice } from the item cache (each nil when not
-- readable). bindType follows the client enum (1 on pickup, 2 on equip, …).
function Collection:GetItemSaleFacts(itemRef)
    local fn = C_Item and C_Item.GetItemInfo
    if type(fn) ~= "function" or itemRef == nil then return {} end
    local ok, name, _, quality, _, _, _, _, _, _, _, sellPrice, _, _, bindType = pcall(fn, itemRef)
    if not ok or name == nil then return {} end
    local function Num(value) return (not Secret(value) and type(value) == "number") and value or nil end
    return { quality = Num(quality), bindType = Num(bindType), sellPrice = Num(sellPrice) }
end

-- Native "can the current character collect this source": true / false, or
-- nil when the function is missing, item data is not loaded or unreadable.
function Collection:CanCollectSource(sourceID)
    local fn = C_TransmogCollection and C_TransmogCollection.PlayerCanCollectSource
    if type(fn) ~= "function" or not Positive(sourceID) then return nil end
    local ok, hasData, canCollect = pcall(fn, sourceID)
    if not ok or Flag(hasData) ~= true then return nil end
    return Flag(canCollect)
end

-- A bare ID loses modifiers. Only upgrade it with a link for the same item.
local function MatchesItem(link, itemID)
    if Secret(link) or type(link) ~= "string" then return false end
    local id = tonumber(link:match("item:(%d+)"))
    return Positive(id) and (not itemID or itemID == id)
end

-- Item link (or ID) shown by a tooltip, or nil. data is the tooltip data of
-- a TooltipDataProcessor post-call when there is one.
function Collection:ReadTooltipItem(tooltip, data)
    if type(tooltip) ~= "table" then return nil end
    local utility = type(TooltipUtil) == "table" and TooltipUtil.GetDisplayedItem or nil
    local ok, _, link, id = Call(utility, tooltip)
    local itemID = ok and Positive(id) and id or nil
    if ok and MatchesItem(link, itemID) then return link end
    ok, _, link, id = Call(tooltip.GetItem, tooltip)
    if not itemID and ok and Positive(id) then itemID = id end
    if ok and MatchesItem(link, itemID) then return link end
    if type(data) == "table" and not Secret(data) then
        if not itemID then
            local readable, dataID = pcall(function() return data.id end)
            if readable and Positive(dataID) then itemID = dataID end
        end
        local readable, dataLink = pcall(function() return data.hyperlink end)
        if readable and MatchesItem(dataLink, itemID) then return dataLink end
    end
    return itemID
end

-- Merchant item link of a merchant index (sale tab) or a buyback slot.
function Collection:GetMerchantLink(index, buyback)
    local fn = buyback and GetBuybackItemLink or GetMerchantItemLink
    if type(fn) ~= "function" or not Positive(index) then return nil end
    local ok, link = pcall(fn, index)
    if ok and not Secret(link) and type(link) == "string" and link ~= "" then return link end
    return nil
end

-- Item slots of the open quest NPC frame: { rewards = { link, … },
-- choices = { link, … } }. Unreadable slots are kept as false so the count
-- of unknown rewards stays visible.
function Collection:GetQuestRewardSlots()
    local result = { rewards = {}, choices = {} }
    local function Read(countFn, kind, list)
        if type(countFn) ~= "function" or type(GetQuestItemLink) ~= "function" then return end
        local ok, count = pcall(countFn)
        if not ok or not Positive(count) then return end
        for index = 1, math.min(count, 20) do
            local readable, link = pcall(GetQuestItemLink, kind, index)
            list[#list + 1] = (readable and not Secret(link) and type(link) == "string" and link ~= "") and link or false
        end
    end
    Read(GetNumQuestRewards, "reward", result.rewards)
    Read(GetNumQuestChoices, "choice", result.choices)
    return result
end

-- True for the backpack and equipped bags (not bank bags).
function Collection:IsCarriedBag(bagID)
    if Secret(bagID) or type(bagID) ~= "number" then return false end
    local last = tonumber(NUM_TOTAL_EQUIPPED_BAG_SLOTS) or tonumber(NUM_BAG_SLOTS) or 4
    return bagID >= 0 and bagID <= last
end

-- Next-frame scheduling for budgeted work. C_Timer.After when present,
-- otherwise a private OnUpdate frame.
local queue, driver = {}, nil
function Collection:After(delay, callback)
    if C_Timer and type(C_Timer.After) == "function" then
        local ok = pcall(C_Timer.After, delay or 0, callback)
        if ok then return true end
    end
    queue[#queue + 1] = callback
    if not driver and type(CreateFrame) == "function" then
        driver = CreateFrame("Frame")
        driver:SetScript("OnUpdate", function(frame)
            local pending = queue
            queue = {}
            frame:Hide()
            for _, fn in ipairs(pending) do fn() end
        end)
    end
    if driver then driver:Show() end
    return driver ~= nil
end

-- True when another source of the appearance (not excluding) is owned;
-- false when none is; nil when unreadable. Used by the journal to decide
-- whether an added source is a new appearance for the account.
function Collection:IsVisualOwnedExcept(visualID, excludingSourceID)
    local ids, reason = self:GetAppearanceSourceIDs(visualID)
    if not ids then return nil, reason end
    local found, owned, unknown = excludingSourceID == nil, false, false
    for _, id in ipairs(ids) do
        if id == excludingSourceID then
            found = true
        elseif not owned then
            local state = self:GetSourceState(id)
            if state == Addon.Model.SOURCE.PERMANENT then owned = true
            elseif state == nil then unknown = true end
        end
        if found and owned then return true end
    end
    if not found or unknown then return nil, "partial" end
    return false
end
