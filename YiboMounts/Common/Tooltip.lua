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
-- Compact layout: routes listed before the "N more sources" line.
local MAX_COMPACT_SOURCES = 2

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
    if not TargetFlag("nativeSourceLines") then return {} end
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
    if source ~= "OnTooltipSetUnit" then return nil end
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
        tooltip:AddLine(line, color[1], color[2], color[3], not (lines.singleLine and lines.singleLine[index]))
    end
end

local function PlayerFaction()
    local state = NS.CollectionState
    if type(state.GetPlayerFaction) ~= "function" then return nil end
    local ok, faction = pcall(state.GetPlayerFaction, state)
    return ok and type(faction) == "string" and faction or nil
end

-- Compact layout (NS.Target.compactSources, B-006): per route one path line
-- ("… and N more" when vendors were folded) plus at most one detail line
-- (conditions · cost). At most MAX_COMPACT_SOURCES routes; the rest collapse
-- into a single "N more sources" line.
local function CompactSourceLines(lines, entries, settings)
    local shown = 0
    for _, entry in ipairs(entries) do
        if shown >= MAX_COMPACT_SOURCES then break end
        shown = shown + 1
        local details = {}
        if settings.showSource and entry.secondary then details[#details + 1] = entry.secondary end
        if settings.showCost and entry.cost then
            details[#details + 1] = string.format(NS:L("COST_FORMAT"), entry.cost)
        end
        local detail = #details > 0 and table.concat(details, NS:L("CONDITION_SEPARATOR")) or nil
        if settings.showSource then
            local primary = entry.primary
            if entry.places > 1 then
                primary = primary .. string.format(NS:L("SOURCE_MORE_PLACES"), entry.places - 1)
                lines.singleLine = lines.singleLine or {}
                lines.singleLine[#lines + 1] = true
            end
            lines[#lines + 1] = primary
            if detail then lines[#lines + 1] = detail end
        elseif detail then
            lines[#lines + 1] = #entries > 1 and (entry.primary .. NS:L("CONDITION_SEPARATOR") .. detail) or detail
        end
    end
    local hidden = #entries - shown
    if hidden > 0 and settings.showSource then
        lines[#lines + 1] = string.format(NS:L("SOURCE_MORE_ROUTES"), hidden)
    end
end

local function AppendSource(tooltip, spellID, source, identity)
    if type(spellID) ~= "number" then return end
    local record = NS.Catalog:GetBySpellID(spellID)
    if not record and not IsJournalSpell(spellID) then return end
    local settings = NS:GetSettings().collectionStatus
    local signatures = Signatures(tooltip)
    local signature = "mount:" .. spellID
    if signatures[signature] then return end
    local compact = TargetFlag("compactSources")
    local entries
    if record and compact then
        entries = NS.SourceFormatter:FormatCompact(record, PlayerFaction())
    else
        entries = record and NS.SourceFormatter:FormatAll(record) or {}
    end
    local native = settings.showSource and #entries == 0 and NativeSourceLines(tooltip, spellID, source) or {}
    local status, colors = ResolveCollectionStatus(tooltip, spellID, record, source, identity)
    local name = settings.showName and MountNameLine(spellID, source) or nil
    local lines = {}
    if name then lines[#lines + 1] = name end
    for _, line in ipairs(native) do lines[#lines + 1] = line end
    if compact then
        CompactSourceLines(lines, entries, settings)
        entries = {}
    end
    for _, entry in ipairs(entries) do
        if settings.showSource then
            lines[#lines + 1] = entry.primary
            if entry.secondary then lines[#lines + 1] = entry.secondary end
        end
        if settings.showCost and entry.cost then
            local cost = string.format(NS:L("COST_FORMAT"), entry.cost)
            if not settings.showSource and #entries > 1 then cost = entry.primary .. NS:L("CONDITION_SEPARATOR") .. cost end
            lines[#lines + 1] = cost
        end
    end
    if #lines == 0 and not status then return end
    AddSourceLines(tooltip, lines)
    AddCollectionStatus(tooltip, spellID, status, colors)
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
        elseif type(spellID) == "number" and IsJournalSpell(spellID) then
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
