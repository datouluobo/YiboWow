local Addon = _G.YiboAutoOpen
local Resolver = {}; Addon.ItemResolver = Resolver; Addon.LegacyItemResolver = Resolver
local IDEOGRAPHIC_SPACE = "\227\128\128" -- U+3000, typed by Chinese IMEs
local function Trim(value)
    value = tostring(value or "")
    local changed = true
    while changed do
        changed = false
        local trimmed = value:match("^%s*(.-)%s*$")
        if trimmed ~= value then value = trimmed; changed = true end
        if value:sub(1, 3) == IDEOGRAPHIC_SPACE then value = value:sub(4); changed = true end
        if #value >= 3 and value:sub(-3) == IDEOGRAPHIC_SPACE then value = value:sub(1, -4); changed = true end
    end
    return value
end
Resolver.Trim = Trim
local function RequestItem(id)
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end
-- Returns the item name, or nil plus true when the client has not cached it
-- yet.  A load request is issued so a later retry can succeed.
local function NameOf(id, link)
    local fromLink = type(link) == "string" and link:match("|h%[(.-)%]|h")
    if fromLink and fromLink ~= "" then return fromLink end
    local name = GetItemInfo(id)
    if name then return name end
    RequestItem(id)
    return nil, true
end
function Resolver:Resolve(raw)
    raw = Trim(raw); local linkID = raw:match("item:(%d+)"); if linkID then return tonumber(linkID) end
    if raw:match("^%d+$") then local id = tonumber(raw); if id and id >= 1 and id <= 9007199254740991 then return id end; return nil, "not_found" end
    if raw == "" then return nil, "not_found" end
    local candidates, seen, pending = {}, {}, false
    local function Add(id) if id and not seen[id] then seen[id] = true; candidates[#candidates + 1] = id end end
    local function Check(id, link)
        local name, uncached = NameOf(id, link)
        if uncached then pending = true elseif name == raw then Add(id) end
    end
    for bag = 0, 4 do for slot = 1, Addon.BagAdapter:GetNumSlots(bag) do local item = Addon.BagAdapter:GetItemInfo(bag, slot); if item and item.itemID then Check(item.itemID, item.link) end end end
    for _, id in ipairs(Addon.Database:GetOrderedItems()) do Check(id) end
    local name, link = GetItemInfo(raw); if name == raw and link then Add(tonumber(link:match("item:(%d+)"))) end
    if #candidates == 1 then return candidates[1] end
    if #candidates > 1 then return nil, "ambiguous", candidates end
    -- Some names could not be compared yet; their data has been requested.
    if pending then return nil, "pending" end
    return nil, "not_found"
end

function Resolver:GetInfo(id) local name, link = GetItemInfo(id); if not name then RequestItem(id) end; return { itemID = id, name = name, link = link } end
