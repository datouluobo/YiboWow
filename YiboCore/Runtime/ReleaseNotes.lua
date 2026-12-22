-- Player release notes (Docs/玩家更新说明规范.md §4.3, §5).
-- Each addon package delivers generated data through the global table
-- `YiboReleaseNotes[addonName]`; this module only reads it.  It is internal
-- to Core: no capability, no public API, no dependency for business addons.
local Core = _G.YiboCore

local ReleaseNotes = {}
Core._private.ReleaseNotes = ReleaseNotes

local SUPPORTED_FORMAT = 1
local MAX_RELEASES = 5
local SHOW_DELAY = 5
local SECTIONS = { "added", "improved", "fixed" }
ReleaseNotes.MAX_RELEASES = MAX_RELEASES
ReleaseNotes.SHOW_DELAY = SHOW_DELAY
ReleaseNotes.SECTIONS = SECTIONS

-- "1.9.1-api1" -> { 1, 9, 1 }.  Only major.minor.patch count; missing
-- segments are 0; anything after the numeric prefix is a suffix.
function ReleaseNotes.ParseVersion(value)
    if type(value) ~= "string" then return nil end
    local numeric = value:match("^%s*[vV]?(%d+[%.%d]*)")
    if not numeric then return nil end
    local parts = {}
    for segment in numeric:gmatch("%d+") do
        if #parts < 3 then parts[#parts + 1] = tonumber(segment) end
    end
    for index = #parts + 1, 3 do parts[index] = 0 end
    return parts
end

function ReleaseNotes.CompareVersions(left, right)
    for index = 1, 3 do
        if left[index] ~= right[index] then return left[index] < right[index] and -1 or 1 end
    end
    return 0
end

local function NonEmpty(value)
    return type(value) == "string" and value:match("%S") ~= nil
end

-- One localized text: zh and en are required by the source format, but a
-- runtime entry is usable while at least one of them is present.
local function NormalizeText(value)
    if type(value) ~= "table" then return nil end
    local text = { zh = NonEmpty(value.zh) and value.zh or nil, en = NonEmpty(value.en) and value.en or nil,
        zhTW = NonEmpty(value.zhTW) and value.zhTW or nil }
    if not text.zh and not text.en then return nil end
    return text
end

local function NormalizeRelease(release, current)
    if type(release) ~= "table" then return nil end
    local parsed = ReleaseNotes.ParseVersion(release.version)
    if not parsed or ReleaseNotes.CompareVersions(parsed, current) > 0 then return nil end
    local result = { version = release.version, parsed = parsed,
        date = NonEmpty(release.date) and release.date or nil, notice = NormalizeText(release.notice) }
    local hasContent = result.notice ~= nil
    for _, section in ipairs(SECTIONS) do
        local items = {}
        if type(release[section]) == "table" then
            for _, item in ipairs(release[section]) do
                local text = NormalizeText(item)
                if text then items[#items + 1] = text end
            end
        end
        if #items > 0 then result[section] = items; hasContent = true end
    end
    return hasContent and result or nil
end

local function NormalizeAddon(name, data, targetID)
    if type(name) ~= "string" or name == "" or type(data) ~= "table" then return nil end
    if data.format ~= SUPPORTED_FORMAT or data.target ~= targetID then return nil end
    local current = ReleaseNotes.ParseVersion(data.current)
    if not current or type(data.releases) ~= "table" then return nil end
    local releases, seen = {}, {}
    for _, release in ipairs(data.releases) do
        local normalized = NormalizeRelease(release, current)
        local key = normalized and table.concat(normalized.parsed, ".")
        if normalized and not seen[key] then
            seen[key] = true
            releases[#releases + 1] = normalized
        end
    end
    table.sort(releases, function(left, right) return ReleaseNotes.CompareVersions(left.parsed, right.parsed) > 0 end)
    for index = #releases, MAX_RELEASES + 1, -1 do releases[index] = nil end
    return { name = name, current = data.current, parsed = current, releases = releases }
end

-- Valid entries for this Core target.  A malformed addon entry is skipped
-- without affecting the others.
function ReleaseNotes.Collect(source, targetID)
    local entries = {}
    if type(source) ~= "table" or type(targetID) ~= "string" then return entries end
    for name, data in pairs(source) do
        local ok, entry = pcall(NormalizeAddon, name, data, targetID)
        if ok and entry then entries[#entries + 1] = entry end
    end
    table.sort(entries, function(left, right) return left.name < right.name end)
    return entries
end

-- Spec §5.1.  Pure: returns what to show and which records to write.
-- seen: addonName -> version string; fresh: Core had no store before start.
--   show:   groups to display { name, current, releases }
--   shown:  records written when the popup appears
--   silent: records written without a popup
function ReleaseNotes.Decide(entries, seen, fresh)
    seen = type(seen) == "table" and seen or {}
    local firstUse = next(seen) == nil
    local show, silent, shown = {}, {}, {}
    for _, entry in ipairs(entries) do
        local previous = ReleaseNotes.ParseVersion(seen[entry.name])
        -- nil = no popup for this addon; otherwise releases newer than `floor`
        -- (or exactly the current version on first use).
        local releases
        if fresh then
            releases = nil                                  -- fresh install
        elseif firstUse then
            releases = {}                                   -- first time this feature runs
            for _, release in ipairs(entry.releases) do
                if ReleaseNotes.CompareVersions(release.parsed, entry.parsed) == 0 then releases[#releases + 1] = release end
            end
        elseif not previous then
            releases = nil                                  -- newly installed addon
        elseif ReleaseNotes.CompareVersions(entry.parsed, previous) > 0 then
            releases = {}                                   -- upgrade: (seen, current]
            for _, release in ipairs(entry.releases) do
                if ReleaseNotes.CompareVersions(release.parsed, previous) > 0 then releases[#releases + 1] = release end
            end
        elseif seen[entry.name] == entry.current then
            releases = false                                -- unchanged: nothing to write
        end                                                 -- else downgrade / same numbers: record silently
        if releases and #releases > 0 then
            show[#show + 1] = { name = entry.name, current = entry.current, releases = releases }
            shown[entry.name] = entry.current
        elseif releases ~= false then
            silent[entry.name] = entry.current
        end
    end
    return { show = show, silent = silent, shown = shown }
end

-- Text in the session language, falling back to the other language.
-- zhTW is optional and only preferred on a Traditional Chinese client.
function ReleaseNotes.PickText(text)
    if type(text) ~= "table" then return "" end
    local language = Core.Locale:GetLanguage()
    if language == "zh" then
        local client = GetLocale and GetLocale()
        if client == "zhTW" and text.zhTW then return text.zhTW end
        return text.zh or text.en or ""
    end
    return text.en or text.zh or ""
end

local function FindCatalogAddon(name)
    for _, addon in ipairs(Core.AddonCatalog or {}) do
        if addon.name == name or addon.installName == name then return addon end
    end
end

function ReleaseNotes.GetDisplayName(name)
    local addon = name ~= Core.NAME and FindCatalogAddon(name)
    return addon and addon.title or name
end

-- Core first, other addons by display name (spec §5.2).
function ReleaseNotes.SortGroups(groups)
    for _, group in ipairs(groups) do group.displayName = ReleaseNotes.GetDisplayName(group.name) end
    table.sort(groups, function(left, right)
        if (left.name == Core.NAME) ~= (right.name == Core.NAME) then return left.name == Core.NAME end
        local leftName, rightName = left.displayName:lower(), right.displayName:lower()
        if leftName ~= rightName then return leftName < rightName end
        return left.name < right.name
    end)
    return groups
end

local function TargetID()
    local target = Core._private.target
    return target and target.id
end

function ReleaseNotes:GetEntries()
    return self.Collect(_G.YiboReleaseNotes, TargetID())
end

-- Everything bundled with the installed packages, regardless of seen state.
function ReleaseNotes:GetAllGroups()
    local groups = {}
    for _, entry in ipairs(self:GetEntries()) do
        if #entry.releases > 0 then
            groups[#groups + 1] = { name = entry.name, current = entry.current, releases = entry.releases }
        end
    end
    return self.SortGroups(groups)
end

-- Account-wide records live in this target's Core store; malformed values
-- are replaced instead of rejecting the store.
function ReleaseNotes:GetStore()
    local db = Core.Database and Core.Database:GetDB()
    if not db then return nil end
    if type(db.releaseNotes) ~= "table" then db.releaseNotes = {} end
    local store = db.releaseNotes
    if type(store.seen) ~= "table" then store.seen = {} end
    for name, version in pairs(store.seen) do
        if type(name) ~= "string" or type(version) ~= "string" then store.seen[name] = nil end
    end
    return store
end

local function Record(store, versions)
    for name, version in pairs(versions) do store.seen[name] = version end
end

-- Runs once per session.  Without a popup the records are written at once.
-- With a popup, every record of this decision is written when it appears,
-- so a session that ends before then (e.g. still in combat) re-evaluates
-- the same situation next login.
function ReleaseNotes:Evaluate()
    if self.evaluated then return self.pending end
    local store = self:GetStore()
    if not store then return nil end
    self.evaluated = true
    local fresh = Core.Database.freshInstall == true
    local decision = self.Decide(self:GetEntries(), store.seen, fresh)
    if #decision.show == 0 then
        Record(store, decision.silent)
        return nil
    end
    local records = {}
    for name, version in pairs(decision.silent) do records[name] = version end
    for name, version in pairs(decision.shown) do records[name] = version end
    self.pending = { groups = self.SortGroups(decision.show), records = records }
    return self.pending
end

function ReleaseNotes:TryShow()
    local pending = self.pending
    if not pending then return false end
    if Core.Client:IsInCombat() then
        self.waitingForCombat = true
        return false
    end
    self.waitingForCombat = nil
    local popup = Core.ReleaseNotesPopup
    if not popup or not popup:Show(pending.groups) then return false end
    self.pending = nil
    local store = self:GetStore()
    if store then Record(store, pending.records) end
    return true
end

-- Errors in this optional feature must never reach the lifecycle dispatcher
-- or chat; the last one is kept for diagnostics.
local function Guarded(method)
    return function(self)
        local ok, err = pcall(method, self)
        if not ok then self.lastError = tostring(err) end
    end
end

ReleaseNotes.OnEnteringWorld = function(self)
    if self.scheduled then return end
    self.scheduled = true
    local Run = Guarded(function(notes) if notes:Evaluate() then notes:TryShow() end end)
    if C_Timer and C_Timer.After then C_Timer.After(SHOW_DELAY, function() Run(self) end) else Run(self) end
end

Core.Events:Register("PLAYER_ENTERING_WORLD", ReleaseNotes, function(self) self:OnEnteringWorld() end)
Core.Events:Register("PLAYER_REGEN_ENABLED", ReleaseNotes, Guarded(function(self)
    if self.waitingForCombat then self:TryShow() end
end))
