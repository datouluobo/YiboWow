local _, NS = ...

-- Loaded first by YiboMounts_Forever.toc. Declares the Forever target identity
-- and the client primitives Common reads through NS.Target; Common never
-- checks product IDs or calls these client globals itself.
local Target = {
    id = "Forever",
    version = "0.3.1",
    -- Manifest Interface (must equal `## Interface` of YiboMounts_Forever.toc).
    -- Per Docs/多版本目标与发行标识规范.md §2.1 the runtime gate is
    -- Target:IsClient() (WOW_PROJECT_CAMELOT), not this number.
    interface = 16001,
    -- Independent Forever save; the MoP YiboMountsDB is never read here.
    savedVariable = "YiboMountsForeverDB",
    -- No client spell ID aliases are known for Forever (spellIDAliases unset).

    -- Common/Tooltip.lua: the curated Forever catalog is empty until verified
    -- source evidence exists, so collection status is resolved through the
    -- native journal for spells that have no catalog record.
    statusWithoutCatalog = true,
    -- Common/Tooltip.lua: without a curated record, render the client's own
    -- source text (GetMountInfoExtraByID field 3) when it is a plain,
    -- non-empty string. A curated record always wins. Never in the journal.
    nativeSourceLines = true,
    -- Common/Tooltip.lua: hovered-unit tooltips name only the rider; with an
    -- empty catalog nothing else identifies the mount, so add "Mount: <name>"
    -- (journal name, verbatim) there. Link/spell/aura tooltips already show it.
    mountNameOnUnitHover = true,
    -- Common/Tooltip.lua (B-006): fold vendors selling the mount on the same
    -- terms into one line ("… and N more"), hide opposite-faction routes,
    -- merge condition and cost into one line, cap at MAX_COMPACT_SOURCES
    -- routes with a "N more sources" line. Reads
    -- CollectionState:GetPlayerFaction().
    compactSources = true,
    -- Common/CoreIntegration.lua: Forever has no standalone source tooltip,
    -- so the Core notice must not promise one.
    coreRequiredKey = "CORE_REQUIRED_FOREVER",

    -- Evidence state (YiboMounts/Docs/Forever-取证与适配准备.md, build 70450 /
    -- Interface 16001, one level-14 character).
    -- true = verified, "candidate" = matched native UI on a limited sample,
    -- "unverified" = no client evidence (treated as absent).
    capabilities = {
        journalEnumeration = true,          -- GetMountIDs 136 IDs == GetNumMounts
        journalCollectedField = "candidate", -- field 11 true exactly for the 2 native-listed mounts
        journalUncollectedObject = "unverified", -- no native uncollected object confirmed yet
        journalSourceText = "unverified",   -- GetMountInfoExtraByID fields 2/3 were empty strings
        -- Rendering of native source text (nativeSourceLines). 2026-12-13:
        -- empty for both owned sample mounts; other mounts pending
        -- /ypg mountsources evidence. Empty text shows nothing.
        nativeSourceText = "unverified",
        accountShare = "unverified",
        auraSpellID = "candidate",          -- 2026-12-13: another player's mount aura resolved to a status line
        newMountEvent = "unverified",       -- NEW_MOUNT_ADDED
        -- 2026-12-13: clicking a mount chat link opened ItemRefTooltip showing
        -- SpellID 1309208 (another addon's line), i.e. a spell: link; one sample.
        mountHyperlink = "candidate",
        -- 2026-12-13: hovered-unit status lines appeared in game (Unit post-call).
        tooltipDataProcessor = "candidate",
    },
}
NS.Target = Target

function Target:GetCurrencyName(id)
    if C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyInfo) == "function" then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, id)
        if ok and type(info) == "table" and not (type(issecretvalue) == "function" and issecretvalue(info)) then
            local nameOK, name = pcall(function() return info.name end)
            if nameOK and type(name) == "string" and not (type(issecretvalue) == "function" and issecretvalue(name)) then return name end
        end
    end
end

function Target:IsClient()
    return type(WOW_PROJECT_CAMELOT) == "number" and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
end

-- Client locale for the pre-Core wrong-client notice.
function Target:GetClientLocale()
    return GetLocale and GetLocale() or "enUS"
end

-- Chat output usable before Core is ready.
function Target:Output(text)
    if DEFAULT_CHAT_FRAME and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage(text)
    end
end

-- "present" / "candidate" / "unverified" / "absent" / "unknown" (not declared).
function Target:GetCapabilityState(capability)
    local value = self.capabilities[capability]
    if value == true then return "present" elseif value == false then return "absent" end
    if value == "candidate" or value == "unverified" then return value end
    return "unknown"
end

-- Wrong-client protection: Bootstrap stops before EnsureDB and every hook
-- registration, and CollectionState stays silent, when this is false.
NS.CLIENT_SUPPORTED = Target:IsClient()
