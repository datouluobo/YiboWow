YiboAutoOpen = {}
dofile("YiboAutoOpen/Mists/Target.lua")
YiboAutoOpen.Target.supported = true
dofile("YiboAutoOpen/Catalog.lua")

local catalog = YiboAutoOpen.Catalog.defaultOrder
assert(#catalog == 36, "Mists default catalog must contain 36 IDs")
local seen = {}; for index, id in ipairs(catalog) do assert(not seen[id], "duplicate ID"); seen[id] = true end
assert(catalog[11] == 54516); assert(not seen[5234000])
for _, id in ipairs({ 199210, 200238, 200239 }) do assert(not seen[id], "non-MoP ID " .. id .. " must not be a Mists default") end
assert(not seen[52340] and not seen[24476], "manual-only clams must not be catalog defaults")
assert(YiboAutoOpen.Catalog.version == 2, "the Mists catalog version must advance with the cleanup migration")
local cleanup = YiboAutoOpen.Catalog.migrations[1]
assert(cleanup and cleanup.toVersion == 2 and #cleanup.removedIDs == 3, "the cleanup migration must remove the three non-MoP IDs")
assert(YiboAutoOpen.Catalog:IsManualOnly(52340), "Abyssal Clam must be explicitly marked as manual-only")
assert(YiboAutoOpen.Catalog:IsManualOnly(24476), "Jaggal Clam must be manual-only")
assert(YiboAutoOpen.Catalog:IsExcludedFromCatalog(24476), "Jaggal Clam must not enter the catalog")
assert(YiboAutoOpen.Catalog:IsExcludedFromCatalog(52340), "Abyssal Clam must not enter the catalog")
assert(not YiboAutoOpen.Catalog:IsManualOnly(90735), "ordinary catalog items must remain eligible for automatic opening")
assert(YiboAutoOpen.Catalog:GetGameObjectID("GameObject-0-0-0-0-210565-0000000001") == 210565, "Pandaria Dark Soil object ID must be decoded")
assert(YiboAutoOpen.Catalog:GetGameObjectID("GameObject-0-0-0-0-123456-0000000001") == 123456, "game object IDs must be decoded consistently")

print("Catalog spec passed")
