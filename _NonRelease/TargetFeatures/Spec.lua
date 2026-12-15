-- Version-by-version Core check (A7). For EACH target, loads the real
-- YiboCore_<Target>.toc in the synthetic client and asserts:
--   * registered archive fields and data domains equal Expected/<Target>.lua;
--   * every field with `requires` satisfies that target's feature declaration;
--   * every target secondary-profession entry maps to a registered field (or
--     is correctly absent because its feature/domain is absent);
--   * YiboCore/Docs/各客户端版本功能清单.md equals the three declarations;
--   * no archaeology on Forever/Retail, no first aid on Retail;
--   * saved visibility for an unavailable field is ignored on read and kept;
--   * Forever discovers an extra secondary profession from captured data.
-- Run from the workspace root: lua _NonRelease/TargetFeatures/Spec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local TARGETS = { "Forever", "Mists", "Retail" }
local MANIFESTS = { Forever = "YiboCore_Forever.toc", Mists = "YiboCore_Mists.toc", Retail = "YiboCore_Mainline.toc" }

local function Sorted(list) local copy = {}; for i, v in ipairs(list) do copy[i] = v end; table.sort(copy); return copy end
local function SameList(a, b)
    a, b = Sorted(a), Sorted(b)
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end
local function Join(list) return table.concat(Sorted(list), ",") end

-- 1. Parse the feature document (machine-readable table).
local VALUES = { ["有"] = true, ["无"] = false, ["待验"] = "unverified" }
local doc, docOrder = { Forever = {}, Mists = {}, Retail = {} }, {}
-- Lua 5.1 on Windows opens paths in the ANSI code page; the doc name is
-- Chinese, so find it through the shell by an ASCII-only glob instead.
local function ReadDoc()
    local direct = io.open("YiboCore/Docs/各客户端版本功能清单.md", "rb")
    if direct then local t = direct:read("*a"); direct:close(); return t end
    local pipe = io.popen('powershell -NoProfile -Command "[Console]::OutputEncoding=[Text.Encoding]::UTF8; '
        .. "Get-ChildItem YiboCore/Docs -Filter '*.md' | Where-Object { (Get-Content $_.FullName -TotalCount 1 -Encoding UTF8) -match 'Forever / Mists / Retail' } | "
        .. 'ForEach-Object { [IO.File]::ReadAllText($_.FullName) }"')
    local t = pipe and pipe:read("*a"); if pipe then pipe:close() end
    return t
end
local text = assert(ReadDoc(), "feature document not found")
Check(text:find("| 功能 ID |", 1, true), "feature document located")
local inTable = false
for line in text:gmatch("[^\n]+") do
    line = line:gsub("\r$", "")
    if line:find("^| 功能 ID |") then inTable = true
    elseif inTable and not line:find("^|") then inTable = false
    elseif inTable and not line:find("^|%-") then
        local cells = {}
        for cell in line:gmatch("|([^|]*)") do cells[#cells + 1] = cell:match("^%s*(.-)%s*$") end
        local id = cells[1] and cells[1]:match("^`([^`]+)`$")
        if id then
            docOrder[#docOrder + 1] = id
            for index, target in ipairs(TARGETS) do
                local value = VALUES[cells[2 + index]]
                Check(value ~= nil, "doc value for " .. id .. "/" .. target .. " is 有/无/待验, got " .. tostring(cells[2 + index]))
                doc[target][id] = value
            end
        end
    end
end
Check(#docOrder >= 30, "feature table parsed (" .. #docOrder .. " rows)")

local function Configure(env)
    env.TEST_GUID = "Player-TF-1"
end

local cores = {}
for _, target in ipairs(TARGETS) do
    local expected = dofile("_NonRelease/TargetFeatures/Expected/" .. target .. ".lua")
    local env, core, event, flush = Boot(target, nil, nil, Configure, nil, nil, MANIFESTS[target])
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); flush()
    Check(core:IsInitialized(), target .. ": real manifest initializes")
    Check(core:HasCapability("target-features", 1) and core:HasCapability("fields", 2), target .. ": capabilities")
    Check(core.Target:GetID() == target, target .. ": Core.Target:GetID")
    cores[target] = { env = env, core = core, event = event, flush = flush, expected = expected }

    -- 2. Declarations equal the document (both directions).
    local declared = core.Target:GetFeatures()
    for id, value in pairs(doc[target]) do
        Check(declared[id] == value, target .. ": " .. id .. " declared " .. tostring(declared[id]) .. ", doc says " .. tostring(value))
    end
    for id in pairs(declared) do Check(doc[target][id] ~= nil, target .. ": declared feature " .. id .. " missing from the doc") end
    -- Has() treats unverified as absent.
    for id, value in pairs(declared) do
        Check(core.Target:Has(id) == (value == true), target .. ": Has(" .. id .. ") follows declaration")
    end

    -- 3. Registered fields / domains equal the expected baseline.
    local fields, byID = {}, {}
    for _, field in ipairs(core.Fields:GetByConsumer("character-archive")) do fields[#fields + 1] = field.id; byID[field.id] = field end
    Check(SameList(fields, expected.archiveFields), target .. ": archive fields " .. Join(fields) .. " ~= expected " .. Join(expected.archiveFields))
    local domains = {}
    for _, definition in ipairs(core.DataDomains:GetDefinitions()) do domains[#domains + 1] = definition.id end
    Check(SameList(domains, expected.domains), target .. ": domains " .. Join(domains) .. " ~= expected " .. Join(expected.domains))
    local slots = core.Target:GetProfessionSlots()
    Check(slots.primary == expected.professionSlots.primary and slots.secondary == expected.professionSlots.secondary, target .. ": profession slots")

    -- 4. Every `requires` holds on this target.
    for _, field in pairs(core.Fields._definitions) do
        if field.requires then Check(core.Target:HasAll(field.requires), target .. ": " .. field.id .. " requires unmet feature") end
    end
    -- 5. Target profession entries map to registered fields, or are absent
    -- for a stated reason (feature not present or domain not loaded).
    local professionDomain = core.DataDomains._definitions.professions ~= nil
    for _, entry in ipairs(core._private.secondaryProfessions or {}) do
        local registered = core.Fields._definitions[entry.field] ~= nil
        local shouldExist = professionDomain and core.Target:Has(entry.feature)
        Check(registered == shouldExist, target .. ": " .. entry.field .. " registered=" .. tostring(registered) .. " expected=" .. tostring(shouldExist))
        Check(type(entry.skillLine) == "number" and doc[target][entry.feature] ~= nil, target .. ": " .. entry.field .. " uses a declared feature")
    end
    for _, id in ipairs(expected.absentFields) do Check(byID[id] == nil and core.Fields._definitions[id] == nil, target .. ": " .. id .. " absent") end
end

-- 6. Required product facts.
Check(not cores.Forever.core.Target:Has("profession.archaeology"), "Forever has no archaeology")
Check(cores.Retail.core.Target:Has("profession.archaeology"), "Retail has archaeology")
Check(not cores.Retail.core.Fields._definitions["character.archaeology"].defaultVisible, "Retail archaeology is optional")
Check(not cores.Retail.core.Target:Has("profession.first-aid"), "Retail has no first aid")
Check(cores.Retail.core.Target:GetFeatureState("profession.first-aid") == "absent", "Retail first aid is declared absent, not unverified")
Check(cores.Forever.core.Target:Has("guild-bank") and cores.Forever.core.Target:Has("transmog"), "Forever has guild bank and transmog")
Check(cores.Mists.core.Target:Has("profession.archaeology") and cores.Mists.core.Target:Has("profession.first-aid"), "Mists keeps archaeology and first aid")

-- 7. Identical copy-pasted target data is a regression (the archaeology bug
-- came from Forever/Fields.lua being a copy of Mists/Fields.lua).
local function Read(path) local h = assert(io.open(path, "rb")); local t = h:read("*a"); h:close(); return t end
Check(Read("YiboCore/Forever/Fields.lua") ~= Read("YiboCore/Mists/Fields.lua"), "Forever/Fields.lua is not a copy of Mists/Fields.lua")
local declarations = {}
for _, target in ipairs(TARGETS) do
    local parts = {}
    for _, id in ipairs(docOrder) do parts[#parts + 1] = id .. "=" .. tostring(doc[target][id]) end
    declarations[target] = table.concat(parts, ";")
end
Check(declarations.Forever ~= declarations.Mists and declarations.Forever ~= declarations.Retail and declarations.Mists ~= declarations.Retail, "target declarations are distinct")

-- 8. Saved visibility for an unavailable field is ignored on read and kept.
do
    local saved = { schemaVersion = 11, settings = { accountView = { characterArchive = {
        fields = { ["character.archaeology"] = true, ["character.fishing"] = false, archaeology = true },
        previewFields = { ["character.archaeology"] = true } } } } }
    local _, core, event, flush = Boot("Forever", saved, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    local helpers = core.AccountView._internal
    for _, preview in ipairs({ false, true }) do
        for _, field in ipairs(helpers.GetArchiveFields(preview, core.Characters:GetAll())) do
            Check(field.id ~= "character.archaeology", "saved archaeology visibility ignored on Forever (preview=" .. tostring(preview) .. ")")
            if not preview then Check(field.id ~= "character.fishing", "other saved choices still apply") end
        end
    end
    local stored = core.Database:GetDB().settings.accountView.characterArchive
    Check(stored.fields["character.archaeology"] == true and stored.previewFields["character.archaeology"] == true, "saved choice kept for a later target change")
    core.AccountView:ShowSettings("display"); flush()
    Check(not core.AccountView._pages.settings.lastError, "display settings render: " .. tostring(core.AccountView._pages.settings.lastError))
end

-- 9. Forever: a secondary profession outside the static list becomes a
-- column from captured data; Mists never does this.
for _, target in ipairs({ "Forever", "Mists" }) do
    local profile = { [1] = { id = 197, slot = 1 }, [3] = { id = 129, slot = 3 }, [6] = { id = 2906, slot = 6 } }
    local function ConfigureProfessions(env)
        env.TEST_GUID = "Player-TF-2"
        env.IsLoggedIn = function() return true end
        env.GetServerTime = function() return 1800000000 end
        env.GetProfessions = function()
            if target == "Forever" then return 1, nil, 3, nil, nil, 6, nil end
            return 1, nil, nil, nil, nil, 3
        end
        env.GetProfessionInfo = function(index)
            local row = target == "Forever" and profile[index] or ({ [1] = profile[1], [3] = { id = 129, slot = 6 } })[index]
            if not row then return nil end
            local name = row.id == 2906 and "露营" or ("P" .. row.id)
            if target == "Forever" then return name, 136000 + row.id, 10, 75, nil, nil, row.id end
            return name, 136000 + row.id, 10, 75, nil, nil, row.id
        end
    end
    local _, core, event, flush = Boot(target, nil, nil, ConfigureProfessions)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); event("SKILL_LINES_CHANGED"); flush()
    local found
    for _, field in ipairs(core.Fields:GetByConsumer("character-archive")) do if field.id == "character.profession.2906" then found = field end end
    if target == "Forever" then
        Check(found and found.title == "露营", "Forever discovers a captured secondary profession column with its native name")
        local current = core.Characters:GetCurrent()
        Check(core.Fields:FormatValue(current, found) == "10", "discovered column shows the skill level")
        Check(found.defaultVisible == true and found.defaultPreviewVisible == false, "discovered column: table on, hover off")
        -- Reload: discovery from saved data before any new capture.
        local saved = core.Defaults:Copy(core.Database:GetDB())
        local _, restored, revent, rflush = Boot(target, saved, nil, Configure)
        revent("ADDON_LOADED"); rflush()
        Check(restored.Fields._definitions["character.profession.2906"] ~= nil, "discovered column restored from saved data after reload")
    else
        Check(found == nil, "Mists does not create dynamic profession columns")
    end
end

print("PASS TargetFeatures: " .. checks .. " checks (" .. #docOrder .. " features x 3 targets, real manifests)")
