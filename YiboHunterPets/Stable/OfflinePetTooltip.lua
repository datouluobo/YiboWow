local _, ns = ...
if not ns.YBP_TARGET_OK then return end

-- Wild-target "already owned" Tooltip line (DEV-018). Shared policy only:
-- the target adapter decides what a hovered unit reliably exposes through
-- ns.ReadTooltipTargetEvidence(unit) and this module never calls client APIs
-- for identity itself. Evidence strength decides the wording:
--   displayID -> "same appearance owned", npcID -> "same species owned".
-- A family match is labelled separately. Never infer non-ownership.
local Tooltip = { installed = false }
ns.OfflinePetTooltip = Tooltip

local Account = ns.OfflinePetAccount

function Tooltip.Supported()
    return type(ns.ReadTooltipTargetEvidence) == "function"
end

function Tooltip.IsEnabled(root)
    local settings = type(root) == "table" and root.settings
    return type(settings) ~= "table" or settings.tooltipOwned ~= false
end

function Tooltip.SetEnabled(root, enabled)
    if type(root) ~= "table" or (root.settings ~= nil and type(root.settings) ~= "table") then return false end
    root.settings = root.settings or {}
    root.settings.tooltipOwned = enabled == true
    return true
end

-- Pure match over account entries (OfflinePetAccount.Build). Returns
-- { kind = "appearance"|"species", hits = { entry, ... } } or nil.
function Tooltip.Match(entries, evidence)
    if type(evidence) ~= "table" then return nil end
    local kind, field, value
    if Account.ValidID(evidence.displayID) then
        kind, field, value = "appearance", "displayID", evidence.displayID
    elseif Account.ValidID(evidence.npcID) then
        kind, field, value = "species", "creatureID", evidence.npcID
    else
        return nil
    end
    local hits = {}
    for _, entry in ipairs(entries or {}) do
        if entry.pet[field] == value then hits[#hits + 1] = entry end
    end
    if #hits == 0 then return nil end
    return { kind = kind, hits = hits }
end

function Tooltip.FormatLine(match, text)
    if not match then return nil end
    local active, stable
    for _, entry in ipairs(match.hits) do
        if entry.group == "active" then active = true elseif entry.group == "stable" then stable = true end
    end
    local parts = {}
    if active then parts[#parts + 1] = text("TOOLTIP_ACTIVE") end
    if stable then parts[#parts + 1] = text("TOOLTIP_STABLE") end
    local list = table.concat(parts, text("TOOLTIP_OWNED_SEPARATOR"))
    if match.kind == "reference" then return text("TOOLTIP_REFERENCE", list) end
    if match.kind == "family" then return text("TOOLTIP_FAMILY", list) end
    return text(match.kind == "appearance" and "TOOLTIP_OWNED_APPEARANCE" or "TOOLTIP_OWNED_SPECIES", list)
end

-- Whole decision for one hovered unit. `env` supplies the session facts so
-- tests can drive every branch: core, root, target, text, isHunter, unit
-- reading helpers. Returns the line or nil.
function Tooltip.LineForUnit(env, unit, data)
    if not Tooltip.Supported() or not env.ready() then return nil end
    if not Tooltip.IsEnabled(env.root) then return nil end
    if not env.isHunter() then return nil end
    if not data and not env.isTameableTarget(unit) then return nil end
    local ok, evidence = pcall(ns.ReadTooltipTargetEvidence, unit, data)
    if not ok or type(evidence) ~= "table" then return nil end
    if evidence.activePet then return env.text("TOOLTIP_OWNED_SPECIES", env.text("TOOLTIP_ACTIVE")) end
    local rows = ns.OfflinePetPage.Project(env.root, env.target, env.characters(), env.formatName)
    local entries = Account.Build(rows)
    local match = Tooltip.Match(entries, evidence)
    if ns.InstallAppearanceTooltip then
        local comparison = ns.AppearanceComparison(unit, evidence, entries, env.text)
        if evidence.npcID then
            local species = Tooltip.Match(entries, { npcID = evidence.npcID })
            if species then return Tooltip.FormatLine(species, env.text), comparison, true end
            local hints = {}
            for _, entry in ipairs(entries) do
                local hint = ns.PetSourceHint(entry.pet)
                if hint and hint.npc == evidence.npcID then hints[#hints + 1] = entry end
            end
            if #hints > 0 and (not match or evidence.reference) then
                return Tooltip.FormatLine({ kind = "reference", hits = hints }, env.text), comparison, true
            end
        end
        if match then
            if evidence.reference then match.kind = "reference" end
            return Tooltip.FormatLine(match, env.text), comparison, true
        end
        local key = Account.ValidID(evidence.displayID) and "TOOLTIP_NO_MATCH" or "TOOLTIP_NO_DISPLAY"
        if evidence.reference and Account.ValidID(evidence.displayID) then key = "TOOLTIP_INDIVIDUAL_UNKNOWN" end
        if #entries == 0 then key = "TOOLTIP_EMPTY_SNAPSHOT" end
        return env.text(key), comparison, false
    end
    if match then return Tooltip.FormatLine(match, env.text) end
    if not evidence.family then return nil end
    local hits = {}
    for _, entry in ipairs(entries) do
        if entry.pet.family == evidence.family then hits[#hits + 1] = entry end
    end
    if #hits == 0 then return env.text("TOOLTIP_BEAST", evidence.family) end
    return Tooltip.FormatLine({ kind = "family", family = evidence.family, hits = hits }, env.text)
end

local function Plain(value)
    return not (type(_G.issecretvalue) == "function" and _G.issecretvalue(value))
end

local function Read(api, ...)
    if type(api) ~= "function" then return nil end
    local ok, first = pcall(api, ...)
    if ok and Plain(first) then return first end
end

-- Default session environment for the live client.
function Tooltip.LiveEnv(core, root, target, text)
    return {
        root = root, target = target, text = text,
        ready = function()
            return type(ns.IsUnifiedPageReady) == "function" and ns.IsUnifiedPageReady() == true
        end,
        isHunter = function()
            local ok, _, class = pcall(_G.UnitClass, "player")
            return ok and Plain(class) and class == "HUNTER"
        end,
        isTameableTarget = function(unit)
            if type(unit) ~= "string" or not Plain(unit) then return false end
            if Read(_G.UnitIsPlayer, unit) ~= false then return false end
            local family = Read(_G.UnitCreatureFamily, unit)
            return type(family) == "string" and family ~= ""
        end,
        characters = function()
            local view = core.AccountView
            if type(view.GetVisibleCharacters) == "function" then return view:GetVisibleCharacters() end
            return core.Characters:GetAll()
        end,
        formatName = function(character)
            return core.Characters:FormatName(character, { nameMode = "short" })
        end,
    }
end

-- Idempotent; only installs on targets whose adapter supplies evidence.
function Tooltip.Install(core, root, target, text)
    if Tooltip.installed or not Tooltip.Supported() then return Tooltip.installed end
    local env = Tooltip.LiveEnv(core, root, target, text)
    local function addLine(owner, line)
        local colors = core.UITheme and core.UITheme.Colors
        local color = colors and colors.accent or { 0.13, 0.88, 0.44 }
        owner:AddLine(line, color[1], color[2], color[3])
    end
    if ns.InstallAppearanceTooltip then
        Tooltip.installed = ns.InstallAppearanceTooltip(function()
            return env.ready() and Tooltip.IsEnabled(root) and env.isHunter()
        end, function(unit, id, reference)
            return Tooltip.LineForUnit(env, unit, { displayID = id, reference = reference })
        end, addLine)
        return Tooltip.installed
    end
    local processor, enum = _G.TooltipDataProcessor, _G.Enum
    local unitType = enum and enum.TooltipDataType and enum.TooltipDataType.Unit
    if not (processor and type(processor.AddTooltipPostCall) == "function" and unitType) then return false end
    Tooltip.installed = true
    local rendered, revision, pending = nil, 0, nil
    local function reset() rendered, revision = nil, revision + 1 end
    local function append(tooltip, data, token)
        if tooltip ~= _G.GameTooltip then return end
        local unit = token or ns.DisplayedPetUnit(tooltip)
        -- The Unit post-call can precede GetUnit(). A Creature GUID matching
        -- a recorded hunter pet is sufficient even when family is unavailable.
        local fine, line = pcall(Tooltip.LineForUnit, env, unit, data or {})
        if fine and type(line) == "string" and (not token or rendered ~= line) then
            rendered = line
            if token and ns.HasPetTooltipLine(tooltip, line) then return end
            addLine(tooltip, line)
        end
    end
    -- Other tooltip consumers may rebuild the lines after the Unit post-call.
    -- Check the final visible text once, never repaint from a previous unit.
    local function verify(tooltip)
        if pending == revision or not tooltip.HookScript or not (_G.C_Timer and C_Timer.After) then return end
        local current = revision
        pending = current
        C_Timer.After(0, function()
            if current ~= revision or not tooltip:IsShown() then return end
            local unit = ns.DisplayedPetUnit(tooltip)
            if not unit then return end
            if rendered and ns.HasPetTooltipLine(tooltip, rendered) ~= false then return end
            rendered = nil
            append(tooltip, nil, unit)
            if rendered then tooltip:Show() end
        end)
    end
    processor.AddTooltipPostCall(unitType, function(tooltip, data)
        if tooltip ~= _G.GameTooltip then return end
        reset()
        append(tooltip, data)
        verify(tooltip)
    end)
    local tip = _G.GameTooltip
    if tip and tip.HookScript then
        tip:HookScript("OnTooltipCleared", reset)
        tip:HookScript("OnHide", reset)
        tip:HookScript("OnShow", verify)
    end
    if tip and tip.HookScript and tip.SetUnit and type(_G.hooksecurefunc) == "function" then
        hooksecurefunc(tip, "SetUnit", function(owner, token)
            if Plain(token) and type(token) == "string" and not rendered then
                append(owner, nil, token)
                if rendered and owner:IsShown() then owner:Show() end
            end
        end)
    end
    return true
end
