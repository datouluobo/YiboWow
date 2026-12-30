local Core = _G.YiboCore
-- Secondary profession columns known on this target (Forever has no
-- archaeology). The native page has five secondary slots; professions beyond
-- this list are discovered from captured skill-line IDs at runtime.
Core._private.secondaryProfessions = {
    { field = "character.fishing", skillLine = 356, feature = "profession.fishing", titleKey = "CORE.FISHING", order = 80 },
    { field = "character.cooking", skillLine = 185, feature = "profession.cooking", titleKey = "CORE.COOKING", order = 90 },
    { field = "character.first-aid", skillLine = 129, feature = "profession.first-aid", titleKey = "CORE.FIRST_AID", order = 100 },
}
-- This target's professions use authoritative skillLineID, not historical slot meanings.
Core._private.professionSlotIDs = {}

local function Now() return (GetServerTime and GetServerTime()) or time() end
local buffs = { "dragon", "faction", "bag" }
local labels = { dragon = "ARCHIVE.DRAGON", faction = "ARCHIVE.FACTION_BUFF", bag = "ARCHIVE.BAG_BUFF" }
local inWorld = false

-- Keep absolute deadlines only during play. World teardown may already have
-- cleared the unit; convert the last observations once, without rescanning.
Core.DataDomains:Register("YiboCore", {
    id = "archive-buffs", version = 1,
    events = { PLAYER_ENTERING_WORLD = true, PLAYER_LEAVING_WORLD = true, PLAYER_LOGOUT = true },
    Collect = function(context)
        if context.reason == "PLAYER_ENTERING_WORLD" or context.reason == "character-ready" then
            inWorld = true
            return Core._private.ReadArchiveBuffs(Now())
        end
        local saved = Core.DomainStore:Get(context.characterID, "archive-buffs")
        if not saved then return nil, "not-yet-scanned" end
        local data, now = saved.data, Now()
        if context.reason == "PLAYER_LEAVING_WORLD" or context.reason == "PLAYER_LOGOUT" then
            inWorld = false
            for _, key in ipairs(buffs) do
                local aura = data[key]
                if aura and aura.expiresAt then
                    aura.remaining, aura.expiresAt = aura.expiresAt - now, nil
                    if aura.remaining <= 0 then data[key] = false end
                end
            end
        end
        return data, saved.state
    end,
})
Core.Events:Register("UNIT_AURA", Core.Fields, function()
    if not inWorld or Core._private.currentEvent[1] ~= "player" then return end
    Core.Rested:RefreshTent()
    local id = Core.Characters:GetCurrentID()
    if id then
        Core._private.CommitCollectedDomain(id, "archive-buffs", Core._private.ReadArchiveBuffs(Now()),
            "known", { reason = "UNIT_AURA" })
    end
end)

Core.DataDomains:Register("YiboCore", {
    id = "time-played", version = 1, events = { TIME_PLAYED_MSG = true },
    Collect = function(context)
        local event = Core._private.currentEvent
        local total, level = event[1], event[2]
        if context.reason ~= "TIME_PLAYED_MSG" or type(total) ~= "number" or type(level) ~= "number"
            or not (level >= 0 and total >= level and total < math.huge) then return nil, "unavailable" end
        return { total = total, level = level, at = Now() }
    end,
})

local function Duration(seconds)
    local days, hours = math.floor(seconds / 86400), math.floor(seconds / 3600) % 24
    if days > 0 then return Core:Text("ARCHIVE.DAYS_HOURS", days, hours) end
    return Core:Text("ARCHIVE.HOURS_MINUTES", hours, math.floor(seconds / 60) % 60)
end

local function Remaining(aura, live)
    if live and aura.expiresAt then return aura.expiresAt - Now() end
    return aura.remaining
end

function Core._private.RegisterArchiveStatus(register, readRest, tentTooltip)
    register({ id = "character.time-played", consumer = "character-archive", domain = "time-played",
        titleKey = "ARCHIVE.PLAYED", order = 110, width = 78, defaultVisible = true, defaultPreviewVisible = false,
        Read = function(_, data) return data and data.at and data end,
        Format = function(data) return data and Duration(data.total) or "—" end,
        GetTooltip = function(data)
            return { Core:Text("ARCHIVE.PLAYED_LEVEL", Duration(data.level)),
                Core:Text("CORE.RESTED_TOOLTIP_RECORDED", date("%Y-%m-%d %H:%M", data.at)) }
        end })

    register({ id = "character.resting", consumer = "character-archive", domain = "rested", requires = "rested-xp",
        titleKey = "ARCHIVE.STATUS", order = 46, width = 48, defaultVisible = true, defaultPreviewVisible = false,
        Read = function(character, data)
            local domain = character.domains and character.domains["archive-buffs"]
            if not data and not domain then return nil end
            local live = character.id == Core.Characters:GetCurrentID()
            local value = readRest(character, data) or { state = live and "live" or "last", data = data or {} }
            value.buffs = domain and domain.state == "known" and Core.Defaults:Copy(domain.data) or {}
            return value
        end,
        Format = function(value)
            if not value then return "?" end
            if value.resting or value.data.tentDebuffIcon and (not value.data.tentDebuffExpiresAt or value.data.tentDebuffExpiresAt > Now()) then return "" end
            local unknown = value.data.tentDebuffIcon == nil
            for _, key in ipairs(buffs) do
                local aura = value.buffs[key]
                if aura and (Remaining(aura, value.state == "live") or 1) > 0 then return "" end
                if aura == nil then unknown = true end
            end
            return unknown and "?" or "—"
        end,
        GetTrailingIcons = function(value)
            if not value then return end
            local data = value.data
            local tent = not data.tentDebuffExpiresAt or data.tentDebuffExpiresAt > Now()
            local icons = { value.resting and Core.Rested.REST_ICON or nil, tent and data.tentDebuffIcon or nil }
            -- Preserve the aligned tent slot, but don't reserve missing
            -- effects ahead of buffs when no tent is visible.
            local count = icons[2] and 2 or icons[1] and 1 or 0
            for _, key in ipairs(buffs) do
                local aura = value.buffs and value.buffs[key]
                if aura and (Remaining(aura, value.state == "live") or 1) > 0 then
                    count = count + 1
                    icons[count] = aura.icon
                end
            end
            return unpack(icons, 1, count)
        end,
        GetTooltip = function(value, character)
            local lines, refresh = tentTooltip(value, character)
            if not value.buffs then return lines, refresh end
            lines = lines or {}
            local live = value.state == "live"
            if #lines == 0 then
                lines[1] = Core:Text("ARCHIVE.TENT", Core:Text(value.data.tentDebuffIcon == nil and "CORE.UNKNOWN" or "ARCHIVE.ABSENT"))
            end
            if value.resting then lines[#lines + 1] = Core:Text(live and "CORE.RESTED_TOOLTIP_RESTING" or "CORE.RESTED_TOOLTIP_WAS_RESTING") end
            for _, key in ipairs(buffs) do
                local aura = value.buffs[key]
                local seconds = aura and Remaining(aura, live)
                local detail = Core:Text(aura == nil and "CORE.UNKNOWN" or "ARCHIVE.ABSENT")
                local label = labels[key]
                if aura and (not seconds or seconds > 0) then
                    if key == "faction" then label = aura.spellID == 460939 and "ARCHIVE.ALLIANCE" or "ARCHIVE.HORDE" end
                    detail = seconds and Core:Text(live and "CORE.RESTED_TENT_TIME_LIVE" or "CORE.RESTED_TENT_TIME_RECORDED",
                        math.floor(seconds / 60), seconds % 60) or Core:Text("ARCHIVE.DURATION_UNKNOWN")
                    if aura.stacks then detail = Core:Text("ARCHIVE.STACKS", detail, aura.stacks) end
                    if seconds and live then refresh = refresh or 1 end
                end
                lines[#lines + 1] = Core:Text("ARCHIVE.EFFECT", Core:Text(label), detail)
            end
            lines[#lines + 1] = Core:Text("ARCHIVE.BUFF_SCOPE")
            return lines, refresh
        end })
end
