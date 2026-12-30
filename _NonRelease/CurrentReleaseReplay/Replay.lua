-- Generic packaged replay against the CURRENT source build (2026-12-10 replay policy).
-- Run through Run.ps1, which builds the packages into a temporary directory and passes:
--   lua Replay.lua <addon> <target> <coreRoot> <cleanRoot> [<overlayRoot> <fromVersion>]
-- Nothing here is frozen: Core and the addon come from Tools/Build-ReleasePackages.ps1
-- output of the working tree; the overlay start is an archived package used only as the
-- pre-existing install that the new package is extracted over (old files kept).
local H = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local addon, target, coreRoot, cleanRoot, overlayRoot, fromVersion = unpack(arg)
assert(addon and target and coreRoot and cleanRoot, "usage: Replay.lua <addon> <target> <coreRoot> <cleanRoot> [<overlayRoot> <fromVersion>]")
local C = H.Checker(string.format("%s %s current-build replay", addon, target))
local Check = C.Check
local isCore = addon == "YiboCore"
local OTHER = { Mists = "Forever", Forever = "Mists", Retail = "Mists" }
local CORE_STORES = { Mists = "YiboCoreDB", Forever = "YiboCoreForeverDB", Retail = "YiboCoreRetailDB" }
-- Multi-TOC bundles: Run.ps1 names the manifest the client selects for this target.
local manifest = os.getenv("YIBO_REPLAY_MANIFEST")
if manifest == "" then manifest = nil end
local tocName = manifest or (addon .. ".toc")
-- Optional per-addon client fixture: Fixtures/<Addon>.lua returning { Setup(env), AfterFile(file, env) }.
local fixturePath = "_NonRelease/CurrentReleaseReplay/Fixtures/" .. addon .. ".lua"
local fixtureFile = io.open(fixturePath, "rb")
local Fixture = {}
if fixtureFile then fixtureFile:close(); Fixture = dofile(fixturePath) end

local function SavedVariables(meta)
    local list = {}
    for _, key in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
        for name in tostring(meta[key] or ""):gmatch("[%w_]+") do list[#list + 1] = name end
    end
    return list
end

local function Boot(root, opts)
    opts = opts or {}
    local ok, r = pcall(H.Boot, {
        client = opts.client or target, coreRoot = coreRoot, locale = opts.locale,
        addon = not isCore and addon or nil, addonRoot = root, addonManifest = manifest,
        saved = opts.saved, coreSaved = opts.coreSaved,
        registrationOwner = Fixture.registrationOwner,
        configure = Fixture.Setup and function(env) Fixture.Setup(env, root) end,
        afterFile = Fixture.AfterFile,
    })
    if not ok then Check(false, (opts.tag or "?") .. "boot raised " .. tostring(r)); return nil end
    return r
end

local _, newMeta = H.ReadToc(cleanRoot .. "/" .. tocName)
local version = newMeta.Version
local svs = isCore and {} or SavedVariables(newMeta)
Check(version and version ~= "", "package TOC declares a version")

local roots = { { "clean", cleanRoot } }
if overlayRoot and overlayRoot ~= "" then roots[#roots + 1] = { "overlay-from-" .. tostring(fromVersion), overlayRoot } end
local cleanFiles
for _, root in ipairs(roots) do
    local kind, path = root[1], root[2]
    local files, meta = H.ReadToc(path .. "/" .. tocName)
    Check(meta.Version == version, kind .. ": selected TOC " .. tocName .. " is the new package's (" .. tostring(meta.Version) .. ")")
    if not cleanFiles then cleanFiles = table.concat(files, "\n")
    else Check(table.concat(files, "\n") == cleanFiles, kind .. ": default TOC load chain identical to clean install") end
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        local tag = kind .. "/" .. locale .. ": "
        local r = Boot(path, { tag = tag, locale = locale })
        if r then
            local Core = r.Core
            Check(Core and Core:IsInitialized(), tag .. "current Core initializes")
            if isCore then
                Check(Core.VERSION == version, tag .. "Core runs the package version " .. tostring(Core.VERSION))
            else
                -- Core's registry is idempotent per name; an addon may register from more than one
                -- load unit (e.g. BeastPaths page + maintenance adapter). What matters is that the
                -- first session registers and that repeats/reloads add nothing (checked below).
                local firstCount = r.counts.RegisterAddon
                Check(firstCount >= 1, tag .. "registers with Core (" .. firstCount .. " call(s))")
                local registered = Core.Registry and Core.Registry:Get(Fixture.registrationOwner or addon)
                local registeredVersion = type(registered) == "table" and registered.version
                Check(registeredVersion and (registeredVersion == version or version:find(registeredVersion, 1, true) == 1),
                    tag .. "registered version follows the TOC " .. tostring(registeredVersion) .. " / " .. version)
                local before = H.Serialize(r.counts)
                r.Event("ADDON_LOADED", addon); r.Event("PLAYER_LOGIN"); r.Event("PLAYER_ENTERING_WORLD", false, true); r.Flush()
                Check(H.Serialize(r.counts) == before, tag .. "repeated lifecycle events register nothing new " .. H.Serialize(r.counts))
                -- Reload with this session's stores: single initialization, stores kept.
                local saved = {}
                for _, sv in ipairs(svs) do saved[sv] = H.Copy(r.env[sv]) end
                local rr = Boot(path, { tag = tag .. "reload ", locale = locale, saved = saved, coreSaved = H.Copy(r.env[CORE_STORES[target]]) })
                if rr then
                    Check(rr.counts.RegisterAddon == firstCount, tag .. "reload initializes exactly as the first session")
                    for _, sv in ipairs(svs) do
                        if type(saved[sv]) == "table" then
                            for key in pairs(saved[sv]) do
                                Check(type(rr.env[sv]) == "table" and rr.env[sv][key] ~= nil, tag .. "reload keeps " .. sv .. "." .. tostring(key))
                            end
                        end
                    end
                    Check(#rr.env.TEST_ERRORS == 0, tag .. "reload has no handler errors " .. table.concat(rr.env.TEST_ERRORS, " | "))
                end
            end
            Check(#r.env.TEST_ERRORS == 0, tag .. "no handler errors " .. table.concat(r.env.TEST_ERRORS, " | "))
        end
    end
    -- Wrong client: this target's package on another client stops before writing.
    local other = OTHER[target]
    local tag = kind .. "/wrong-" .. other .. ": "
    local r = Boot(path, { tag = tag, client = other })
    if r then
        if isCore then
            Check(not r.Core:IsInitialized(), tag .. "Core refuses the wrong client")
        else
            Check(r.counts.RegisterAddon == 0, tag .. "no Core registration")
            for _, sv in ipairs(svs) do Check(r.env[sv] == nil, tag .. sv .. " not created") end
        end
    end
end
print(string.format("version=%s savedVariables=%s", tostring(version), table.concat(svs, ",")))
os.exit(C.Report() and 0 or 1)
