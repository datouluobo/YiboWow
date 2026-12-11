local _, Addon = ...

-- Forever collection adapter. Every C_TransmogCollection / C_Item / player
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

-- Native events the adapter understands (Bootstrap registers them).
Collection.EVENTS = {
    "TRANSMOG_COLLECTION_SOURCE_ADDED",
    "TRANSMOG_COLLECTION_SOURCE_REMOVED",
    "TRANSMOG_COLLECTION_UPDATED",
    "TRANSMOG_COLLECTION_ITEM_UPDATE",
    "GET_ITEM_INFO_RECEIVED",
    "ITEM_DATA_LOAD_RESULT",
    -- Native "[item] has been added to your appearance collection." line;
    -- the only acquisition signal build 1.60.1.71346 reliably delivers.
    "CHAT_MSG_SYSTEM",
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
    local ids = {}
    for _, id in ipairs(list) do if Positive(id) then ids[#ids + 1] = id end end
    return ids
end

-- Raw account-level ownership of one source (true/false) or nil, reason.
-- PlayerHasTransmogItemModifiedAppearance is account-wide on Forever (T6).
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
-- or nil, reason. Names are deliberately not included (see GetItemDisplay).
function Collection:GetSourceInfo(sourceID)
    local ok, info = Call(C_TransmogCollection and C_TransmogCollection.GetSourceInfo, sourceID)
    if not ok then return nil, info == "missing" and "missing" or "error" end
    if Secret(info) or type(info) ~= "table" then return nil, "invalid" end
    local function Num(value) return (not Secret(value) and type(value) == "number") and value or nil end
    local itemID = Positive(info.itemID) and info.itemID or nil
    return { sourceID = sourceID, visualID = Positive(info.visualID) and info.visualID or nil,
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
    if not has then return Addon.Model.SOURCE.NONE end
    if self:IsSourceConditional(sourceID) == true then return Addon.Model.SOURCE.CONDITIONAL end
    return Addon.Model.SOURCE.PERMANENT
end

-- true when the source is owned only conditionally (trade / refund window),
-- false when readable and not conditional, nil when unreadable or missing.
-- Callers check ownership separately (HasSource).
function Collection:IsSourceConditional(sourceID)
    local fn = C_TransmogCollection and C_TransmogCollection.GetAppearanceInfoBySource
    if type(fn) ~= "function" then return nil end
    local ok, info = pcall(fn, sourceID)
    if not ok or Secret(info) or type(info) ~= "table" then return nil end
    local permanent, conditional = Flag(info.sourceIsCollectedPermanent), Flag(info.sourceIsCollectedConditional)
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

-- Collection chat lines -----------------------------------------------------
-- The client prints ERR_LEARN_TRANSMOG_S ("%s has been added to your
-- appearance collection.", zhCN "%s已加入了你的外观收藏。") with an item link
-- when an appearance source is learned, and ERR_REVOKE_TRANSMOG_S when one
-- is removed. The line is matched around its first item link: the text
-- around %s in the client global (then the locale-provided suffixes) must
-- sit before / after the link once color codes are stripped, so any link
-- color form (|cffRRGGBB, |cnIQ2:, |cnPURE_GREEN_COLOR:, none) matches.

local function Escape(text)
    return (string.gsub(text, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- Client format string → anchored pattern with one capture, or nil.
function Collection:FormatToPattern(format)
    if Secret(format) or type(format) ~= "string" or format == "" then return nil end
    local pattern, count = Escape(format), 0
    local replaced
    pattern, replaced = string.gsub(pattern, "%%%%%d+%%%$s", "(.+)")
    count = count + replaced
    pattern, replaced = string.gsub(pattern, "%%%%s", "(.+)")
    count = count + replaced
    if count ~= 1 then return nil end
    return "^" .. pattern .. "$"
end

local FALLBACK_KEYS = {
    added = { "CHAT.FALLBACK_LEARN_ZH", "CHAT.FALLBACK_LEARN_EN" },
    removed = { "CHAT.FALLBACK_REVOKE_ZH", "CHAT.FALLBACK_REVOKE_EN" },
}

-- Client format string → prefix, suffix around its single %s / %1$s, or nil.
function Collection:SplitFormat(format)
    if Secret(format) or type(format) ~= "string" or format == "" then return nil end
    local first, last = format:find("%%%d*%$?s")
    if not first or format:find("%%%d*%$?s", last + 1) then return nil end
    return format:sub(1, first - 1), format:sub(last + 1)
end

-- Removes color escapes (|cffRRGGBB, |cnTOKEN:, |r) from text.
function Collection:StripColors(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|cn[^:|]*:", "")
    return (string.gsub(text, "|r", ""))
end

local function Trim(text) return (string.gsub(string.gsub(text, "^%s+", ""), "%s+$", "")) end

-- First item hyperlink in message, with its color wrapper when present
-- (|cffRRGGBB…|r, |cnIQ2:…|r, |cnPURE_GREEN_COLOR:…|r or none): returns
-- link, text before it, text after it; nil when there is no item link.
function Collection:FindItemLink(message)
    local first, last = message:find("|Hitem:[^|]+|h.-|h")
    if not first then return nil end
    local before = message:sub(1, first - 1)
    local opener = before:match("|c%x%x%x%x%x%x%x%x$") or before:match("|cn[^:|]*:$")
    if opener then first = first - #opener end
    if message:sub(last + 1, last + 2) == "|r" then last = last + 2 end
    return message:sub(first, last), message:sub(1, first - 1), message:sub(last + 1)
end

-- { added = { rule, ... }, removed = { rule, ... } }, rule = { prefix,
-- suffix, source = "global" | "fallback" } with color-free, trimmed text,
-- plus the source of the first added rule. Global formats come first; the
-- locale suffixes are always kept after them (the client wording may differ
-- from its global). Built once per Probe.
function Collection:GetChatPatterns()
    if self.chatPatterns then return self.chatPatterns, self.chatPatternSource end
    local patterns = { added = {}, removed = {} }
    local function Add(kind, prefix, suffix, source)
        prefix, suffix = Trim(self:StripColors(prefix)), Trim(self:StripColors(suffix))
        if prefix == "" and suffix == "" then return end
        for _, rule in ipairs(patterns[kind]) do
            if rule.prefix == prefix and rule.suffix == suffix then return end
        end
        patterns[kind][#patterns[kind] + 1] = { prefix = prefix, suffix = suffix, source = source }
    end
    for kind, format in pairs({ added = _G.ERR_LEARN_TRANSMOG_S, removed = _G.ERR_REVOKE_TRANSMOG_S }) do
        local prefix, suffix = self:SplitFormat(format)
        if prefix then Add(kind, prefix, suffix, "global") end
    end
    for kind, keys in pairs(FALLBACK_KEYS) do
        for _, key in ipairs(keys) do
            local suffix = Addon:T(key)
            if type(suffix) == "string" and suffix ~= "" and suffix ~= key and not suffix:find("^%[") then
                Add(kind, "", suffix, "fallback")
            end
        end
    end
    local firstAdded = patterns.added[1]
    self.chatPatterns, self.chatPatternSource = patterns, firstAdded and firstAdded.source or "fallback"
    return patterns, self.chatPatternSource
end

local function StartsWith(text, part) return part == "" or text:sub(1, #part) == part end
local function EndsWith(text, part) return part == "" or (#text >= #part and text:sub(-#part) == part) end

-- Item links inside a chat line (CHAT_MSG_LOOT and the like), at most limit.
function Collection:ExtractItemLinks(message, limit)
    local links = {}
    if Secret(message) or type(message) ~= "string" or not message:find("|Hitem:", 1, true) then return links end
    -- 0.1.4: the bare link core (|Hitem:…|h[name]|h) is enough for
    -- C_TransmogCollection.GetItemInfo, so |cff…, |cnIQ2: or uncolored loot
    -- lines all resolve (the old |c…|r-only capture missed |cn colors).
    for link in message:gmatch("|Hitem:[^|]+|h.-|h") do
        links[#links + 1] = link
        if limit and #links >= limit then break end
    end
    return links
end

-- Reward / choice item links of the quest being turned in (readable while
-- the quest frame is still open at QUEST_TURNED_IN); empty when unavailable.
function Collection:GetQuestRewardLinks()
    local links = {}
    for kind, countFn in pairs({ reward = _G.GetNumQuestRewards, choice = _G.GetNumQuestChoices }) do
        local ok, count = Call(countFn)
        if ok and Positive(count) then
            for index = 1, math.min(count, 16) do
                local okLink, link = Call(_G.GetQuestItemLink, kind, index)
                if okLink and not Secret(link) and type(link) == "string" and link:find("|Hitem:", 1, true) then
                    links[#links + 1] = link
                end
            end
        end
    end
    return links
end

-- CHAT_MSG_SYSTEM text → kind ("added" | "removed"), item link, pattern
-- source ("global" | "fallback"); nil when the line is not a collection line
-- or carries no item hyperlink. The first item link is located, then the
-- color-free text after it must start with a rule's suffix and the text
-- before it must end with the rule's prefix.
function Collection:ParseCollectionChat(message)
    if Secret(message) or type(message) ~= "string" or not message:find("|Hitem:", 1, true) then return nil end
    local link, before, after = self:FindItemLink(message)
    if not link then return nil end
    before, after = Trim(self:StripColors(before)), Trim(self:StripColors(after))
    local patterns = self:GetChatPatterns()
    for _, kind in ipairs({ "added", "removed" }) do
        for _, rule in ipairs(patterns[kind]) do
            if StartsWith(after, rule.suffix) and EndsWith(before, rule.prefix) then return kind, link, rule.source end
        end
    end
    return nil
end

-- Whether an unmatched system line looks like a collection line worth
-- keeping for diagnosis (item link plus a CHAT.KEYWORD_* word, i.e.
-- "外观" / "appearance").
local KEYWORD_KEYS = { "CHAT.KEYWORD_ZH", "CHAT.KEYWORD_EN" }
function Collection:IsCollectionLike(message)
    if Secret(message) or type(message) ~= "string" or not message:find("|Hitem:", 1, true) then return false end
    local lower = message:lower()
    for _, key in ipairs(KEYWORD_KEYS) do
        local word = Addon:T(key)
        if type(word) == "string" and word ~= "" and word ~= key and not word:find("^%[")
            and lower:find(word:lower(), 1, true) then
            return true
        end
    end
    return false
end

-- Item link → { itemID, visualID, sourceID, via = "link" | "item" } (IDs nil
-- when unreadable) plus a reason when no source was resolved ("pending"
-- requests the item data, "no-source" otherwise). GetItemInfo(link) keeps
-- the link's item modifiers; the bare item ID is the fallback.
function Collection:GetLinkAppearance(link)
    local result = { itemID = type(link) == "string" and tonumber(link:match("|Hitem:(%d+)")) or nil }
    if not Positive(result.itemID) then result.itemID = nil end
    local fn = C_TransmogCollection and C_TransmogCollection.GetItemInfo
    local ok, visualID, sourceID = Call(fn, link)
    if ok and Positive(visualID) and Positive(sourceID) then
        result.visualID, result.sourceID, result.via = visualID, sourceID, "link"
        return result
    end
    if result.itemID then
        ok, visualID, sourceID = Call(fn, result.itemID)
        if ok and Positive(visualID) and Positive(sourceID) then
            result.visualID, result.sourceID, result.via = visualID, sourceID, "item"
            return result
        end
        if self:IsItemDataCached(result.itemID) == false then
            self:RequestItem(result.itemID)
            return result, "pending"
        end
    end
    return result, "no-source"
end

-- Whether sourceID is listed in GetAllAppearanceSources(visualID): true /
-- false, nil when unreadable.
function Collection:IsSourceListed(visualID, sourceID)
    local ids = self:GetAppearanceSourceIDs(visualID)
    if not ids then return nil end
    for _, id in ipairs(ids) do if id == sourceID then return true end end
    return false
end

-- True when another source of the appearance (not excluding) is owned;
-- false when none is; nil when unreadable. Used by the journal to decide
-- whether an added source is a new appearance for the account.
function Collection:IsVisualOwnedExcept(visualID, excludingSourceID)
    local ids, reason = self:GetAppearanceSourceIDs(visualID)
    if not ids then return nil, reason end
    local unknown = false
    for _, id in ipairs(ids) do
        if id ~= excludingSourceID then
            local has = self:HasSource(id)
            if has == true then return true elseif has == nil then unknown = true end
        end
    end
    if unknown then return nil, "partial" end
    return false
end
