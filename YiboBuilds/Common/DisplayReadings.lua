local Addon = _G.YiboBuilds
local Monitor = Addon.StatMonitor
local provider = "YiboBuilds:readings"
local layouts = {
    caster = { "spell", "castSpeed", "spellCrit", "spellHit", "mastery", "level" },
    healer = { "healing", "castSpeed", "spellCrit", "mp5", "mastery", "level" },
    tank = { "block", "dodge", "parry", "mastery", "expertise", "level" },
    melee = { "attack", "speed", "crit", "hit", "expertise", "level" },
    ranged = { "ranged", "rangedSpeed", "rangedCrit", "rangedHit", "expertise", "level" },
    mixed = { "spell", "attack", "spellCrit", "crit", "mp5", "level" },
}
local percent = { block = true, dodge = true, parry = true,
    castSpeed = true, speed = true, rangedSpeed = true, crit = true,
    spellCrit = true, rangedCrit = true, expertise = true, mastery = true }
local fields = { "spell", "healing", "attack", "ranged", "castSpeed", "speed", "rangedSpeed",
    "spellCrit", "crit", "rangedCrit", "spellHit", "hit", "rangedHit", "expertise", "mp5", "level", "mastery" }
for _, field in ipairs(Monitor.extraFields or {}) do fields[#fields + 1] = field end
local accuracy = { accuracy = "hit", rangedAccuracy = "rangedHit", spellAccuracy = "spellHit" }
local hits = { spellHit = true, hit = true, rangedHit = true }
for _, key in ipairs({ "spellHit", "hit", "rangedHit" }) do
    percent[key .. "Total"], percent[key .. "Bonus"] = true, true
end

local function HitField(row, key)
    if row and row.values[key .. "Total"] then return key .. "Total" end
    if row and row.values[key .. "Bonus"] then return key .. "Bonus" end
end

local function AutoField(row, slot)
    local field = (layouts[row and row.profile] or layouts.mixed)[slot]
    return hits[field] and HitField(row, field) or field
end

function Monitor:LabelsChanged(previous, row)
    for field in pairs(hits) do
        if HitField(previous, field) ~= HitField(row, field) then return true end
    end
    return false
end

local known = {}
for _, key in ipairs(fields) do known[key] = true end

local function Snapshot(id)
    if id == Monitor.currentID then return Monitor.live, "ok" end
    local history = Monitor:History(id)
    local row = history and history.entries[history.active]
    if type(row) == "table" and type(row.values) == "table" and type(row.observedAt) == "number" then
        return row, "stale"
    end
end

local function Resolve(ref)
    if type(ref) ~= "table" or ref.providerID ~= provider or ref.variant or type(ref.scope) ~= "table"
        or ref.scope.kind ~= "character" or type(ref.scope.characterID) ~= "string" then return end
    local row, status = Snapshot(ref.scope.characterID)
    if ref.itemType == "stat" and known[ref.objectID] then
        local key = accuracy[ref.objectID]
        if key then
            return HitField(row, key) or key .. "Total", row, status
        end
        return ref.objectID, row, status
    end
    if ref.itemType == "auto" and type(ref.objectID) == "number" then
        return AutoField(row, ref.objectID), row, status
    end
end

local shortKeys = {
    castSpeed = "haste", speed = "haste", rangedSpeed = "haste", expertise = "precision",
    spellCrit = "critical", crit = "critical", rangedCrit = "critical",
}

local function Label(field, slot, profile)
    local name = Addon:T("STATS." .. field)
    local short = name
    if slot or Monitor.defaults then
        if field == "attack" or field == "ranged" then short = Addon:T("STATS.ap")
        elseif shortKeys[field] and profile ~= "mixed" and profile then short = Addon:T("STATS." .. shortKeys[field])
        elseif field:match("Total$") then short = Addon:T("STATS.total")
        elseif field:match("Bonus$") then short = Addon:T("STATS.bonus") end
    end
    return { title = slot and Addon:T("STATS.SLOT", slot, name) or name, shortTitle = slot and short or name,
        templateTitle = short ~= name and short or nil,
        group = Addon:T(slot and "STATS.AUTO" or "STATS.FIXED"), providerTitle = Addon:T("STATS.TITLE") }
end

local function Search(request)
    local rows, count = {}, 0
    local query = string.lower(request.query or "")
    local limit = math.max(1, math.min(50, math.floor(tonumber(request.limit) or 50)))
    local offset = math.max(0, math.floor(tonumber(request.cursor) or 0))
    local function Offer(scope, field, slot, profile, resolved)
        local label = Label(resolved or (accuracy[field] and (accuracy[field] .. "Total")) or field, slot, profile)
        local text = table.concat({ label.title, label.group, label.providerTitle, field }, " ")
        if not string.lower(text):find(query, 1, true) then return end
        count = count + 1
        if count <= offset or #rows >= limit then return end
        label.ref = { providerID = provider, itemType = slot and "auto" or "stat", objectID = slot or field, scope = scope }
        rows[#rows + 1] = label
    end
    local function List(scope, row)
        if not request.profileKey then
            for slot in ipairs(layouts.mixed) do Offer(scope, AutoField(row, slot), slot, row and row.profile) end
        end
        for _, field in ipairs(fields) do
            if not Monitor.Offers or not row or Monitor:Offers(field, row.key) then
                local key = accuracy[field]
                Offer(scope, field, nil, row and row.profile, key and HitField(row, key))
            end
        end
    end
    local kinds = request.scopeKinds
    local function Wanted(kind)
        if not kinds or kinds[kind] then return true end
        for _, k in ipairs(kinds) do if k == kind then return true end end
    end
    if request.characterIDs and #request.characterIDs > 0 then
        if Wanted("character") then
            for _, id in ipairs(request.characterIDs) do
                if Addon.Core.Characters:Get(id, { identityOnly = true }) then
                    List({ kind = "character", characterID = id }, Snapshot(id))
                end
            end
        end
    elseif Wanted("current") then List({ kind = "current" }, Monitor.live) end
    return { rows = rows, nextCursor = count > offset + limit and offset + limit or nil }
end

local function Describe(request)
    local items = {}
    for i, ref in ipairs(request.refs) do
        local field, row = Resolve(ref)
        items[i] = field and Label(field, ref.itemType == "auto" and ref.objectID, row and row.profile) or { gone = true }
    end
    return { items = items }
end

local function Read(request)
    local readings = {}
    for i, ref in ipairs(request.refs) do
        local field, row, status = Resolve(ref)
        local value = field and row and row.values[field]
        if type(value) == "number" then
            local format = percent[field] and "%.2f%%" or (field == "level" and "%.1f" or "%.0f")
            local retained = row.stale and row.stale[field]
            readings[i] = { status = retained and "stale" or status, kind = "text",
                text = string.format(format, value), observedAt = retained or row.observedAt }
        else readings[i] = { status = field and "unrecorded" or "notApplicable" } end
    end
    return { readings = readings }
end

function Monitor:Changed(id, labels)
    if self.ref then
        Addon.Core.Contracts:NotifyChanged(Addon.NAME, self.ref, { reason = "stats-updated", characterIDs = { id }, labels = labels })
    end
end

local function FrameTemplate(request)
    local refs = {}
    for slot in ipairs(layouts.mixed) do
        refs[slot] = { providerID = provider, itemType = "auto", objectID = slot, scope = { kind = "current" } }
    end
    local data = { name = Addon:T("STATS.TITLE"), refs = refs }
    local key = Monitor.live and Monitor.live.key
    local list = request and request.profiles and Monitor.defaults and Monitor.defaults[key]
    if list then
        data.profileKey = tostring(key)
        data.profileName = Addon:T("STATS.PROFILE", Monitor.specName)
        data.legacyRefs, data.refs = refs, {}
        for i, field in ipairs(list) do
            data.refs[i] = { providerID = provider, itemType = "stat", objectID = field, scope = { kind = "current" } }
        end
    end
    return data
end

function Monitor:RegisterProvider()
    if self.ref then return end
    local core = Addon.Core
    if core:CheckAPIVersion(16) and core:HasCapability("floating-display", 1)
        and core:HasCapability("business-providers", 1) and core.Contracts
        and core.Contracts.Register and core.Contracts.NotifyChanged then
        self.ref = core.Contracts:Register(Addon.NAME, { name = "display.readings", kind = "provider", providerID = provider,
            version = { major = 1, minor = 1 },
            methods = { Search = Search, Describe = Describe, Read = Read, FrameTemplate = FrameTemplate } })
    end
    if not self.ref then Addon:Print(Addon:T("STATS.UPGRADE")) end
end
