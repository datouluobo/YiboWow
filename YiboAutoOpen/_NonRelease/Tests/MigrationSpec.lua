YiboAutoOpenDB = {
    catalogVersion = 1, catalogSeeded = true, catalog = { order = { 24476, 39883, 24476, 52340, 199210, 200238, 200239 }, entries = { [24476] = true } },
    confirmSourceOrder = { "auto-open-catalog", "object:210565" },
    confirmSourceEntries = {
        ["auto-open-catalog"] = { kind = "catalog", label = "YAO 打开的目录箱子" },
        ["object:210565"] = { kind = "object", objectID = 210565, label = "潘达利亚泥土" },
    },
}

dofile("YiboAutoOpen/Bootstrap.lua")
dofile("YiboAutoOpen/Locale.lua")
dofile("YiboAutoOpen/Locale.lua")
dofile("YiboAutoOpen/Defaults.lua")
dofile("YiboAutoOpen/Mists/Target.lua")
YiboAutoOpen.Target.supported = true
dofile("YiboAutoOpen/Catalog.lua")
-- Keep the shipped v2 cleanup and add a v3 push to exercise both channels.
YiboAutoOpen.Catalog.version = 3
table.insert(YiboAutoOpen.Catalog.migrations, { toVersion = 3, addedIDs = { 90735 } })
dofile("YiboAutoOpen/Database.lua")

YiboAutoOpen.Database:Initialize()

assert(YiboAutoOpenDB.catalogVersion == 3, "the catalog migrations should complete")
assert(not YiboAutoOpenDB.catalog.entries[24476], "existing Jaggal Clam entries must be removed on initialization")
assert(YiboAutoOpenDB.catalog.entries[39883], "other saved catalog items must remain")
assert(not YiboAutoOpenDB.catalog.entries[52340], "saved Abyssal Clam entries must be removed on initialization")
for _, id in ipairs({ 199210, 200238, 200239 }) do assert(not YiboAutoOpenDB.catalog.entries[id], "non-MoP ID " .. id .. " must be removed by the v2 migration") end
for _, id in ipairs(YiboAutoOpenDB.catalog.order) do assert(id ~= 199210 and id ~= 200238 and id ~= 200239 and id ~= 52340, "catalog order must match entries") end
local clamAdded, clamReason = YiboAutoOpen.Database:AddItem(52340)
assert(not clamAdded and clamReason == "manual_only", "Abyssal Clam must be rejected like Jaggal Clam")
assert(YiboAutoOpen.Database:AddItem(199210), "a migrated-away ID can still be added by the player")
YiboAutoOpen.Database:Initialize()
assert(YiboAutoOpenDB.catalog.entries[199210], "a completed removal migration must not run again")
YiboAutoOpen.Database:RemoveItem(199210)
assert(YiboAutoOpenDB.pauseInInstance == false, "pause-in-instance must default to off for existing profiles")
local before = #YiboAutoOpen.Database:GetOrderedItems()
local added, reason = YiboAutoOpen.Database:AddItem("24476")
assert(not added and reason == "manual_only", "all add callers must reject Jaggal Clam")
assert(#YiboAutoOpen.Database:GetOrderedItems() == before and not YiboAutoOpenDB.catalog.entries[24476])
YiboAutoOpen.Database:Initialize()
assert(not YiboAutoOpenDB.catalog.entries[24476], "normalization must be idempotent")
assert(YiboAutoOpenDB.catalog.entries[90735], "the migrated item should be added without recursive initialization")
assert(YiboAutoOpenDB.bindConfirmFollowCursor == true, "existing profiles should enable bind-confirm cursor placement by default")
assert(#YiboAutoOpenDB.confirmSourceOrder == 1, "existing profiles should receive only the catalog confirmation source")
assert(YiboAutoOpen.Database:IsConfirmSourceEnabled("auto-open-catalog"), "catalog confirmation source should be enabled by default")
assert(YiboAutoOpen.Database:SetConfirmSourceLabel("auto-open-catalog", "自动打开的目录箱子"), "confirmation source alias should be editable")
assert(YiboAutoOpen.Database:GetConfirmSources()[1].label == "自动打开的目录箱子", "confirmation source alias should be persisted")
local builtinRemoved, builtinReason = YiboAutoOpen.Database:RemoveConfirmSource("auto-open-catalog")
assert(not builtinRemoved and builtinReason == "builtin", "the catalog confirmation source must not be removable")
assert(not YiboAutoOpen.Database:HasConfirmSource("object:210565"), "Pandaria Dark Soil must require explicit user addition")
assert(YiboAutoOpen.Database:AddConfirmObject(999999), "custom confirmation object should be addable")
assert(YiboAutoOpen.Database:IsConfirmSourceEnabled("object:999999"), "custom confirmation object should be persisted")
assert(YiboAutoOpen.Database:RemoveConfirmSource("object:999999"), "custom confirmation object should be removable")

print("Migration spec passed")
