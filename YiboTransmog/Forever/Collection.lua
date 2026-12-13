local _, Addon = ...
local Collection = Addon.Collection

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
    "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN",
    "LOOT_CLOSED", "CHAT_MSG_LOOT",
}

local function Secret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function Positive(value)
    return not Secret(value) and type(value) == "number" and value > 0 and value < 2147483648 and value % 1 == 0
end

-- pcall wrapper: returns ok, ...results. Missing function → false, "missing".
local function Call(fn, ...)
    if type(fn) ~= "function" then return false, "missing" end
    return pcall(fn, ...)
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
