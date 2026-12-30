-- Offline test entry. Usage (from the YiboRoster directory or the repo root):
--   lua Tests/run.lua            or   lua YiboRoster/Tests/run.lua
-- Loads the addon files with an injected namespace table, exactly like the
-- WoW loader would pass `...`, then runs every Tests/*Spec.lua case file.

local script = arg and arg[0] or "Tests/run.lua"
local base = string.match(script, "^(.-)[/\\]?Tests[/\\]run%.lua$") or "."
if base == "" then base = "." end

local function Path(relative) return base .. "/" .. relative end

local Addon = {}
local function Load(relative)
    local chunk, err = loadfile(Path(relative))
    if not chunk then error(err, 0) end
    chunk("YiboRoster", Addon)
end

Load("Common/Model.lua")
Load("Common/Engine.lua")
Load("Forever/Catalog.lua")
Load("Mists/Catalog.lua")
Load("Forever/Data.lua")
Load("Forever/Session.lua")

local T = { passed = 0, failed = 0, failures = {}, Addon = Addon, current = "" }

function T.Check(condition, message)
    if condition then
        T.passed = T.passed + 1
    else
        T.failed = T.failed + 1
        table.insert(T.failures, T.current .. ": " .. tostring(message))
        print("  FAIL " .. tostring(message))
    end
    return condition
end

function T.Equal(actual, expected, message)
    return T.Check(actual == expected, string.format("%s (expected %s, got %s)", message, tostring(expected), tostring(actual)))
end

function T.Case(name, fn)
    T.current = name
    print("- " .. name)
    local ok, err = pcall(fn)
    if not ok then
        T.failed = T.failed + 1
        table.insert(T.failures, name .. ": error " .. tostring(err))
        print("  ERROR " .. tostring(err))
    end
end

-- Sorted multiset of a result row's profession nodes (slots are unordered).
function T.ProfSet(row, slots)
    local list = {}
    for i = 1, (slots or 2) do
        if row["prof" .. i] then table.insert(list, row["prof" .. i]) end
    end
    table.sort(list)
    return table.concat(list, "+")
end

T.Fixtures = assert(loadfile(Path("Tests/Fixtures.lua")))(T)

local specs = { "ModelSpec.lua", "RosterSpec.lua", "StateSpec.lua", "InfeasibleSpec.lua", "TargetSpec.lua", "ConditionSpec.lua", "BranchSpec.lua" }
for _, file in ipairs(specs) do
    print("== " .. file)
    local chunk, err = loadfile(Path("Tests/" .. file))
    if not chunk then
        T.failed = T.failed + 1
        table.insert(T.failures, file .. ": " .. tostring(err))
        print("  LOAD ERROR " .. tostring(err))
    else
        chunk(T)
    end
end

print(string.format("\n%d passed, %d failed", T.passed, T.failed))
if T.failed > 0 then
    for _, f in ipairs(T.failures) do print("  " .. f) end
    os.exit(1)
end
