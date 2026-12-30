-- Run from HintsSpec. Keep the real Core synchronous listener order and native index.
return function(M, Boot)
    local addon, core, world = Boot("Mists", { initialized = false })
    dofile("YiboCore/Runtime/Events.lua")
    local events, hooks = core.Events, addon.ItemHooks
    local changed, ready = "VAULT_ITEM_CELL_CHANGED_V1", "ITEM_CELL_LISTENER_READY_V1"
    local cell = M.NewRegion("Button")
    cell.icon = M.NewRegion("Texture", cell)
    cell.icon.GetPoint = function() end
    local count, replays = "TOPLEFT", 0
    local function PlaceCount(button, point)
        assert(button == cell)
        count = point == "TOPLEFT" and "TOPRIGHT" or "TOPLEFT"
    end
    local function Publish(id) events:Fire(changed, cell, id, PlaceCount) end
    events:Register(ready, function()
        replays = replays + 1
        Publish(505) -- BoP plate, viewed by a druid
    end)
    core.IsInitialized = function() return true end
    core:Fire("CORE_READY")
    M.RunTimers()
    hooks:Install()
    M.equal(replays, 1, "late install requests a single Vault replay")
    local badge = assert(hooks.badges[cell])
    M.check(badge.shown and badge.icon.atlas == hooks.BADGE_ICON, "account missing across armor types")
    M.check(badge.points[1][2] == cell.icon and badge.points[1][5] > 0, "icon anchor clears item level")
    for _, quality in ipairs({ 0, 1 }) do
        world.items[506].quality = quality
        addon.Hints:Invalidate()
        Publish(505)
        Publish(506)
        M.check(not badge.shown, "Vault recycled browse/search cell excludes quality " .. quality)
    end
    Publish(502)
    M.check(badge.text.shown and badge.text:GetText() == hooks.PARTIAL_OWNED_ICON, "owned but incomplete")
    Publish(503)
    M.check(badge.text.shown and badge.text:GetText() == hooks.OTHER_SOURCE_ICON, "other account source")
    world.owned[2002] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    M.RunTimers()
    M.check(badge.icon.shown and badge.icon.atlas == hooks.OWNED_ICON, "live account collection change")
    for _, id in ipairs({ 507, 508, 999999 }) do
        Publish(501)
        Publish(id)
        M.check(not badge.shown, "no stale badge for excluded or unknown item " .. id)
    end
    addon.Store.db.settings.badgeCorner = "TOPLEFT"
    Publish(504)
    M.equal(count, "TOPRIGHT", "quantity avoids top left")
    addon.Settings:Set("merchantBadge", false)
    M.RunTimers()
    M.check(not badge.shown and count == "TOPLEFT", "disabled clears mark and count offset")
    addon.Settings:Set("merchantBadge", true)
    M.RunTimers()
    M.check(badge.shown and count == "TOPRIGHT", "enabled repaints without another publication")

    -- Recipe listener may run before or after Transmog, including on release.
    Publish(507)
    M.check(not badge.shown and count == "TOPLEFT", "ordinary reuse restores quantity")
    Publish(504)
    world.items[5488] = { classID = 9, cached = true }
    PlaceCount(cell, "TOPLEFT")
    Publish(5488)
    M.RunTimers()
    M.check(not badge.shown and count == "TOPRIGHT", "preserve earlier recipe placement")
    Publish(504)
    PlaceCount(cell, nil)
    M.RunTimers()
    M.equal(count, "TOPRIGHT", "later recipe cleanup cannot undo equipment placement")
    Publish(501)
    Publish(nil)
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    M.RunTimers()
    M.check(not badge.shown and count == "TOPLEFT", "release survives queued refreshes")
    events:Fire(changed, cell, 501)
    M.check(hooks.badges[cell] == badge and badge.shown, "reuses badge without optional callback")
    Publish(nil)
end
