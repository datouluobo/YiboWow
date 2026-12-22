-- SnoozeSpec: ignore / snooze / zone layers (redo plan §5.2, §8.3) applied by
-- the real Opportunities snapshot with a fake provider through Core.
--   ignore by "kind:baseKey" (baseKey optional, else id); snooze session /
--   1h / tomorrow; zone session skip; zone permanent block; disable
--   interest; list + restore; account-level persistence; 7-day cleanup.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/SnoozeSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("SnoozeSpec")
local Check = C.Check

local function Visible(O)
    local ids = {}
    for _, list in pairs(O:GetSnapshot().groups) do for _, o in ipairs(list) do ids[o.id] = true end end
    return ids
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target)
    local core, addon, env = hub.core, hub.addon, hub.env
    local O, S, I, Ctx = addon.Opportunities, addon.Snooze, addon.Interests, addon.Context
    local mapID = 1415
    Ctx:SetReaders({ uiMapID = function() return mapID end, bagItems = function() return {} end, combat = function() return false end })
    H.Owner(core, "Src")
    local rank = 1
    local provider = H.Provider(hub, "Src", "Src:opps", { triggers = { "zone", "login" },
        types = { { id = "Src:recipes", title = "Recipes", defaultEnabled = true }, { id = "Src:mail", title = "Mail", defaultEnabled = true } },
        produce = function(request)
            local list = {}
            for _, interest in ipairs(request.interests) do
                if interest.id == "Src:recipes" then
                    list[#list + 1] = { id = "Src:recipe:55:rank" .. rank, baseKey = "recipe:55", kind = "learn", title = "Recipe 55 rank " .. rank,
                        interestID = "Src:recipes", scope = "character" }
                    list[#list + 1] = { id = "Src:vendor:" .. request.context.uiMapID, kind = "buy", title = "Vendor here",
                        interestID = "Src:recipes", scope = "here", where = { uiMapID = request.context.uiMapID } }
                else
                    list[#list + 1] = { id = "Src:mail:1", kind = "collect", title = "Mail expiring", interestID = "Src:mail", scope = "account", who = { "Alt" } }
                    list[#list + 1] = { id = "Src:mail:2", kind = "collect", title = "Second mail", interestID = "Src:mail", scope = "account", who = { "Alt" } }
                end
            end
            return list
        end })
    provider.register()
    hub.event("PLAYER_ENTERING_WORLD", true, false)
    hub.run(2)
    local v = Visible(O)
    Check(v["Src:recipe:55:rank1"] and v["Src:vendor:1415"] and v["Src:mail:1"] and v["Src:mail:2"], target .. ": all visible initially")
    local root = env[hub.sv].snooze

    -- Key: kind:baseKey, else kind:id.
    Check(S:Key({ id = "a", kind = "learn", baseKey = "recipe:55" }) == "learn:recipe:55", target .. ": key uses baseKey")
    Check(S:Key({ id = "a", kind = "buy" }) == "buy:a" and S:Key({ id = "a" }) == "info:a" and S:Key({}) == nil, target .. ": key falls back to id")

    -- Ignore by base key survives a rank change.
    local snapshot = O:GetSnapshot()
    local recipe
    for _, o in ipairs(snapshot.groups.current) do if o.baseKey == "recipe:55" then recipe = o end end
    Check(recipe, target .. ": recipe opportunity carries baseKey")
    local key = S:Ignore(recipe)
    Check(key == "learn:recipe:55" and root.ignored[key] and root.ignored[key].title == recipe.title, target .. ": ignored, persisted")
    Check(not Visible(O)["Src:recipe:55:rank1"], target .. ": ignored hidden immediately")
    rank = 2
    provider.notify({}); hub.run(1)
    Check(provider.calls[#provider.calls].trigger == "refresh" and not Visible(O)["Src:recipe:55:rank2"], target .. ": next rank still ignored")
    Check(O:GetSnapshot().hidden >= 1, target .. ": hidden counted")

    -- Snooze session / 1h / tomorrow.
    local mail1 = { id = "Src:mail:1", kind = "collect", title = "Mail expiring" }
    S:Snooze(mail1, "session")
    Check(not Visible(O)["Src:mail:1"] and root.snoozed["collect:Src:mail:1"] == nil, target .. ": session snooze in memory only")
    local mail2 = { id = "Src:mail:2", kind = "collect", title = "Second mail" }
    S:Snooze(mail2, "1h")
    Check(not Visible(O)["Src:mail:2"] and root.snoozed["collect:Src:mail:2"].untilAt == hub.server + 3600, target .. ": 1h snooze persisted")
    hub.run(3599)
    Check(not Visible(O)["Src:mail:2"], target .. ": still snoozed before the hour")
    hub.run(2)
    Check(Visible(O)["Src:mail:2"] and root.snoozed["collect:Src:mail:2"] == nil, target .. ": returns after one hour")
    S:Snooze(mail2, "tomorrow")
    local untilAt = root.snoozed["collect:Src:mail:2"].untilAt
    Check(untilAt == hub.server + 3600 and untilAt == env[hub.sv].resets.daily, target .. ": tomorrow = next daily reset (live client value)")
    Check(S:Snooze(mail2, "forever") == nil and S:Snooze({}, "1h") == nil, target .. ": invalid snooze refused")

    -- Zone session skip hides only the "here" group in that zone.
    Check(Visible(O)["Src:vendor:1415"], target .. ": here visible")
    S:SkipZone(1415)
    v = Visible(O)
    Check(not v["Src:vendor:1415"] and v["Src:recipe:55:rank2"] == nil and v["Src:mail:2"] == nil and true, target .. ": zone skip hides here")
    mapID = 1519; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    Check(Visible(O)["Src:vendor:1519"], target .. ": other zone still shown")
    Check(root.zonesBlocked[1415] == nil, target .. ": zone skip not persisted")
    -- Permanent block.
    S:BlockZone(1519, "Orgrimmar")
    Check(not Visible(O)["Src:vendor:1519"] and root.zonesBlocked[1519].label == "Orgrimmar", target .. ": zone block persisted and applied")
    Check(S:BlockZone("x") == nil and S:SkipZone(nil) == nil, target .. ": invalid zone refused")

    -- Disable interest.
    Check(S:DisableInterest("Src:mail") and not I:IsEnabled("Src:mail"), target .. ": disable interest")
    for id in pairs(Visible(O)) do Check(not id:find("Src:mail", 1, true), target .. ": disabled interest hidden") end

    -- List everything.
    local list = S:List()
    Check(#list.ignored == 1 and list.ignored[1].key == "learn:recipe:55", target .. ": list ignored")
    local snoozedKeys = {}
    for _, row in ipairs(list.snoozed) do snoozedKeys[row.key] = row end
    Check(snoozedKeys["collect:Src:mail:1"].duration == "session" and snoozedKeys["collect:Src:mail:2"].untilAt, target .. ": list snoozed")
    local zones = {}
    for _, row in ipairs(list.zones) do zones[row.uiMapID] = row end
    Check(zones[1415] and zones[1415].permanent == false and zones[1519].permanent == true, target .. ": list zones")
    Check(#list.interests == 1 and list.interests[1].interestID == "Src:mail" and list.interests[1].title == "Mail", target .. ": list disabled interests")

    -- Restore each.
    Check(S:Restore("ignored", "learn:recipe:55") and Visible(O)["Src:recipe:55:rank2"], target .. ": restore ignored")
    Check(S:Restore("zone", 1519) and Visible(O)["Src:vendor:1519"], target .. ": restore zone block")
    Check(S:Restore("interest", "Src:mail") and I:IsEnabled("Src:mail"), target .. ": restore interest")
    hub.run(1)
    Check(Visible(O)["Src:mail:2"] == nil and Visible(O)["Src:mail:1"] == nil, target .. ": snoozes still apply after interest restore")
    Check(S:Restore("snoozed", "collect:Src:mail:1") and S:Restore("snoozed", "collect:Src:mail:2"), target .. ": restore snoozes")
    Check(Visible(O)["Src:mail:1"] and Visible(O)["Src:mail:2"], target .. ": snoozed items back")
    Check(S:Restore("ignored", "nope") == nil and S:Restore("bogus", "x") == nil, target .. ": restore validates")
    Check(S:Restore("zone", 1415) and not S.zoneSkips[1415], target .. ": restore session zone skip")

    -- Session reset: session snooze and zone skip clear, persisted layers stay.
    S:Snooze(mail1, "session"); S:SkipZone(1519); S:BlockZone(2000)
    S:ResetSession()
    Check(not S.session["collect:Src:mail:1"] and not S.zoneSkips[1519] and root.zonesBlocked[2000], target .. ": new session clears session layers")

    -- Account level: survives a reload of the same target store (characters share it).
    S:Ignore({ id = "x", kind = "buy", title = "X" })
    local saved = env[hub.sv]
    local second = H.Boot(target, { saved = saved, guid = "Player-Other-2" })
    Check(second.addon.Snooze:IsHidden({ id = "x", kind = "buy" }, {}) == "ignored", target .. ": ignore shared across characters")
    Check(second.addon.Snooze:IsZoneHidden(2000) and not second.addon.Snooze:IsZoneHidden(1519), target .. ": permanent block kept, session skip gone")

    -- 7-day cleanup: ignore entries not seen for 7 days; expired snoozes.
    local sroot = saved.snooze
    local now = second.server
    sroot.ignored["buy:stale"] = { at = now - 8 * 86400, seenAt = now - 8 * 86400 }
    sroot.ignored["buy:recent"] = { at = now - 8 * 86400, seenAt = now - 2 * 86400 }
    sroot.snoozed["buy:old"] = { untilAt = now - 1 }
    sroot.snoozed["buy:live"] = { untilAt = now + 100 }
    local removed = second.addon.Snooze:Cleanup()
    Check(removed == 2 and sroot.ignored["buy:stale"] == nil and sroot.ignored["buy:recent"] and sroot.snoozed["buy:old"] == nil and sroot.snoozed["buy:live"],
        target .. ": 7-day cleanup removes only stale entries")
    -- Seeing an ignored opportunity refreshes its age (hourly write).
    sroot.ignored["buy:seen"] = { at = now - 6 * 86400, seenAt = now - 6 * 86400 }
    second.addon.Snooze:IsHidden({ id = "seen", kind = "buy" }, {})
    Check(sroot.ignored["buy:seen"].seenAt == now, target .. ": seen refreshes the cleanup clock")
    -- Cleanup runs at startup.
    sroot.ignored["buy:stale2"] = { at = now - 30 * 86400, seenAt = now - 30 * 86400 }
    local third = H.Boot(target, { saved = saved })
    Check(saved.snooze.ignored["buy:stale2"] == nil and third.addon.initialized, target .. ": cleanup on login")
end

C.Done()
