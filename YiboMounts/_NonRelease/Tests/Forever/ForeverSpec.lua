-- Forever target spec for YiboMounts (offline, Lua 5.1).
-- Run from the repository root:
--   lua YiboMounts/_NonRelease/Tests/Forever/ForeverSpec.lua
-- Every scenario loads the real YiboMounts_Forever.toc into a fresh mock
-- Forever environment (WOW_PROJECT_CAMELOT, C_MountJournal, C_UnitAuras,
-- TooltipDataProcessor, issecretvalue). Mists tests stay in their own runner.
local ROOT, ADDON, TOC = "YiboMounts", "YiboMounts", "YiboMounts_Forever.toc"
local PROJECT_CAMELOT, PROJECT_MISTS = 18, 19

local passed = 0
local function Check(condition, label)
    if not condition then error("FAIL: " .. label, 2) end
    passed = passed + 1
end
local function Equal(actual, expected, label)
    if actual ~= expected then
        error("FAIL: " .. label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
    passed = passed + 1
end

local function ReadToc()
    local files = {}
    for line in io.lines(ROOT .. "/" .. TOC) do
        local path = line:gsub("\r", ""):match("^%s*(.-)%s*$")
        if path ~= "" and not path:find("^#") then files[#files + 1] = path:gsub("\\", "/") end
    end
    return files
end

-- Secret values: an opaque sentinel recognised only by issecretvalue.
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })

-- Journal sample: the two native-listed Forever mounts (collected), one
-- uncollected object, one secret isCollected and one secret spell ID.
local function DefaultJournal()
    return {
        [3111] = { "天蓝傲爪", 1309208, collected = true },
        [3130] = { "资深冒险者的忠诚伙伴", 1309405, collected = true },
        [4000] = { "Test Uncollected", 1300000, collected = false },
        [4001] = { "Test Secret State", 1300001, collected = SECRET },
        [4002] = { "Test Secret Spell", SECRET, collected = true },
    }
end

local function NewTooltip(env)
    local tooltip = { lines = {}, scripts = {}, hookCount = 0, unit = nil, spellID = nil, owner = nil }
    function tooltip:HasScript(name)
        return env.noHasScript ~= true and (name == "OnTooltipSetHyperlink" or name == "OnTooltipSetUnit"
            or name == "OnTooltipCleared" or name == "OnHide")
    end
    function tooltip:HookScript(name, fn)
        self.hookCount = self.hookCount + 1
        self.scripts[name] = self.scripts[name] or {}
        table.insert(self.scripts[name], fn)
    end
    function tooltip:Fire(name, ...)
        for _, fn in ipairs(self.scripts[name] or {}) do fn(self, ...) end
    end
    function tooltip:GetUnit() return self.unit and "Name" or nil, self.unit end
    function tooltip:GetSpell() return self.spellID and "Spell" or nil, nil, self.spellID end
    function tooltip:GetOwner() return self.owner end
    function tooltip:AddLine(text, r, g, b, wrap) table.insert(self.lines, { text = text, wrap = wrap }) end
    function tooltip:Show() self.shown = (self.shown or 0) + 1 end
    function tooltip:Reset()
        self.lines, self.unit, self.spellID, self.owner = {}, nil, nil, nil
        self:Fire("OnTooltipCleared")
    end
    function tooltip:SetHyperlink(link) end
    function tooltip:SetMountBySpellID(spellID) end
    function tooltip:SetUnitAura(unit, index, filter) end
    function tooltip:SetUnitBuff(unit, index, filter) end
    function tooltip:SetUnitBuffByAuraInstanceID(unit, id) end
    return tooltip
end

local function NewCore(env, language)
    local Core = { printed = {}, panels = 0, registered = {} }
    Core.UITheme = { Font = { assist = 10 }, Colors = { muted = {} } }
    for _, key in ipairs({ "CreateMultiSelectDropdown", "CreateInput", "CreateBusinessTabs", "CreateScrollFrame", "CreateButton", "CreateText" }) do
        Core.UITheme[key] = function() end
    end
    Core.Locale = { tables = {} }
    function Core.Locale:Register(owner, lang, tbl) self.tables[lang] = tbl end
    function Core.Locale:Get(owner, key) return (self.tables[language] or {})[key] or key end
    function Core.Locale:GetLanguage() return language end
    function Core:CheckAPIVersion(v) return 15 >= v, 15 end
    function Core:HasCapability(name, v)
        return name == "account-entry" or name == "account-view" or name == "basic-input" or name == "settings-workbench"
            or (name == "localization" and v <= 1) or (name == "settings-entry" and v <= 4)
            or (name == "builtin-entry-bar" and v <= 1) or (name == "item-resolver" and v <= 1)
            or (name == "addon-availability" and v <= 1)
    end
    Core.ItemResolver = { GetInfo = function() return {} end }
    Core.Addons = { IsSupported = function() return true end }
    Core.AccountView = { ShowSettings = function() end, Toggle = function() end, NotifyPageChanged = function() end,
        RegisterPage = function(_, _, spec) Core.panels = Core.panels + 1; Core.panel = spec.settings; return spec end }
    Core.Entry = { RegisterBusinessEntry = function() return {} end, RegisterSettingsEntry = function() return {} end }
    function Core:IsInitialized() return true end
    function Core:RegisterAddon(name) self.registered[#self.registered + 1] = name; return {} end
    function Core:RegisterSettingsPanel(name, spec) self.panels = self.panels + 1; self.panel = spec; return {} end
    function Core:Print(text) table.insert(self.printed, text) end
    return Core
end

-- opts: project, camelot (false = undefined), core (false = none), language,
-- locale, journal (false = none), auras, unitBuff, tdp (false = none),
-- enum (false = none), savedVariables
local function NewEnv(opts)
    opts = opts or {}
    local env = { frames = {}, messages = {}, postCalls = {}, secureHooks = 0 }
    env._G = env
    setmetatable(env, { __index = _G })
    if opts.camelot ~= false then env.WOW_PROJECT_CAMELOT = PROJECT_CAMELOT end
    env.WOW_PROJECT_MISTS_CLASSIC = PROJECT_MISTS
    env.WOW_PROJECT_ID = opts.project or PROJECT_CAMELOT
    env.GetLocale = function() return opts.locale or "enUS" end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) table.insert(env.messages, text) end }
    env.SlashCmdList = {}
    env.issecretvalue = function(value) return value == SECRET end
    env.UnitFactionGroup = function() return "Alliance" end
    env.UnitExists = function(unit) return unit == "player" or unit == "target" or unit == "mouseover" end
    env.CreateFrame = function()
        local frame = { events = {} }
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:SetScript(name, fn) self[name] = fn end
        table.insert(env.frames, frame)
        return frame
    end
    env.hooksecurefunc = function(object, method, hook)
        local original = object[method]
        env.secureHooks = env.secureHooks + 1
        object[method] = function(...)
            original(...)
            hook(...)
        end
    end
    env.GameTooltip = NewTooltip(env)
    env.ItemRefTooltip = NewTooltip(env)
    env.noHasScript = opts.noHasScript
    if opts.enum ~= false then env.Enum = { TooltipDataType = { Spell = 1, Unit = 2, Mount = 23 } } end
    if opts.tdp ~= false then
        env.TooltipDataProcessor = {
            AddTooltipPostCall = function(dataType, fn)
                env.postCalls[dataType] = env.postCalls[dataType] or {}
                table.insert(env.postCalls[dataType], fn)
            end,
        }
    end
    if opts.journal ~= false then
        local journal = opts.journal or DefaultJournal()
        env.journalData = journal
        env.journalOrder = opts.journalOrder or { 3111, 3130, 4000, 4001, 4002 }
        env.C_MountJournal = {
            GetMountIDs = function()
                local copy = {}
                for i, id in ipairs(env.journalOrder) do copy[i] = id end
                return copy
            end,
            GetMountInfoByID = function(id)
                local row = env.journalData[id]
                if not row then return nil end
                return row[1], row[2], 1, false, false, 0, false, row.factionSpecific or false,
                    row.faction, false, row.collected
            end,
            -- creatureDisplayInfoID, description, source, isSelfMount, mountTypeID
            GetMountInfoExtraByID = function(id)
                local row = env.journalData[id]
                if not row then return nil end
                if row.extraError then error("restricted") end
                return 1000 + id, row.description or "", row.source or "", false, 230
            end,
        }
    end
    env.auras = opts.auras or {}
    if opts.cUnitAuras ~= false then
        env.C_UnitAuras = {
            GetAuraDataByIndex = function(unit, index, filter)
                env.lastAuraFilter = filter
                local list = env.auras[unit]
                return list and list[index] or nil
            end,
            GetAuraDataByAuraInstanceID = function(unit, id)
                for _, aura in ipairs(env.auras[unit] or {}) do
                    if aura.auraInstanceID == id then return aura end
                end
            end,
        }
    end
    if opts.unitBuff then env.UnitBuff = opts.unitBuff end
    if opts.core ~= false then env.YiboCore = NewCore(env, opts.language or "en") end
    for name, value in pairs(opts.savedVariables or {}) do env[name] = value end

    local ns, loaded = {}, {}
    for _, path in ipairs(ReadToc()) do
        loaded[#loaded + 1] = path
        local chunk = assert(loadfile(ROOT .. "/" .. path))
        setfenv(chunk, env)
        chunk(ADDON, ns)
        if path == "Forever/Data/MountCatalog.lua" and not opts.generatedCatalog then
            ns.Data.mounts, ns.Data.mountKeyBySpellID = {}, {}
        end
    end
    env.ns, env.loaded = ns, loaded
    env.boot = env.frames[1]
    function env:Login()
        self.boot.OnEvent(self.boot, "ADDON_LOADED", ADDON)
        self.boot.OnEvent(self.boot, "PLAYER_LOGIN")
    end
    function env:PostCall(dataType, data, tooltip)
        for _, fn in ipairs(self.postCalls[dataType] or {}) do fn(tooltip or self.GameTooltip, data) end
    end
    function env:Texts(tooltip)
        local texts = {}
        for i, line in ipairs((tooltip or self.GameTooltip).lines) do texts[i] = line.text end
        return texts
    end
    return env
end

local COLLECTED, UNCOLLECTED = "Collected", "Not collected"

-- 1. Load order and isolation -------------------------------------------------
do
    local files = ReadToc()
    Equal(files[1], "Forever/Target.lua", "Forever TOC loads the target identity first")
    Equal(files[#files], "Forever/Commands.lua", "Forever TOC ends with the slash command")
    local seen = {}
    for _, path in ipairs(files) do
        Check(not seen[path], "each file is listed once: " .. path)
        seen[path] = true
        Check(path:find("^Common/") or path:find("^Forever/") or path:find("^Locale/"),
            "Forever TOC loads only Common/Forever/Locale: " .. path)
        Check(path ~= "Common/TocHint.lua", "Forever TOC never loads the missing-target hint")
    end
    local order = {}
    for i, path in ipairs(files) do order[path] = i end
    Check(order["Common/Namespace.lua"] < order["Locale/enUS.lua"], "Namespace precedes Locale")
    Check(order["Forever/Data/MountCatalog.lua"] < order["Common/Catalog.lua"], "catalog data precedes Catalog")
    Check(order["Forever/CollectionState.lua"] < order["Common/Tooltip.lua"], "adapters precede Common/Tooltip")
    Check(order["Common/CoreIntegration.lua"] < order["Forever/Bootstrap.lua"], "CoreIntegration precedes Bootstrap")

    local text = io.open(ROOT .. "/" .. TOC):read("*a")
    Check(text:find("## Interface: 16001\n", 1, true) or text:find("## Interface: 16001\r\n", 1, true), "Interface 16001")
    Check(text:find("## X%-Yibo%-Target: Forever"), "target marker")
    Check(text:find("## SavedVariables: YiboMountsForeverDB%s"), "separate Forever save identity only")
    Check(not text:find("YiboMountsDB"), "Forever TOC does not declare the Mists save")
    local version = text:match("## Version: ([^\r\n]+)")
    local target = io.open(ROOT .. "/Forever/Target.lua"):read("*a")
    Equal(target:match('version = "([^"]+)"'), version, "TOC version equals Forever/Target.lua")
end

-- 2. Wrong client: stop before DB writes, hooks or slash ------------------------
for _, scenario in ipairs({
    { label = "Mists project", project = PROJECT_MISTS },
    { label = "WOW_PROJECT_CAMELOT missing", camelot = false, project = PROJECT_CAMELOT },
}) do
    local env = NewEnv({ project = scenario.project, camelot = scenario.camelot,
        savedVariables = { YiboMountsDB = { version = 1, mistsFact = 7 } } })
    env:Login()
    env:Login()
    Check(env.ns.CLIENT_SUPPORTED == false, scenario.label .. ": client unsupported")
    Equal(rawget(env, "YiboMountsForeverDB"), nil, scenario.label .. ": no Forever save written")
    Equal(env.YiboMountsDB.mistsFact, 7, scenario.label .. ": Mists save untouched")
    Equal(env.GameTooltip.hookCount, 0, scenario.label .. ": no script hooks")
    Equal(env.ItemRefTooltip.hookCount, 0, scenario.label .. ": no ItemRefTooltip hooks")
    Equal(env.secureHooks, 0, scenario.label .. ": no secure hooks")
    Check(next(env.postCalls) == nil, scenario.label .. ": no TooltipDataProcessor post-calls")
    Check(not env.ns.Tooltip.initialized, scenario.label .. ": tooltip not initialized")
    Equal(#env.YiboCore.registered, 0, scenario.label .. ": no Core registration")
    Equal(rawget(env, "SLASH_YIBOMOUNTS1"), nil, scenario.label .. ": no slash registration")
    Equal(#env.messages, 2, scenario.label .. ": one notice per ADDON_LOADED")
    Check(env.messages[1]:find("requires the Forever client", 1, true), scenario.label .. ": Forever-specific notice")
    Check(not env.messages[1]:find("Mists Classic", 1, true), scenario.label .. ": not the Mists notice")
    Equal(env.ns.CollectionState:Get(nil, 1309208), nil, scenario.label .. ": collection state silent")
end

-- 3. Single initialization, save identity, slash --------------------------------
do
    local env = NewEnv({ savedVariables = { YiboMountsForeverDB = { version = 1,
        settings = { collectionStatus = { showCollected = false } }, keep = 3 } } })
    local db = env.YiboMountsForeverDB
    env:Login()
    Check(env.ns.Tooltip.initialized, "tooltip initialized on Forever with Core")
    Check(env.YiboMountsForeverDB == db and db.keep == 3, "existing Forever save retained")
    Equal(db.settings.collectionStatus.showCollected, false, "saved setting retained")
    Equal(db.settings.collectionStatus.showUncollected, true, "missing setting defaulted")
    Equal(rawget(env, "YiboMountsDB"), nil, "Mists save never created")
    local hooks, secure = env.GameTooltip.hookCount, env.secureHooks
    local refHooks = env.ItemRefTooltip.hookCount
    Check(env.ItemRefTooltip.scripts.OnTooltipCleared and env.ItemRefTooltip.scripts.OnHide, "ItemRefTooltip clears markers")
    Equal(#env.ItemRefTooltip.scripts.OnTooltipCleared, 1, "one ItemRefTooltip clear hook")
    Check(not env.ItemRefTooltip.scripts.OnTooltipSetUnit, "ItemRefTooltip gets no unit hook")
    Equal(#env.postCalls[1], 1, "one Spell post-call")
    Equal(#env.postCalls[2], 1, "one Unit post-call")
    Equal(#env.postCalls[23], 1, "one Mount post-call")
    Check(not env.GameTooltip.scripts.OnTooltipSetUnit, "Unit post-call replaces OnTooltipSetUnit")
    env:Login()
    env.boot.OnEvent(env.boot, "PLAYER_LOGIN")
    Equal(env.GameTooltip.hookCount, hooks, "repeat events add no script hooks")
    Equal(env.ItemRefTooltip.hookCount, refHooks, "repeat events add no ItemRefTooltip hooks")
    Equal(env.secureHooks, secure, "repeat events add no secure hooks")
    Equal(#env.postCalls[1], 1, "repeat events add no post-calls")
    Equal(#env.YiboCore.registered, 1, "Core registration once")
    Equal(env.YiboCore.panels, 1, "settings panel once")
    Equal(env.SLASH_YIBOMOUNTS1, "/ymt", "slash /ymt registered")
    env.SlashCmdList.YIBOMOUNTS("")
    Check(env.messages[#env.messages]:find("/ypg mounts", 1, true), "/ymt points to the Forever probe")
end

-- 4. Collected / uncollected / unknown lines ------------------------------------
local env = NewEnv()
env:Login()
local tip = env.GameTooltip
local function SpellTip(spellID)
    tip:Reset()
    tip.spellID = spellID
    env:PostCall(1, { id = spellID })
    return env:Texts()
end

do
    local lines = SpellTip(1309208)
    Equal(#lines, 1, "collected spell appends one line")
    Equal(lines[1], COLLECTED, "天蓝傲爪 shows collected")
    Equal(tip.lines[1].wrap, true, "status line wraps")
    env:PostCall(1, { id = 1309208 })
    Equal(#tip.lines, 1, "repeated post-call does not duplicate")
    Equal(SpellTip(1309405)[1], COLLECTED, "资深冒险者的忠诚伙伴 shows collected")
    Equal(SpellTip(1300000)[1], UNCOLLECTED, "uncollected object shows not collected")
    Equal(#SpellTip(1300001), 0, "secret isCollected is unknown and hidden")
    Equal(#SpellTip(40192), 0, "MoP Ashes of Al'ar (not in Forever journal) stays silent")
    Equal(#SpellTip(8690), 0, "ordinary spell stays silent")
    Equal(#SpellTip(SECRET), 0, "secret spell ID stays silent")
    tip:Reset()
    env:PostCall(1, SECRET)
    env:PostCall(1, { id = SECRET })
    env:PostCall(1, nil)
    Equal(#tip.lines, 0, "secret or missing tooltip data is ignored")
end

-- Mount post-call (id = journal mount ID) and hyperlinks
do
    tip:Reset()
    env:PostCall(23, { id = 3130 })
    Equal(env:Texts()[1], COLLECTED, "Mount data by journal ID resolves to collected")
    tip:Reset()
    env:PostCall(23, { id = 4000 })
    Equal(env:Texts()[1], UNCOLLECTED, "Mount data for the uncollected object")
    tip:Reset()
    env:PostCall(23, { id = 1309208 })
    Equal(env:Texts()[1], COLLECTED, "Mount data carrying a journal spell ID")
    tip:Reset()
    env:PostCall(23, { id = 999999 })
    Equal(#tip.lines, 0, "unknown Mount data stays silent")

    tip:Reset()
    tip:Fire("OnTooltipSetHyperlink", "|cff71d5ff|Hspell:1309208|h[天蓝傲爪]|h|r")
    tip:SetHyperlink("|cff71d5ff|Hspell:1309208|h[天蓝傲爪]|h|r")
    Equal(#tip.lines, 1, "spell link appends once across both link paths")
    Equal(env:Texts()[1], COLLECTED, "spell link collected")
    tip:Reset()
    tip:SetHyperlink("|cff71d5ff|Hmount:4000|h[Test]|h|r")
    Equal(env:Texts()[1], UNCOLLECTED, "mount link resolves journal ID")
    tip:Reset()
    tip:SetHyperlink(SECRET)
    tip:SetHyperlink("|cffffffff|Hitem:6948|h[Hearthstone]|h|r")
    Equal(#tip.lines, 0, "secret and non-mount links stay silent")
end

-- 5. Settings toggles ---------------------------------------------------------
do
    local settings = env.ns:GetSettings().collectionStatus
    settings.showCollected = false
    Equal(#SpellTip(1309208), 0, "showCollected=false hides collected")
    Equal(SpellTip(1300000)[1], UNCOLLECTED, "uncollected still shown")
    settings.showCollected, settings.showUncollected = true, false
    Equal(#SpellTip(1300000), 0, "showUncollected=false hides uncollected")
    Equal(SpellTip(1309208)[1], COLLECTED, "collected still shown")
    settings.showUncollected = true
    Check(env.YiboMountsForeverDB.settings.collectionStatus == settings, "toggles persist in YiboMountsForeverDB")

    -- Core settings panel checkbox wiring (CreateSettingsPanel from Common)
    local function Checkbox()
        local box = { checked = nil, label = { SetFontObject = function() end } }
        function box:SetPoint() end
        function box:SetChecked(v) self.checked = v end
        function box:GetCheckState() return self.checked and "checked" or "" end
        function box:SetScript(name, fn) self[name] = fn end
        return box
    end
    local section = { SetPoint = function() end, ClearAllPoints = function() end, SetWidth = function() end, Show = function() end }
    local parent = { GetWidth = function() return 400 end }
    local context = {
        createSection = function() return section end,
        createText = function() return { SetFontObject = function() end, SetText = function() end,
            SetWordWrap = function() end, SetPoint = function() end, SetHeight = function() end } end,
        createCheckbox = function() return Checkbox() end,
    }
    Equal(env.YiboCore.panel.CreateSettingsPanel(parent, context), 235, "settings panel builds")
    local panel = parent.yiboMountsSettings
    panel.controls.showCollected.OnClick(panel.controls.showCollected)
    Equal(settings.showCollected, false, "collected checkbox toggles off")
    panel.controls.showCollected.OnClick(panel.controls.showCollected)
    Equal(settings.showCollected, true, "collected checkbox toggles on")
end

-- 6. Mount Journal suppression ------------------------------------------------
do
    tip:Reset()
    tip:SetMountBySpellID(1309208)
    env:PostCall(1, { id = 1309208 })
    Equal(#tip.lines, 1, "journal shows status once")
    env.MountJournal = { name = "MountJournal" }
    local inner = { GetParent = function() return env.MountJournal end }
    local button = { GetParent = function() return inner end }
    tip:Reset()
    tip.owner = button
    env:PostCall(1, { id = 1309208 })
    env:PostCall(23, { id = 3111 })
    Equal(#tip.lines, 1, "journal post-calls show status once")
    tip:Reset()
    tip.owner = { GetParent = function() return nil end }
    env:PostCall(1, { id = 1309208 })
    Equal(#tip.lines, 1, "non-journal owner still gets the status")
    tip:Reset()
    tip:Fire("OnHide")
    Check(tip.__yiboMountsJournalTooltip == nil and tip.__yiboMountsCollectionSignature == nil, "OnHide clears markers")
end

-- 7. Hovered unit auras and aura setters ------------------------------------
do
    env.auras.mouseover = {
        { spellId = 8690, isHelpful = true },
        { spellId = SECRET, isHelpful = true },
        { spellId = 1309208, isHelpful = true },
        SECRET,
        { spellId = 1300000, isHelpful = true },
    }
    tip:Reset()
    tip.unit = "mouseover"
    env:PostCall(2, {})
    env:PostCall(2, {})
    local lines = env:Texts()
    Equal(#lines, 4, "hovered unit: name + status per journal mount aura, no duplicates")
    Equal(lines[1], "Mount: 天蓝傲爪", "hovered unit names the mount (journal name, verbatim)")
    Equal(tip.lines[1].wrap, true, "mount name line wraps")
    Equal(lines[2], COLLECTED, "hovered unit collected mount aura")
    Equal(lines[3], "Mount: Test Uncollected", "second mount aura is named too")
    Equal(lines[4], UNCOLLECTED, "hovered unit uncollected mount aura")
    Equal(env.lastAuraFilter, "HELPFUL", "auras are read with the HELPFUL filter")

    -- Name line only on unit hover: link, spell and aura-setter tooltips
    -- already show the mount name.
    Equal(SpellTip(1309208)[1], COLLECTED, "spell tooltip has no mount name line")
    tip:Reset()
    tip:SetHyperlink("|cff71d5ff|Hspell:1309208|h[天蓝傲爪]|h|r")
    Equal(#tip.lines, 1, "link tooltip has no mount name line")

    -- Unreadable names: no name line, status still shown.
    env.journalData[3111][1] = SECRET
    tip:Reset()
    tip.unit = "mouseover"
    env:PostCall(2, {})
    Equal(env:Texts()[1], COLLECTED, "secret mount name adds no name line")
    env.journalData[3111][1] = ""
    tip:Reset()
    tip.unit = "mouseover"
    env:PostCall(2, {})
    Equal(env:Texts()[1], COLLECTED, "empty mount name adds no name line")
    env.journalData[3111][1] = "天蓝傲爪"

    -- Name never stands alone: hidden status and no source means no lines.
    env.ns:GetSettings().collectionStatus.showCollected = false
    env.auras.mouseover = { { spellId = 1309208, isHelpful = true } }
    tip:Reset()
    tip.unit = "mouseover"
    env:PostCall(2, {})
    Equal(#tip.lines, 1, "name remains independently visible")
    env.ns:GetSettings().collectionStatus.showCollected = true

    env.auras.player = { { spellId = 1300000, isHelpful = true } }
    tip:Reset()
    tip.unit = "player"
    env:PostCall(2, {})
    Equal(#tip.lines, 2, "player mount shows name and status")

    env.auras.target = { { spellId = 1300000, isHelpful = true, auraInstanceID = 77 } }
    tip:Reset()
    tip:SetUnitAura("target", 1, "HELPFUL")
    Equal(env:Texts()[1], UNCOLLECTED, "SetUnitAura on target shows status")
    tip:Reset()
    tip:SetUnitAura("target", 1, "HARMFUL")
    Equal(#tip.lines, 0, "harmful aura filter is rejected")
    tip:Reset()
    tip:SetUnitBuffByAuraInstanceID("target", 77)
    Equal(env:Texts()[1], UNCOLLECTED, "aura instance setter shows status")
    tip:Reset()
    tip:SetUnitBuff("player", 1)
    Equal(#tip.lines, 1, "own buff setter shows status")
    env.auras.focus = { { spellId = 1300000, isHelpful = true } }
    tip:Reset()
    tip:SetUnitBuff("focus", 1)
    Equal(#tip.lines, 0, "unsupported unit stays silent")
    tip:Reset()
    tip.unit = "nobody"
    env:PostCall(2, {})
    Equal(#tip.lines, 0, "non-existent unit stays silent")
end

-- 8. No MoP catalog leakage ---------------------------------------------------
do
    local actual = NewEnv({ generatedCatalog = true })
    actual:Login()
    actual:PostCall(1, { id = 1309208 })
    local lines = actual:Texts()
    Equal(lines[1], "China Region: Heroic Pack", "generated regional source is rendered")
    Equal(lines[3], COLLECTED, "generated sources preserve collection state")
    Equal(env.ns.Data.schemaVersion, 1, "catalog is schema 1")
    Equal(env.ns.Catalog:GetBySpellID(40192), nil, "no MoP record")
    Equal(env.ns.Catalog:GetBySpellID(1239372), nil, "no MoP alias")
    Equal(env.ns.Target.spellIDAliases, nil, "no spell ID aliases on Forever")
    for _, path in ipairs(env.loaded) do Check(not path:find("^Mists/"), "no Mists file loaded: " .. path) end

end

-- 9. Journal index invalidation ----------------------------------------------
do
    Equal(#SpellTip(1305555), 0, "mount absent from the journal stays silent")
    env.journalData[5000] = { "New Mount", 1305555, collected = true }
    table.insert(env.journalOrder, 5000)
    Equal(#SpellTip(1305555), 0, "cached index is reused until invalidated")
    local stateFrame = env.ns.CollectionState.frame
    Check(stateFrame.events.NEW_MOUNT_ADDED and stateFrame.events.PLAYER_ENTERING_WORLD, "invalidation events registered")
    stateFrame.OnEvent(stateFrame, "NEW_MOUNT_ADDED")
    Equal(SpellTip(1305555)[1], COLLECTED, "NEW_MOUNT_ADDED refreshes the index")
end

-- 10. Chinese language via Core ------------------------------------------------
do
    local zh = NewEnv({ language = "zh", locale = "zhCN" })
    zh:Login()
    zh.GameTooltip:Reset()
    zh:PostCall(1, { id = 1309208 })
    Equal(zh:Texts()[1], "已拥有", "Chinese collected line is the bare status word")
    zh.auras.mouseover = { { spellId = 1300000, isHelpful = true } }
    zh.GameTooltip:Reset()
    zh.GameTooltip.unit = "mouseover"
    zh:PostCall(2, {})
    Equal(zh:Texts()[1], "坐骑：Test Uncollected", "Chinese mount name line")
    Equal(zh:Texts()[2], "未拥有", "Chinese uncollected line is the bare status word")
    local wrong = NewEnv({ project = PROJECT_MISTS, locale = "zhCN", core = false })
    wrong:Login()
    Check(wrong.messages[1]:find("无限服", 1, true), "Chinese wrong-client notice (client locale)")
end

-- 11. Without Core -------------------------------------------------------------
do
    local bare = NewEnv({ core = false })
    bare:Login()
    bare:Login()
    Check(bare.YiboMountsForeverDB == nil, "save not initialized without Core")
    Check(not bare.ns.Tooltip.initialized, "no tooltip hooks without Core")
    Equal(bare.GameTooltip.hookCount + bare.ItemRefTooltip.hookCount + bare.secureHooks, 0, "no hooks without Core")
    Check(next(bare.postCalls) == nil, "no post-calls without Core")
    Equal(#bare.messages, 1, "Core notice printed once")
    Check(bare.messages[1]:find("requires an initialized YiboCore", 1, true), "Core notice")
    Check(not bare.messages[1]:find("Standalone source", 1, true), "does not promise standalone source tooltips")
    Equal(bare.ns.CollectionState:Get(nil, 1309208), nil, "no status without Core")

    local old = NewEnv()
    old.YiboCore.CheckAPIVersion = function() return false, 12 end
    old:Login()
    Check(not old.ns.Tooltip.initialized, "incompatible Core keeps hooks off")
    Equal(#old.YiboCore.printed, 1, "incompatible Core prints the notice through Core")
end

-- 12. Missing / failing client APIs never raise ------------------------------
do
    local bare = NewEnv({ journal = false, cUnitAuras = false, tdp = false, enum = false })
    bare:Login()
    Check(bare.ns.Tooltip.initialized, "loads and initializes with missing APIs")
    Check(bare.GameTooltip.scripts.OnTooltipSetUnit, "falls back to OnTooltipSetUnit without TooltipDataProcessor")
    local t = bare.GameTooltip
    t:Reset()
    t.unit = "mouseover"
    t:Fire("OnTooltipSetUnit")
    t:SetHyperlink("|Hspell:1309208|h[x]|h")
    t:SetHyperlink("|Hmount:3111|h[x]|h")
    t:SetUnitAura("target", 1)
    t:SetUnitBuffByAuraInstanceID("target", 1)
    Equal(#t.lines, 0, "no lines and no errors without journal/aura APIs")

    local broken = NewEnv({ unitBuff = function() error("restricted") end, cUnitAuras = false })
    broken.C_MountJournal.GetMountIDs = function() error("restricted") end
    broken.C_MountJournal.GetMountInfoByID = function() error("restricted") end
    broken:Login()
    local b = broken.GameTooltip
    b:Reset()
    b.unit = "mouseover"
    broken:PostCall(2, {})
    broken:PostCall(1, { id = 1309208 })
    broken:PostCall(23, { id = 3111 })
    b:SetUnitBuff("target", 1)
    Equal(#b.lines, 0, "erroring APIs are contained and stay silent")

    local tuple = NewEnv({ cUnitAuras = false, unitBuff = function(unit, index)
        if unit == "mouseover" and index == 1 then
            return "天蓝傲爪", 1, 0, nil, 0, 0, "player", false, false, 1309208
        end
    end })
    tuple:Login()
    tuple.GameTooltip:Reset()
    tuple.GameTooltip.unit = "mouseover"
    tuple:PostCall(2, {})
    Equal(tuple:Texts()[2], COLLECTED, "UnitBuff tuple fallback reads spellId")

    local noScript = NewEnv({ noHasScript = true, tdp = false })
    noScript:Login()
    Check(noScript.ns.Tooltip.initialized, "GameTooltip without HasScript still initializes")
end

-- 13. Faction rule (same as Mists): opposite-faction negative is unknown ------
do
    local f = NewEnv()
    f.journalData[4000].factionSpecific, f.journalData[4000].faction = true, 0 -- Horde
    f:Login()
    f.GameTooltip:Reset()
    f:PostCall(1, { id = 1300000 })
    Equal(#f.GameTooltip.lines, 0, "opposite-faction uncollected entry is unknown")
    f.journalData[4000].faction = 1 -- Alliance (player faction)
    f.ns.CollectionState:Invalidate()
    f.GameTooltip:Reset()
    f:PostCall(1, { id = 1300000 })
    Equal(f:Texts()[1], UNCOLLECTED, "same-faction uncollected entry is shown")
end

-- 14. ItemRefTooltip (clicked chat link) ------------------------------------
do
    local r = NewEnv()
    r:Login()
    local ref, game = r.ItemRefTooltip, r.GameTooltip
    local link = "|cff71d5ff|Hspell:1309208:0|h[天蓝傲爪]|h|r"
    -- Clicked link: SetHyperlink plus the Spell post-call on ItemRefTooltip.
    ref:Reset()
    ref:SetHyperlink(link)
    r:PostCall(1, { id = 1309208 }, ref)
    ref:Fire("OnTooltipSetHyperlink", link)
    Equal(#ref.lines, 1, "ItemRefTooltip gets the status once across link hook, post-call and script")
    Equal(r:Texts(ref)[1], COLLECTED, "ItemRefTooltip collected status")
    Equal(#game.lines, 0, "ItemRefTooltip lines do not leak to GameTooltip")
    r:PostCall(23, { id = 4000 }, ref)
    Equal(r:Texts(ref)[2], UNCOLLECTED, "Mount post-call on ItemRefTooltip")
    -- Clearing resets ItemRefTooltip markers so the next link renders again.
    ref:Fire("OnHide")
    Check(ref.__yiboMountsSignature == nil and ref.__yiboMountsCollectionSignature == nil, "ItemRefTooltip OnHide clears markers")
    ref:Reset()
    r:PostCall(1, { id = 1309208 }, ref)
    Equal(#ref.lines, 1, "ItemRefTooltip renders again after clear")
    -- Hovering the same link in chat (GameTooltip) still works independently.
    game:Reset()
    game:SetHyperlink(link)
    r:PostCall(1, { id = 1309208 })
    Equal(#game.lines, 1, "GameTooltip chat-link hover gets the status once")
    -- Unit data is never applied to ItemRefTooltip.
    r.auras.mouseover = { { spellId = 1309208, isHelpful = true } }
    ref:Reset()
    ref.unit = "mouseover"
    r:PostCall(2, {}, ref)
    Equal(#ref.lines, 0, "Unit post-call ignores ItemRefTooltip")
    -- Other tooltips stay untouched.
    local other = NewTooltip(r)
    r:PostCall(1, { id = 1309208 }, other)
    Equal(#other.lines, 0, "unrelated tooltip frames are ignored")
    -- Missing ItemRefTooltip global: GameTooltip-only install still works.
    local noRef = NewEnv()
    noRef.ItemRefTooltip = nil
    noRef:Login()
    noRef.GameTooltip:Reset()
    noRef:PostCall(1, { id = 1309208 })
    Equal(#noRef.GameTooltip.lines, 1, "works without ItemRefTooltip")
end

-- 15. Native source text (GetMountInfoExtraByID field 3) --------------------
do
    local s = NewEnv()
    s.journalData[3111].source = "|cFFFFD200掉落：|r 某首领|n|cFFFFD200地区：|r 某地区\n  \n"
    s.journalData[3111].description = "Description text is never used as source"
    s.journalData[4000].source = "   "
    s.journalData[3130].source = SECRET
    s:Login()
    local t = s.GameTooltip
    local function Spell(id, tooltip)
        tooltip = tooltip or t
        tooltip:Reset()
        s:PostCall(1, { id = id }, tooltip)
        return s:Texts(tooltip), tooltip
    end
    local lines, tooltip = Spell(1309208)
    Equal(#lines, 3, "native source split into two lines plus status")
    Equal(lines[1], "|cFFFFD200掉落：|r 某首领", "first native source line kept verbatim (trimmed)")
    Equal(lines[2], "|cFFFFD200地区：|r 某地区", "second native source line")
    Equal(lines[3], COLLECTED, "status follows the source lines")
    Equal(tooltip.lines[1].wrap, true, "native source line wraps")
    Equal(#Spell(1300000), 1, "whitespace-only source is skipped")
    Equal(#Spell(1309405), 1, "secret source is skipped")
    Equal(Spell(1309405)[1], COLLECTED, "status still shown when source is secret")

    -- Link / ItemRef / Mount paths render the same block once.
    local ref = s.ItemRefTooltip
    ref:Reset()
    ref:SetHyperlink("|Hspell:1309208|h[x]|h")
    s:PostCall(1, { id = 1309208 }, ref)
    s:PostCall(23, { id = 3111 }, ref)
    Equal(#ref.lines, 3, "ItemRefTooltip: source + status once across all paths")

    -- Unit hover: name, source, status.
    s.auras.mouseover = { { spellId = 1309208, isHelpful = true } }
    t:Reset()
    t.unit = "mouseover"
    s:PostCall(2, {})
    lines = s:Texts()
    Equal(#lines, 4, "unit hover: name + source + status")
    Equal(lines[1], "Mount: 天蓝傲爪", "unit hover name first")
    Equal(lines[2], "|cFFFFD200掉落：|r 某首领", "unit hover source second")

    -- Source shows even when the status is hidden by settings or unknown.
    s.ns:GetSettings().collectionStatus.showCollected = false
    lines = Spell(1309208)
    Equal(#lines, 2, "source lines shown without the status line")
    s.ns:GetSettings().collectionStatus.showCollected = true
    s.journalData[4001].source = "Vendor"
    s.ns.CollectionState:Invalidate()
    lines = Spell(1300001)
    Equal(#lines, 1, "unknown status: source only")
    Equal(lines[1], "Vendor", "plain single-line source")

    -- Never in the Mount Journal.
    t:Reset()
    t:SetMountBySpellID(1309208)
    s:PostCall(1, { id = 1309208 })
    Equal(#t.lines, 3, "native source and status shown in the Mount Journal")
    s.MountJournal = { name = "MountJournal" }
    t:Reset()
    t.owner = { GetParent = function() return s.MountJournal end }
    s:PostCall(23, { id = 3111 })
    Equal(#t.lines, 3, "native source and status shown for journal-owned post-calls")
    t.owner = nil

    -- Erroring or missing GetMountInfoExtraByID never raises.
    s.journalData[3111].extraError = true
    Equal(Spell(1309208)[1], COLLECTED, "erroring extra API: status only")
    s.journalData[3111].extraError = nil
    s.C_MountJournal.GetMountInfoExtraByID = nil
    Equal(#Spell(1309208), 1, "missing extra API: status only")

    -- Escaped pipes are not split; |n inside text is a line break.
    local state = s.ns.CollectionState
    s.C_MountJournal.GetMountInfoExtraByID = function(id)
        if id == 3111 then return 1, "", "A || B|nC" end
        return 1, "", ""
    end
    lines = Spell(1309208)
    Equal(lines[1], "A || B", "escaped pipe kept verbatim")
    Equal(lines[2], "C", "|n splits lines")
    Check(type(state.GetNativeSource) == "function", "adapter exposes GetNativeSource")

    -- A curated catalog record wins over native text.
    local c = NewEnv()
    c.journalData[3111].source = "Native text"
    c.ns.Data.mounts.azure = { name = { enUS = "Azure" }, primarySourceID = "s1",
        sources = { { sourceID = "s1", type = "vendor",
            path = { { kind = "npc", labels = { enUS = "Curated Vendor" } } } } } }
    c.ns.Data.mountKeyBySpellID[1309208] = "azure"
    c:Login()
    c.GameTooltip:Reset()
    c:PostCall(1, { id = 1309208 })
    local catalogLines = c:Texts()
    Check(#catalogLines >= 2, "catalog record renders its own source lines")
    Equal(catalogLines[1], "Vendor: Curated Vendor", "curated source line comes first")
    Equal(catalogLines[#catalogLines], COLLECTED, "catalog record keeps the status line")
    for _, text in ipairs(catalogLines) do Check(text ~= "Native text", "catalog record suppresses native source") end

    -- Mists-style target (flags off): no native source, no name line.
    local m = NewEnv()
    m.journalData[3111].source = "Native text"
    m.ns.Target.nativeSourceLines = nil
    m.ns.Target.mountNameOnUnitHover = nil
    m:Login()
    m.GameTooltip:Reset()
    m:PostCall(1, { id = 1309208 })
    Equal(#m.GameTooltip.lines, 1, "flag off: status only")
    m.auras.mouseover = { { spellId = 1309208, isHelpful = true } }
    m.GameTooltip:Reset()
    m.GameTooltip.unit = "mouseover"
    m:PostCall(2, {})
    Equal(m:Texts()[1], "Mount: 天蓝傲爪", "unit hover name is shared across targets")
    Equal(m.ns.Target:GetCapabilityState("nativeSourceText"), "unverified", "nativeSourceText capability is unverified")
end

-- B-006. Compact sources on the real generated catalog (zhCN) ----------------
do
    local function Render(faction, spellID, settings, language)
        local e = NewEnv({ generatedCatalog = true, language = language or "zh", locale = language == "en" and "enUS" or "zhCN" })
        e.UnitFactionGroup = function() return faction end
        e:Login()
        for key, value in pairs(settings or {}) do e.ns:GetSettings().collectionStatus[key] = value end
        e.GameTooltip:Reset()
        e:PostCall(1, { id = spellID })
        return e:Texts(), e
    end

    -- Brown Horse (458): 4 Stormwind breeders -> one line naming the capital
    -- vendor in Chinese, continent dropped, plus one condition line.
    local lines, e = Render("Alliance", 458)
    Equal(lines[1], "声望｜艾尔文森林 › 凯蒂·亨特 +3", "equivalent vendors fold; capital vendor first; Chinese NPC")
    Equal(e.GameTooltip.lines[1].wrap, false, "folded vendor count stays on the source line")
    Equal(lines[2], "暴风城 崇拜 · 联盟", "one condition line")
    Equal(#lines, 2, "brown horse: 2 source lines (was 8); mock journal has no status for it")
    Equal(e.ns.Catalog:GetBySpellID(458).primarySourceID, "att-2", "Katie Hunter is the primary source")

    -- Pack Kodo (1301636): one vendor per faction; local route first,
    -- condition and cost share one line.
    lines = Render("Horde", 1301636)
    Equal(#lines, 4, "kodo: both vendors and details")
    Check(lines[3]:find("休伊·阳光谷", 1, true) and lines[4]:find("联盟", 1, true), "alliance path retained")
    Check(lines[1]:find("奥卡玛什", 1, true) ~= nil, "horde sees the horde vendor")
    Check(lines[2]:find("崇拜", 1, true) and lines[2]:find("费用：", 1, true), "condition and cost on one line")
    lines = Render("Alliance", 1301636)
    Check(lines[1]:find("休伊·阳光谷", 1, true) ~= nil, "alliance sees the alliance vendor")
    lines = Render("Horde", 1303075)
    Check(lines[1]:find("泰拉娜·爪蹄", 1, true) ~= nil, "Lavender Kodo vendor in Chinese")

    lines = Render("Horde", 1301636, nil, "en")
    Check(lines[1]:find("Okamache", 1, true) ~= nil, "English Pack Kodo horde vendor")
    lines = Render("Alliance", 1301636, nil, "en")
    Check(lines[1]:find("Huey Sunnydale", 1, true) ~= nil, "English Pack Kodo alliance vendor")
    lines = Render("Horde", 1303075, nil, "en")
    Check(lines[1]:find("Tylana Clawhoof", 1, true) ~= nil, "English Lavender Kodo vendor")

    -- Distinct routes are not folded: class + quest stay two lines.
    lines = Render("Alliance", 5784) -- Felsteed
    Equal(lines[1], "职业｜术士", "class route")
    Equal(lines[2], "任务｜贫瘠之地 › 召唤地狱战马", "quest route in Chinese, continent dropped")

    -- Boss drop: instance and boss in Chinese.
    lines = Render("Alliance", 17481)
    Equal(lines[1], "掉落｜斯坦索姆 › 瑞文戴尔男爵", "instance and boss in Chinese")

    -- Cost hidden, source shown: no detail line for cost-only routes.
    lines = Render("Horde", 1301636, { showCost = false })
    Check(lines[2]:find("杜隆塔尔补给后勤部 崇拜", 1, true) and lines[2]:find("部落", 1, true) and not lines[2]:find("费用", 1, true), "showCost off drops the cost part only")

    -- Every catalog mount: at most 4 source lines (2 routes x 2) + overflow line.
    local all = NewEnv({ generatedCatalog = true, language = "zh", locale = "zhCN" })
    all:Login()
    local worst = 0
    for spellID in pairs(all.ns.Data.mountKeyBySpellID) do
        all.GameTooltip:Reset()
        all:PostCall(1, { id = spellID })
        local count = #all.GameTooltip.lines
        if count > worst then worst = count end
    end
    Check(worst <= 5, "no catalog mount exceeds 5 source lines (worst " .. worst .. ")")

    -- Mists-style target (flag off) keeps the full listing.
    local full = NewEnv({ generatedCatalog = true, language = "zh", locale = "zhCN" })
    full.ns.Target.compactSources = nil
    full:Login()
    full.GameTooltip:Reset()
    full:PostCall(1, { id = 458 })
    Equal(#full.GameTooltip.lines, 8, "flag off: all 4 vendors listed (2 lines each)")
end

print("PASS: " .. passed .. " Forever checks (TOC load order, wrong-client stop, single init, journal status, settings, journal suppression, auras, mount name, ItemRefTooltip, native source, no MoP leakage, missing APIs, compact sources)")
