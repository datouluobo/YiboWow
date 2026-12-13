local _, NS = ...

-- Shared tooltip rendering: source lines, collection status line and the
-- per-tooltip signature dedupe. Every client touch point goes through the
-- target adapters loaded before this file:
--   NS.TooltipHooks   ReadUnit / ReadSpellID / UnitExists / IsAvailable / Install
--   NS.AuraTooltip    ReadBuff(unit, index)
--   NS.CollectionState Get(record, spellID) / GetJournalSpellID(mountJournalID)
--                      IsJournalSpell(spellID) (only read when the target sets
--                      NS.Target.statusWithoutCatalog)
--                      GetNativeSource(spellID) (only read when the target sets
--                      NS.Target.nativeSourceLines)
--                      GetJournalMountName(spellID) (only read when the target
--                      sets NS.Target.mountNameOnUnitHover)
NS.Tooltip = {}

local SOURCE_PRIMARY = { 0.12, 0.88, 0.44 }
local SOURCE_SECONDARY = { 0.82, 0.82, 0.82 }
-- Defensive bound for client-provided source text; real entries are short.
local MAX_NATIVE_SOURCE_LINES = 8

local function IsSupportedUnit(unit)
    return unit == "player" or unit == "target"
end

local function ClearMarker(tooltip)
    tooltip.__yiboMountsSignature = nil
    tooltip.__yiboMountsCollectionSignature = nil
    tooltip.__yiboMountsJournalTooltip = nil
end

local function IsJournalContext(tooltip, source)
    return source == "SetMountBySpellID" or tooltip.__yiboMountsJournalTooltip and true or false
end

-- Resolves the collection status line without adding it. Returns the
-- localized status word and its color, or nil when nothing is to be shown.
local function ResolveCollectionStatus(tooltip, spellID, record, source, identity)
    -- SetMountBySpellID is the Mount Journal path. The native panel already
    -- renders collection state, so do not duplicate it there.
    -- A player's own mount aura is proof that the account has the mount; the
    -- status line adds no information there and only creates noise.
    if IsJournalContext(tooltip, source) or identity == "player" then return nil end
    local settings = NS:GetSettings().collectionStatus
    if not settings then return nil end

    local signatures = tooltip.__yiboMountsCollectionSignature
    if type(signatures) == "table" and signatures[spellID] then return nil end

    local collected = NS.CollectionState:Get(record, spellID)
    if collected == nil then return nil end
    if collected and not settings.showCollected then return nil end
    if not collected and not settings.showUncollected then return nil end

    local key = collected and "COLLECTION_STATUS_COLLECTED" or "COLLECTION_STATUS_UNCOLLECTED"
    local colors = collected and { 0.16, 0.68, 0.24 } or { 0.70, 0.20, 0.20 }
    return NS:L(key), colors
end

local function AddCollectionStatus(tooltip, spellID, text, colors)
    if not text then return end
    local signatures = tooltip.__yiboMountsCollectionSignature
    if type(signatures) ~= "table" then
        signatures = {}
        tooltip.__yiboMountsCollectionSignature = signatures
    end
    tooltip:AddLine(text, colors[1], colors[2], colors[3], true)
    signatures[spellID] = true
end

local function AppendCollectionStatus(tooltip, spellID, record, source, identity)
    local text, colors = ResolveCollectionStatus(tooltip, spellID, record, source, identity)
    AddCollectionStatus(tooltip, spellID, text, colors)
end

-- Targets whose curated catalog cannot cover every mount (Forever: empty until
-- verified source evidence exists) opt in with NS.Target.statusWithoutCatalog.
-- Without the flag (Mists) an unknown spell stays silent, as before.
local function StatusWithoutCatalog()
    return NS.Target and NS.Target.statusWithoutCatalog == true
end

local function TargetFlag(name)
    return NS.Target and NS.Target[name] == true
end

local function IsJournalSpell(spellID)
    local state = NS.CollectionState
    return type(state.IsJournalSpell) == "function" and state:IsJournalSpell(spellID) == true
end

local function Trim(text)
    return (text:match("^%s*(.-)%s*$"))
end

-- Splits client source text ("|n" / newline separated, may carry color
-- codes) into trimmed non-empty lines. The text itself is kept verbatim.
local function SplitNativeSource(text)
    local lines = {}
    if type(text) ~= "string" then return lines end
    local normalized = text:gsub("||", "\1"):gsub("|n", "\n"):gsub("\r\n", "\n"):gsub("\r", "\n")
    for raw in (normalized .. "\n"):gmatch("([^\n]*)\n") do
        local line = Trim(raw:gsub("\1", "||"))
        local visible = Trim(line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
        if visible ~= "" then
            lines[#lines + 1] = line
            if #lines >= MAX_NATIVE_SOURCE_LINES then break end
        end
    end
    return lines
end

-- Native client source text for a mount without a curated record. Opt-in per
-- target (NS.Target.nativeSourceLines); the adapter returns only plain,
-- non-secret, non-empty strings. Never shown in the Mount Journal.
local function NativeSourceLines(tooltip, spellID, source)
    if not TargetFlag("nativeSourceLines") or IsJournalContext(tooltip, source) then return {} end
    local state = NS.CollectionState
    if type(state.GetNativeSource) ~= "function" then return {} end
    local ok, text = pcall(state.GetNativeSource, state, spellID)
    if not ok then return {} end
    local splitOK, lines = pcall(SplitNativeSource, text)
    return splitOK and lines or {}
end

-- Hovered-unit tooltips name only the unit, not the mount it rides. Targets
-- that cannot rely on catalog source lines to identify the mount opt in with
-- NS.Target.mountNameOnUnitHover. Link, spell and aura tooltips already show
-- the mount name and never get this line.
local function MountNameLine(spellID, source)
    if source ~= "OnTooltipSetUnit" or not TargetFlag("mountNameOnUnitHover") then return nil end
    local state = NS.CollectionState
    if type(state.GetJournalMountName) ~= "function" then return nil end
    local ok, name = pcall(state.GetJournalMountName, state, spellID)
    if not ok or type(name) ~= "string" or name == "" then return nil end
    return string.format(NS:L("MOUNT_NAME_FORMAT"), name)
end

local function Signatures(tooltip)
    local signatures = tooltip.__yiboMountsSignature
    if type(signatures) ~= "table" then
        signatures = {}
        tooltip.__yiboMountsSignature = signatures
    end
    return signatures
end

local function AddSourceLines(tooltip, lines)
    for index, line in ipairs(lines) do
        local color = index == 1 and SOURCE_PRIMARY or SOURCE_SECONDARY
        tooltip:AddLine(line, color[1], color[2], color[3], true)
    end
end

local function AppendSource(tooltip, spellID, source, identity)
    local record = NS.Catalog:GetBySpellID(spellID)
    if type(spellID) ~= "number" then return end
    if StatusWithoutCatalog() then
        -- Forever combines source and journal status into one block per spell,
        -- whichever tooltip hook arrives first.
        if IsJournalContext(tooltip, source) then return end
        local signatures = Signatures(tooltip)
        local signature = "journal:" .. spellID
        if signatures[signature] then return end
        local entries = record and NS.SourceFormatter:FormatAll(record) or {}
        local sourceLines = #entries == 0 and NativeSourceLines(tooltip, spellID, source) or {}
        local statusText, statusColors = ResolveCollectionStatus(tooltip, spellID, record, source, identity)
        local nameLine = (record or IsJournalSpell(spellID)) and MountNameLine(spellID, source)
        if #entries == 0 and #sourceLines == 0 and not statusText then return end
        if nameLine then tooltip:AddLine(nameLine, SOURCE_PRIMARY[1], SOURCE_PRIMARY[2], SOURCE_PRIMARY[3], true) end
        AddSourceLines(tooltip, sourceLines)
        for _, entry in ipairs(entries) do
            AddSourceLines(tooltip, { entry.primary, entry.secondary })
        end
        AddCollectionStatus(tooltip, spellID, statusText, statusColors)
        signatures[signature] = true
        tooltip:Show()
        return
    end
    if not record then return end

    local signature = tostring(identity or source or "spell") .. ":" .. spellID
    local signatures = Signatures(tooltip)
    if signatures[signature] then return end

    local entries = NS.SourceFormatter:FormatAll(record)
    if #entries == 0 then return end

    local nameLine = MountNameLine(spellID, source)
    if nameLine then tooltip:AddLine(nameLine, SOURCE_PRIMARY[1], SOURCE_PRIMARY[2], SOURCE_PRIMARY[3], true) end
    for _, entry in ipairs(entries) do
        -- Each acquisition channel owns one prominent source line. A quieter
        -- condition line follows only when that channel needs it.
        tooltip:AddLine(entry.primary, SOURCE_PRIMARY[1], SOURCE_PRIMARY[2], SOURCE_PRIMARY[3], true)
        if entry.secondary then tooltip:AddLine(entry.secondary, SOURCE_SECONDARY[1], SOURCE_SECONDARY[2], SOURCE_SECONDARY[3], true) end
    end
    AppendCollectionStatus(tooltip, spellID, record, source, identity)
    signatures[signature] = true
    tooltip:Show()
end

function NS.Tooltip:ClearMarker(tooltip)
    ClearMarker(tooltip)
end

function NS.Tooltip:Apply(tooltip, unitOverride, spellIDOverride, source)
    local tooltipUnit = NS.TooltipHooks:ReadUnit(tooltip)
    local tooltipSpellID = NS.TooltipHooks:ReadSpellID(tooltip)
    local unit = unitOverride or tooltipUnit
    local spellID = spellIDOverride or tooltipSpellID
    if not IsSupportedUnit(unit) then return end
    AppendSource(tooltip, spellID, source, unit)
end

function NS.Tooltip:ApplySpellID(tooltip, spellID, source, identity)
    if source == "SetMountBySpellID" then tooltip.__yiboMountsJournalTooltip = true end
    AppendSource(tooltip, spellID, source, identity)
end

function NS.Tooltip:ExtractSpellIDFromHyperlink(link)
    if type(link) ~= "string" then return nil end
    local spellID = link:match("[Hh]spell:(%d+)")
    if spellID then return tonumber(spellID) end

    local mountID = tonumber(link:match("[Hh]mount:(%d+)"))
    if not mountID then return nil end
    local journalSpellID = NS.CollectionState:GetJournalSpellID(mountID)
    if type(journalSpellID) == "number" then return journalSpellID end
    -- Some clients expose mount links with a spell ID payload. Preserve that
    -- useful fallback when the journal lookup is unavailable.
    return NS.Catalog:GetBySpellID(mountID) and mountID or nil
end

function NS.Tooltip:ApplyHyperlink(tooltip, link)
    local tooltipSpellID = NS.TooltipHooks:ReadSpellID(tooltip)
    local spellID = type(tooltipSpellID) == "number" and tooltipSpellID
        or self:ExtractSpellIDFromHyperlink(link)
    self:ApplySpellID(tooltip, spellID, "OnTooltipSetHyperlink", "hyperlink")
end

-- Read-only helper for the mouseover-tooltip diagnostic.  It deliberately
-- does not alter a tooltip or choose a fallback unit such as "target".
function NS.Tooltip:FindMountAuras(unit)
    local matches, auraCount = {}, 0
    if type(unit) ~= "string" then return matches, auraCount end

    for index = 1, 40 do
        local spellID, present = NS.AuraTooltip:ReadBuff(unit, index)
        if not present then break end
        auraCount = auraCount + 1
        local record = NS.Catalog:GetBySpellID(spellID)
        if record then
            table.insert(matches, { spellID = spellID, record = record })
        elseif type(spellID) == "number" and StatusWithoutCatalog() and IsJournalSpell(spellID) then
            table.insert(matches, { spellID = spellID })
        end
    end
    return matches, auraCount
end

function NS.Tooltip:ApplyHoveredUnit(tooltip)
    local unit = NS.TooltipHooks:ReadUnit(tooltip)
    if type(unit) ~= "string" or not NS.TooltipHooks:UnitExists(unit) then return end

    local matches = self:FindMountAuras(unit)
    for _, match in ipairs(matches) do
        AppendSource(tooltip, match.spellID, "OnTooltipSetUnit", unit)
    end
end

function NS.Tooltip:Initialize()
    if self.initialized or not NS.TooltipHooks:IsAvailable() then return end
    self.initialized = true
    NS.TooltipHooks:Install(self)
end
