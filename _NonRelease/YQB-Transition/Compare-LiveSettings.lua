local function Read(path, key)
    local env = {}
    setfenv(assert(loadfile(path)), env)()
    return assert(env[key], "SavedVariables key missing")
end

local function Equal(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then return left == right end
    for key, value in pairs(left) do
        if not Equal(value, right[key]) then return false end
    end
    for key in pairs(right) do
        if left[key] == nil then return false end
    end
    return true
end

local suffix = arg[3] == "Forever" and "ForeverDB" or "DB"
local old = Read(arg[1], "YiboQuestBlocker" .. suffix)
local new = Read(arg[2], "YiboNPCInteract" .. suffix)
local function Count(value)
    local count = 0
    for _ in pairs(value or {}) do count = count + 1 end
    return count
end

local unchanged = true
local function Check(field, matches)
    print(field .. "=" .. tostring(matches))
    unchanged = unchanged and matches
end
Check("globalRules", Equal(old.globalBlocked or {}, new.globalBlocked or {}))
local characterRules = true
for id, character in pairs(old.characterData or {}) do
    local oldRules = character.blocked or {}
    if next(oldRules) then
        characterRules = characterRules and new.characterData and new.characterData[id]
            and Equal(oldRules, new.characterData[id].blocked)
    end
end
Check("characterRules", not not characterRules)
for _, section in ipairs({ "settings", "filters" }) do
    local matches = true
    for key, value in pairs(old[section] or {}) do
        if not Equal(value, (new[section] or {})[key]) then matches = false end
    end
    Check(section, matches)
end
print("globalRuleCount=" .. Count(new.globalBlocked) .. " characterRecordCount=" .. Count(new.characterData))
os.exit(unchanged and 0 or 1)
