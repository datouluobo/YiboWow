local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local function Count(values) local n = 0; for _ in pairs(values) do n = n + 1 end; return n end
local function Start(saved, configure, alias)
    local e, c, fire, flush, load = Boot("Retail", saved, nil, configure, alias)
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN"); flush()
    return e, c, fire, flush, load
end
-- Retail's only source manifest is YiboCore_Mainline.toc (AGENTS.md: no `_Retail.toc`
-- alias). Expected version, API, capabilities, domains and fields are derived from that
-- manifest and the sources it loads, so feature growth updates the expectation.
local function ReadFile(path) local f = assert(io.open(path)); local s = f:read("*a"); f:close(); return s end
local manifestText = ReadFile("YiboCore/YiboCore_Mainline.toc")
Check(io.open("YiboCore/YiboCore_Retail.toc") == nil, "no _Retail.toc alias exists beside the Mainline manifest")
local manifestFiles, manifestDomains, expectedCapabilities = {}, {}, {}
for line in manifestText:gmatch("[^\r\n]+") do
    if line:match("%.lua$") then
        local path = "YiboCore/" .. line:gsub("\\", "/")
        manifestFiles[#manifestFiles + 1] = path
        if path:match("^YiboCore/Data/Domains/") then manifestDomains[#manifestDomains + 1] = path end
        for name in ReadFile(path):gmatch('Capabilities:Register%("([%w%-]+)"') do expectedCapabilities[name] = true end
    end
end
local expectedVersion = manifestText:match("## Version: ([%d%.]+)")
local expectedAPI = tonumber(ReadFile("YiboCore/Bootstrap.lua"):match("Core%.API_VERSION = (%d+)"))
-- The former `_Retail.toc`/native-alias split is gone: Mainline is the single manifest.
for _, alias in ipairs({ false }) do
    for _, language in ipairs({ "zhCN", "enUS" }) do
        local e,c,fire,flush = Start(nil, function(env)
            env.GetLocale = function() return language end
            env.UnitClass = function() return "Hunter", "HUNTER", 3 end
            env.UnitRace = function() error("not part of directory collection") end
            env.IsInGuild = env.UnitRace; env.GetZoneText = env.UnitRace
            env.GetNumSkillLines = env.UnitRace; env.GetAverageItemLevel = env.UnitRace
        end, alias)
        Check(c:IsInitialized() and c:GetVersion() == expectedVersion and c.API_VERSION == expectedAPI, "Retail starts via source/native alias")
        Check(e.YiboCoreRetailDB == c.Database:GetDB() and e.YiboCoreDB.sentinel == "mists" and e.YiboCoreForeverDB.sentinel == "forever", "independent store, other targets untouched")
        Check(e.YiboCoreRetailDB.clientScope.target == "Retail" and e.YiboCoreRetailDB.clientScope.projectID == 1, "Retail scope stamped")
        local declared = true
        for name in pairs(expectedCapabilities) do declared = declared and c:HasCapability(name, 1) end
        Check(declared and Count(c.Capabilities._items) == Count(expectedCapabilities) and c:HasCapability("account-surface-realm-scope", 1)
            and c:HasCapability("character-identity-cache", 1) and c:HasCapability("account-identity-context", 1)
            and c:HasCapability("character-identity", 2) and not c:HasCapability("profession-profile")
            and not c:HasCapability("calendar-day-query"), "only implemented infrastructure declared")
        Check(#c.DataDomains:GetDefinitions() == #manifestDomains and c.DataDomains._definitions.identity ~= nil
            and c.DataDomains._definitions.location == nil and c.DataDomains._definitions.professions == nil,
            "only the manifest's Core domains (directory identity first) are registered")
        local row = c.Characters:GetCurrent()
        Check(row.id == e.TEST_GUID and row.class == "HUNTER" and row.domains.identity.state == "known", "real native GUID and class retained")
        Check(row.domains.identity.data.race == nil and row.domains.identity.data.guild == nil and row.domains.location == nil, "no optional or retired collectors fabricated")
        e.UnitLevel = function() return 66 end; fire("PLAYER_LEVEL_UP"); flush()
        Check(c.Characters:GetCurrent().level == 66 and c.Characters:GetCurrent().domains.identity.data.level == 66, "Retail level event refreshes directory before projection")
        local fields = c.Fields:GetByConsumer("character-archive")
        -- Applicable = archive field definitions whose domain this manifest loaded and whose
        -- `requires` target feature Retail declares (Core.Target:Has).
        local expectedFields = {}
        for definition in ReadFile("YiboCore/Data/Fields/CharacterArchive.lua"):gmatch('Register%(%{ id = "[^\n]*') do
            local id, domain = definition:match('id = "([%w%.%-]+)", consumer = "character%-archive", domain = "([%w%-]+)"')
            local requires = definition:match('requires = "([%w%.%-]+)"')
            if id and c.DataDomains._definitions[domain] and (not requires or c.Target:Has(requires)) then expectedFields[id] = true end
        end
        local registered = {}
        for _, field in ipairs(fields) do registered[field.id] = true end
        local sameFields = Count(registered) == Count(expectedFields)
        for id in pairs(expectedFields) do sameFields = sameFields and registered[id] == true end
        Check(sameFields and fields[1].id == "character.identity" and registered["character.level"], "Retail only registers applicable fields")
        Check(#c.AddonCatalog == 1 and c.AddonCatalog[1].name == "YiboBeastPaths" and next(c.CharacterCleanup.EXPECTED_OWNERS) == nil, "existing routes only, no future pet owner")
        Check(c.Characters:ImportLegacyCharacter("YiboBeastPaths", "ProbeCharacter-ProbeRealm", { name = "ProbeCharacter", realm = "ProbeRealm" }) == nil, "Retail cannot import legacy identity")
        local ready = 0; c.Events:Register("CORE_READY", "repeat", function() ready = ready + 1 end)
        local db = c.Database:GetDB(); Check(c:Initialize() and c:Initialize() and ready == 0 and c.Database:GetDB() == db, "repeat init retains committed store and ready count")
        for _, page in ipairs({ "overview", "characters", "settings", "help", "about" }) do
            c.AccountView:ShowPage(page); flush()
            Check(c.AccountView.activePageID == page and not c.AccountView._pages[page].lastError, "Retail shared page renders: " .. page)
        end
        local id = e.TEST_GUID
        e.TEST_GUID = "Player-R2-2"; e.GetRealmName = function() return "OtherRealm" end; fire("PLAYER_ENTERING_WORLD"); flush()
        Check(#c.Characters:GetAll() == 2 and c.Characters:Get(id).realm == "ProbeRealm", "same name cross-realm remains separate GUIDs")
        e.UnitGUID = function() return nil end; fire("PLAYER_ENTERING_WORLD")
        Check(c.Characters:GetCurrentID() == nil and #c.Characters:GetAll() == 2, "temporary GUID loss creates no name fallback")
        local old = c.Characters:Get("Player-R2-2").domains.identity
        Check(old.data.name == "ProbeCharacter", "temporary native failure retains prior identity data")
    end
end
for _, target in ipairs({ "Retail", "Mists", "Forever" }) do
    for _, project in ipairs({ 1, 19, 18, 999 }) do
        local expected = ({ Retail=1, Mists=19, Forever=18 })[target]
        local e,c,fire = Boot(target,nil,project)
        fire("ADDON_LOADED")
        Check(c:IsInitialized() == (project == expected), "actual product identity gates each manifest")
        if project ~= expected then Check(c.Database:GetDB() == nil and not c.Registry:Get("YiboCore"), "wrong product stops before store and registration") end
    end
end
for _, saved in ipairs({
    { schemaVersion = 11, settings = {} },
    { schemaVersion = 11, clientScope = { target = "Mists", projectID = 19 } },
    { schemaVersion = 11, clientScope = { target = "Retail", projectID = 19 } },
    { schemaVersion = 999, clientScope = { target = "Retail", projectID = 1 } },
    { schemaVersion = 11, clientScope = { target = "Retail", projectID = 1 }, characters = "bad" },
}) do
    local e,c = Start(saved)
    Check(not c:IsInitialized() and e.YiboCoreRetailDB == saved, "ambiguous, mismatched, future or malformed save preserved")
    Check(c.Database:GetDB() == nil and not c.Registry:Get("YiboCore"), "failed preflight never commits or registers")
end
do
    local saved = { schemaVersion = 11, clientScope = { target = "Retail", projectID = 1 }, settings = { language = "en" },
        characters = { byID = { Old = { id = "Old", name = "Old", realm = "Elsewhere" } }, aliases = {}, seenOrder = {} } }
    local e,c = Start(saved)
    Check(c:IsInitialized() and e.YiboCoreRetailDB == saved and c.Characters:Get("Old") ~= nil and c.Locale:GetLanguage() == "en", "stamped compatible Retail data restores in place")
end
do
    local e,c,fire,flush = Start(nil, function(env) env.TEST_GUID = nil end)
    Check(c:IsInitialized() and c.Characters:GetCurrentID() == nil and #c.Characters:GetAll() == 0, "pending GUID permits infrastructure without invented character")
    e.TEST_GUID = "Player-R2-Late"; fire("PLAYER_ENTERING_WORLD"); flush()
    Check(c.Characters:GetCurrent().id == e.TEST_GUID and c.Characters:GetCurrent().domains.identity.state == "known", "late GUID collects directory identity once ready")
end
do
    local e,c = Start({}, function(env) env.WOW_PROJECT_MAINLINE = nil end)
    Check(not c:IsInitialized() and next(e.YiboCoreRetailDB) == nil, "missing real product constant stops write")
end
print("CoreRetailR2 Spec passed: " .. checks .. " checks (real three-target manifests; Retail directory/store/UI and wrong-product guards)")
