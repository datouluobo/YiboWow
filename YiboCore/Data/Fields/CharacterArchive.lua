local Core = _G.YiboCore

local function Profile(character) return character and character.profile or {} end

function Core._private.FormatArchiveLocation(character, data, subZoneColor)
    local location = data and data.zone and data or Profile(character)
    local zone, subZone = location.zone, location.subZone
    if not zone or zone == "" then return nil end
    if subZone and subZone ~= "" and zone ~= subZone then
        if subZoneColor then subZone = subZoneColor .. subZone .. "|r" end
        return Core:Text("ARCHIVE.LOCATION_WITH_SUBZONE", zone, subZone)
    end
    return zone
end
local function Profession(character, data, slot, skillLine, state)
    local profile = data or Profile(character)
    if state ~= "known" and (not data or (data.professions == nil and data.primaryProfessions == nil)) then
        profile = Profile(character)
    end
    if slot then
        if profile.primaryProfessions then return profile.primaryProfessions[slot] end
        if profile.skillLineIDsAuthoritative then return nil end
        local hasSlots = false
        for _, item in ipairs(profile.professions or {}) do
            if item.slot ~= nil then
                hasSlots = true
                if tonumber(item.slot) == slot then return item end
            end
        end
        if hasSlots then return nil end
        return profile.professions and profile.professions[slot]
    end
    for _, item in ipairs(profile.professions or {}) do
        if item.id == skillLine or (not profile.skillLineIDsAuthoritative and (Core._private.professionSlotIDs or {})[tonumber(item.slot)] == skillLine) then return item end
    end
end
local function ProfessionValue(slot, skillLine)
    return function(character, data, state) return Profession(character, data, slot, skillLine, state) end
end
local function ProfessionFormat(value) return value and tostring(value.skillLevel or "?") or "—" end
local function ProfessionIcon(value) return value and value.icon end
local function ProfessionTooltip(value)
    local lines = { value.name }
    if value.skillLineName and value.skillLineName ~= value.name then lines[#lines + 1] = value.skillLineName end
    if value.skillLevel and value.maxSkillLevel then
        lines[#lines + 1] = Core:Text("ARCHIVE.PROFESSION_SKILL", value.skillLevel, value.maxSkillLevel)
    end
    return lines
end

local function Register(definition)
    -- Target manifests load only the domains whose collection is implemented;
    -- `requires` (target features) drops fields this client does not have.
    if not Core.DataDomains._definitions[definition.domain] then return end
    if definition.titleKey then definition.title = Core:Text(definition.titleKey) end
    local entry, reason = Core.Fields:Register("YiboCore", definition)
    if not entry then
        assert(reason == "target-unsupported", reason)
        return
    end
    if definition.titleKey then Core.Locale:BindText(entry, "title", definition.titleKey) end
    return entry
end

Register({ id = "character.identity", consumer = "character-archive", domain = "identity", titleKey = "CORE.CHARACTER", order = 10, width = 210, maxWidth = 260, defaultVisible = true, defaultPreviewVisible = true,
    Read = function(character) return character end, Format = function(value) return value and Core.Characters:DisplayName(value, { realmMode = "full" }) or "—" end,
    GetTooltip = function(character)
        local domain = character.domains and character.domains.identity
        local data = domain and domain.data or {}
        local lines = { Core.Characters:DisplayName(character, { realmMode = "full" }) }
        local faction = data.faction or character.faction
        if faction == "Alliance" then faction = Core:Text("FRIENDS.ALLIANCE")
        elseif faction == "Horde" then faction = Core:Text("FRIENDS.HORDE") end
        if faction then lines[#lines + 1] = Core:Text("ARCHIVE.IDENTITY_FACTION", faction) end
        local guild = data.guild or Profile(character).guild
        if guild then lines[#lines + 1] = Core:Text("ARCHIVE.IDENTITY_GUILD", guild) end
        local lastSeen = tonumber(character.lastSeenAt)
        if character.id ~= Core.Characters:GetCurrentID() and lastSeen and lastSeen > 0 then
            lines[#lines + 1] = Core:Text("ARCHIVE.IDENTITY_LAST_SEEN", date("%Y-%m-%d %H:%M", lastSeen))
        end
        return lines
    end,
    GetColor = function(_, character) local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[character.class or ""]; return color and { color.r, color.g, color.b } end })
-- Race portraits carry both race and sex; atlas availability is checked on the
-- current client because not every target ships every race portrait.
Register({ id = "character.appearance", consumer = "character-archive", domain = "identity", titleKey = "ARCHIVE.APPEARANCE", order = 15, width = 52, defaultVisible = true, defaultPreviewVisible = true,
    Read = function(character, data) return { class = character.class, race = data and data.race or character.race,
        raceFile = data and data.raceFile, sex = data and data.sex or character.sex } end,
    Format = function(value)
        local icons = {}
        if value.raceFile and (value.sex == 2 or value.sex == 3) then
            local race, sex = string.lower(value.raceFile), value.sex == 2 and "male" or "female"
            local resolveAtlas = Core._private.ArchiveRaceAtlas
            local atlas = resolveAtlas and resolveAtlas(race, sex) or "raceicon128-" .. race .. "-" .. sex
            if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
                icons[#icons + 1] = "|A:" .. atlas .. ":16:16|a"
            end
        end
        if #icons == 0 then icons[1] = "?" end
        local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[value.class or ""]
        if coords then
            icons[#icons + 1] = string.format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:16:16:0:0:256:256:%d:%d:%d:%d|t",
                coords[1] * 256, coords[2] * 256, coords[3] * 256, coords[4] * 256)
        end
        if not coords then icons[#icons + 1] = "?" end
        return table.concat(icons, " ")
    end,
    GetTooltip = function(value)
        local sex = value.sex == 2 and Core:Text("ARCHIVE.MALE") or value.sex == 3 and Core:Text("ARCHIVE.FEMALE") or nil
        local classNames = value.sex == 3 and LOCALIZED_CLASS_NAMES_FEMALE or LOCALIZED_CLASS_NAMES_MALE
        local class = value.class and ((classNames and classNames[value.class]) or value.class)
        return { value.race or Core:Text("ARCHIVE.UNKNOWN_RACE"), sex or Core:Text("ARCHIVE.UNKNOWN_SEX"), class or Core:Text("ARCHIVE.UNKNOWN_CLASS") }
    end })
Register({ id = "character.level", consumer = "character-archive", domain = "identity", titleKey = "CORE.LEVEL", order = 30, width = 42, gapAfter = 12, defaultVisible = true, defaultPreviewVisible = true,
    Read = function(character) return character and character.level end,
    Format = function(value, character)
        if not value then return "" end
        local maxLevel = Core.Rested:GetMaxLevelHint()
        if value == maxLevel then return tostring(value) end
        local domain = character.domains and character.domains.rested
        local data = domain and domain.data
        if not data or data.level ~= value or not data.xp or not data.xpMax or data.xpMax <= 0 then return tostring(value) end
        return string.format("%d.%d", value, math.min(9, math.floor(data.xp * 10 / data.xpMax)))
    end })
Register({ id = "character.riding", consumer = "character-archive", domain = "riding", requires = "riding-ranks",
    titleKey = "CORE.RIDING", order = 35, width = 60, gapAfter = 12, defaultVisible = false, defaultPreviewVisible = false,
    Read = function(_, data)
        if data and (data.skillRank ~= nil or data.northrend ~= nil or data.oldWorld ~= nil
            or data.pandaria ~= nil or data.cloudSerpent ~= nil) then return data end
    end,
    Format = function(value)
        if not value or value.skillRank == nil then return "—" end
        local getName = Core._private.GetArchiveRidingRankName
        return (getName and getName(value.skillRank, true)) or tostring(value.skillRank)
    end,
    GetTooltip = function(value)
        local rank = value.skillRank
        local getName = Core._private.GetArchiveRidingRankName
        local name = rank and getName and getName(rank)
        local detail = name and Core:Text("CORE.RIDING_NAMED_RANK", name, rank)
            or rank ~= nil and tostring(rank) or Core:Text("CORE.UNKNOWN")
        local lines = { Core:Text("CORE.RIDING_DETAIL", detail) }
        if value.northrend == nil and value.oldWorld == nil and value.pandaria == nil and value.cloudSerpent == nil then return lines end
        for _, license in ipairs({
            { "northrend", "CORE.RIDING_NORTHREND" }, { "oldWorld", "CORE.RIDING_OLD_WORLD" },
            { "pandaria", "CORE.RIDING_PANDARIA" }, { "cloudSerpent", "CORE.RIDING_CLOUD_SERPENT" },
        }) do
            local learned = value[license[1]]
            local status = learned == nil and "CORE.UNKNOWN" or learned and "CORE.RIDING_LEARNED" or "CORE.RIDING_UNLEARNED"
            lines[#lines + 1] = Core:Text(license[2], Core:Text(status))
        end
        return lines
    end })

local permitStatusText = {
    learned = "CORE.RIDING_LEARNED",
    available = "CORE.RIDING_PERMIT_AVAILABLE",
    unknown = "CORE.RIDING_PERMIT_UNKNOWN",
}
Register({ id = "character.flight-permits", consumer = "character-archive", domain = "riding", requires = "riding-flight-permits",
    titleKey = "CORE.RIDING_PERMITS", order = 36, gapAfter = 12, defaultVisible = false, defaultPreviewVisible = false,
    Read = Core._private.ReadArchiveFlightPermits or function() end,
    Format = function() return "" end,
    GetTooltip = function(slot)
        return { Core:Text(slot.label, Core:Text(permitStatusText[slot.status])) }
    end })

Register({ id = "character.item-level", consumer = "character-archive", domain = "equipment", requires = "item-level", titleKey = "CORE.ITEM_LEVEL", order = 20, width = 50, gapAfter = 12, defaultVisible = true, defaultPreviewVisible = true,
    Read = function(_, data)
        -- Older snapshots could contain bag-inclusive or estimated item levels.
        return data and data.equipped == true and data.itemLevel or nil
    end,
    Format = function(value) return (value and value > 0) and string.format(value > 50 and "%.1f" or "%.0f", value) or "—" end })
Register({ id = "character.zone", consumer = "character-archive", domain = "location", titleKey = "CORE.LOCATION", order = 47, width = 110, maxWidth = 140, defaultVisible = true, defaultPreviewVisible = true,
    Read = function(character, data) return Core._private.FormatArchiveLocation(character, data) end,
    Format = function(value) return value or Core:Text("CORE.UNKNOWN_LOCATION") end })
Register({ id = "character.specialization", consumer = "character-archive", domain = "specialization", requires = "specializations",
    titleKey = "ARCHIVE.SPECIALIZATION", order = 48.5, defaultVisible = false, defaultPreviewVisible = false,
    Read = function(character, data) return data and data.specialization or Profile(character).specialization end,
    Format = function(value) return value and value.name or "—" end,
    GetIcon = function(value) return value and value.icon end })
Register({ id = "character.mythic-plus", consumer = "character-archive", domain = "mythic-plus", requires = "dungeon.mythic-plus",
    titleKey = "ARCHIVE.MYTHIC_PLUS", order = 49.1,
    Read = Core._private.ReadArchiveMythicPlus, Format = function(score) return score and string.format("%.0f", score) or "—" end })
Register({ id = "character.challenge-mode", consumer = "character-archive", domain = "challenge-mode", requires = "dungeon.challenge-mode",
    titleKey = "ARCHIVE.CHALLENGE_MODE", order = 49.1,
    Read = function(_, data) return data and data.total and data or nil end,
    Format = function(data) return data and Core:Text("ARCHIVE.CHALLENGE_COMPLETED", data.completed, data.total) or "—" end })
local function RestedDescribe(character, data)
    local rested = Core.Rested
    return rested:Describe(character, data, Core.Characters:GetCurrentID(), rested:GetMaxLevelHint())
end
local function RestedClock(at)
    local now = (GetServerTime and GetServerTime()) or time()
    local day, today = date("*t", at), date("*t", now)
    local yesterday = date("*t", now - 86400)
    local clock = date("%H:%M", at)
    if day.year == today.year and day.yday == today.yday then return Core:Text("CORE.RESTED_TODAY", clock) end
    if day.year == yesterday.year and day.yday == yesterday.yday then return Core:Text("CORE.RESTED_YESTERDAY", clock) end
    return Core:Text("CORE.RESTED_DATE", date("%m-%d", at), clock)
end

local function GetArchiveTentTooltip(value, character)
    local data = value.data
    if not data.tentDebuffIcon then return nil end
    local offline = value.state == "last"
    local lines = { Core:Text(offline and not data.tentDebuffExpiresAt and "CORE.RESTED_TENT_RECORDED" or "CORE.RESTED_TENT_ACTIVE") }
    local remaining
    if offline then
        if data.tentDebuffExpiresAt then
            remaining = data.tentDebuffExpiresAt - ((GetServerTime and GetServerTime()) or time())
            if remaining <= 0 then return nil end
        end
    else
        local icon, _, liveRemaining = Core.Client:ReadRestedTent()
        if icon == false or (liveRemaining and liveRemaining <= 0) then return nil end
        remaining = liveRemaining
    end
    if not remaining then return lines end
    local seconds = math.max(0, math.floor(remaining))
    lines[2] = Core:Text("CORE.RESTED_TENT_TIME_LIVE",
        math.floor(seconds / 60), seconds % 60)
    -- Refresh at the next displayed second boundary of the aura's own clock.
    return lines, math.max(0.05, remaining - seconds)
end

local function ReadRestedStatus(character, data)
    local descriptor = RestedDescribe(character, data)
    if descriptor.state ~= "live" and descriptor.state ~= "last" then return nil end
    descriptor.resting = Core.Rested:IsRestingDescriptor(descriptor)
    return descriptor
end

Register({ id = "character.rested-xp", consumer = "character-archive", domain = "rested", requires = "rested-xp", titleKey = "CORE.RESTED_XP", order = 45, width = 64, gapAfter = 12,
    defaultVisible = true, defaultPreviewVisible = false,
    Read = function(character, data)
        local descriptor = ReadRestedStatus(character, data)
        if not descriptor then return nil end
        descriptor.estimate = Core.Rested:EstimateOffline(descriptor)
        return descriptor
    end,
    Format = function(value)
        if not value then return "" end
        local amount = value.estimate and value.estimate.amount or value.data.restedXP
        local percent = amount * 100 / value.data.xpMax
        return Core:Text("CORE.RESTED_PERCENT", percent)
    end,
    IsApplicable = function(character) return Core.Rested:IsApplicable(RestedDescribe(character)) end,
    GetTooltip = function(value)
        if not value then return nil end
        local data = value.data
        local lines = { Core:Text("CORE.RESTED_XP"),
            Core:Text("CORE.RESTED_TOOLTIP_AMOUNT", data.restedXP, data.xpMax, data.restedXP * 100 / data.xpMax) }
        if value.state == "last" then
            local recordedAt = data.logoutAt or data.snapshotAt
            if recordedAt then lines[#lines + 1] = Core:Text("CORE.RESTED_TOOLTIP_RECORDED", RestedClock(recordedAt)) end
            lines[#lines + 1] = Core:Text(data.isResting and "CORE.RESTED_TOOLTIP_WAS_RESTING" or "CORE.RESTED_TOOLTIP_WAS_NOT_RESTING")
            if value.logoutEstimated and recordedAt then lines[#lines + 1] = Core:Text("CORE.RESTED_TOOLTIP_LOGOUT_ESTIMATED") end
            if value.estimate then
                lines[#lines + 1] = Core:Text("CORE.RESTED_TOOLTIP_ESTIMATE", value.estimate.amount, value.estimate.amount * 100 / data.xpMax)
                if value.estimate.rankUnknown then lines[#lines + 1] = Core:Text("CORE.RESTED_TOOLTIP_RANK_UNKNOWN") end
            else
                lines[#lines + 1] = Core:Text("CORE.RESTED_TOOLTIP_NO_ESTIMATE")
            end
        else
            lines[#lines + 1] = Core:Text(value.resting and "CORE.RESTED_TOOLTIP_RESTING" or "CORE.RESTED_TOOLTIP_NOT_RESTING")
        end
        return lines
    end })
if Core._private.RegisterArchiveStatus then
    Core._private.RegisterArchiveStatus(Register, ReadRestedStatus, GetArchiveTentTooltip)
else
    Register({ id = "character.resting", consumer = "character-archive", domain = "rested", requires = "rested-xp", titleKey = "CORE.CHARACTER_RESTING", order = 46, width = 48, gapAfter = 12,
        defaultVisible = true, defaultPreviewVisible = false,
        Read = ReadRestedStatus, Format = function() return "" end,
        GetTrailingIcons = function(value)
            if not value then return end
            local data = value.data
            local expired = value.state == "last" and data.tentDebuffExpiresAt
                and data.tentDebuffExpiresAt <= ((GetServerTime and GetServerTime()) or time())
            return value.resting and Core.Rested.REST_ICON or nil, not expired and data.tentDebuffIcon or nil
        end,
        IsApplicable = function(character) return Core.Rested:IsApplicable(RestedDescribe(character)) end,
        GetTooltip = GetArchiveTentTooltip })
end
Register({ id = "character.profession-primary", consumer = "character-archive", domain = "professions", titleKey = "CORE.PRIMARY_PROFESSION", order = 50, width = 92, defaultVisible = true, defaultPreviewVisible = true, Read = ProfessionValue(1), Format = ProfessionFormat, GetIcon = ProfessionIcon, GetTooltip = ProfessionTooltip })
Register({ id = "character.profession-secondary", consumer = "character-archive", domain = "professions", titleKey = "CORE.SECOND_PROFESSION", order = 60, width = 92, gapAfter = 4, defaultVisible = true, defaultPreviewVisible = true, Read = ProfessionValue(2), Format = ProfessionFormat, GetIcon = ProfessionIcon, GetTooltip = ProfessionTooltip })

-- Secondary profession columns. Which professions exist, their skill-line IDs
-- and the feature that gates each one are target data
-- (<Target>/Fields.lua `secondaryProfessions`); field IDs stay stable so saved
-- column visibility keeps working. A saved choice for a column this target
-- does not have is ignored on read (the field never registers).
local catalogued = {}
for _, profession in ipairs(Core._private.secondaryProfessions or {}) do
    catalogued[profession.skillLine] = true
    Register({ id = profession.field, consumer = "character-archive", domain = "professions", requires = profession.feature,
        titleKey = profession.titleKey, order = profession.order, width = 54,
        defaultVisible = profession.defaultVisible ~= false, defaultPreviewVisible = profession.defaultVisible ~= false,
        Read = ProfessionValue(nil, profession.skillLine), Format = ProfessionFormat, GetTooltip = ProfessionTooltip })
end

-- Targets with extra native secondary slots (Forever: 2 primary + 5 secondary)
-- can carry secondary professions that no static catalog knows. They become
-- columns from captured data: authoritative skill-line ID, native API name.
local Discovery = { fields = {}, count = 0 }
Core._private.secondaryProfessionDiscovery = Discovery
local function Discover(data)
    if type(data) ~= "table" or data.skillLineIDsAuthoritative ~= true or type(data.professions) ~= "table" then return false end
    if not Core.Target:Has("profession.extra-secondary-slots") then return false end
    local slots = Core.Target:GetProfessionSlots() or {}
    local primarySlots, added = tonumber(slots.primary) or 2, false
    for _, item in ipairs(data.professions) do
        local skillLine, slot = tonumber(item.id), tonumber(item.slot)
        if skillLine and slot and slot > primarySlots and not catalogued[skillLine] and not Discovery.fields[skillLine] then
            local title = type(item.name) == "string" and item.name ~= "" and item.name or ("#" .. skillLine)
            Discovery.count = Discovery.count + 1
            local entry = Register({ id = "character.profession." .. skillLine, consumer = "character-archive", domain = "professions",
                requires = "profession.extra-secondary-slots", title = title, order = 110 + Discovery.count, width = 54,
                defaultVisible = true, defaultPreviewVisible = false,
                Read = ProfessionValue(nil, skillLine), Format = ProfessionFormat, GetIcon = ProfessionIcon, GetTooltip = ProfessionTooltip })
            Discovery.fields[skillLine] = entry or false
            added = added or entry ~= nil
        end
    end
    return added
end
local function DiscoverAll()
    local db = Core.Database and Core.Database:GetDB()
    local added = false
    for _, record in pairs(db and db.characters and db.characters.byID or {}) do
        local domain = type(record) == "table" and type(record.domains) == "table" and record.domains.professions
        if type(domain) == "table" and Discover(domain.data) then added = true end
    end
    return added
end
Discovery.Scan = DiscoverAll
local function Announce()
    local view = Core.AccountView
    if view and view.NotifyPageChanged then view:NotifyPageChanged("characters"); view:NotifyPageChanged("settings") end
end
Core.Events:Register("CORE_READY", Discovery, function() if DiscoverAll() then Announce() end end)
Core.Events:Register("DATA_DOMAIN_UPDATED", Discovery, function(_, payload)
    if not (payload and payload.domainID == "professions") then return end
    local domain = Core.DomainStore:Get(payload.characterID, "professions")
    if domain and Discover(domain.data) then Announce() end
end)
