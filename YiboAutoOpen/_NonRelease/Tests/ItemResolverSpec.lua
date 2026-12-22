YiboAutoOpen = {}
dofile("YiboAutoOpen/Mists/LegacyResolver.lua")
local Resolver = YiboAutoOpen.ItemResolver

assert(Resolver:Resolve("123") == 123)
assert(Resolver:Resolve("item:456") == 456)

-- Full-width (U+3000) and ASCII spaces are both trimmed.
local IDEO = "\227\128\128"
assert(Resolver.Trim(IDEO .. " 789 " .. IDEO) == "789", "full-width spaces must be trimmed")
assert(Resolver:Resolve(IDEO .. "321" .. IDEO) == 321, "IDs typed with full-width spaces must resolve")
assert(Resolver.Trim("A" .. IDEO .. "B") == "A" .. IDEO .. "B", "inner full-width spaces are kept")

-- Name lookup: bag items use the name inside the link, even when the item
-- cache is cold; uncached catalog items trigger a load request.
local cache, requested = {}, {}
GetItemInfo = function(id) return cache[id] end
C_Item = { RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end }
local bag = { [1] = { itemID = 1001, link = "|cffffffff|Hitem:1001::|h[Bag Box]|h|r" } }
YiboAutoOpen.BagAdapter = {
    GetNumSlots = function(_, b) return b == 0 and 1 or 0 end,
    GetItemInfo = function(_, b, slot) return b == 0 and bag[slot] or nil end,
}
local catalog = { 2002 }
YiboAutoOpen.Database = { GetOrderedItems = function() return catalog end }

assert(Resolver:Resolve("Bag Box") == 1001, "bag items must resolve from the link name without the item cache")
assert(Resolver:Resolve(IDEO .. "Bag Box" .. IDEO) == 1001, "names with full-width padding must resolve")

local id, reason = Resolver:Resolve("Catalog Box")
assert(not id and reason == "pending", "an uncached catalog name must report pending instead of not found")
assert(requested[#requested] == 2002, "an uncached catalog item must be requested")

cache[2002] = "Catalog Box"
assert(Resolver:Resolve("Catalog Box") == 2002, "a retry after the data arrives must resolve")

local missing, missingReason = Resolver:Resolve("Nothing Here")
assert(not missing and missingReason == "not_found", "a fully cached miss must stay not_found")

C_Item, GetItemInfo = nil, nil
print("Item resolver spec passed")
