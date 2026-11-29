local source = assert(arg[1], "pass the _NonRelease directory")
local legacy = "YiboQuestLegacyProbe"
local new = "YiboQuestMigrationProbe"

local function Run(target, phase, oldDB, newDB, expected, disabled, wrongTarget)
    local oldKey, newKey = legacy .. target .. "DB", new .. target .. "DB"
    local events, output, deferred = {}, {}, {}
    local env = setmetatable({
        SlashCmdList = {},
        WOW_PROJECT_MISTS_CLASSIC = 19,
        WOW_PROJECT_CAMELOT = 18,
        WOW_PROJECT_ID = (target == "Mists") ~= (wrongTarget == true) and 19 or 18,
        GetBuildInfo = function() return "test", 1, "", 0 end,
        print = function(message) table.insert(output, message) end,
    }, { __index = _G })
    env._G = env
    env.C_Timer = { After = function(_, callback) table.insert(deferred, callback) end }
    env.CreateFrame = function()
        local frame = {}
        function frame:RegisterEvent() events[self] = true end
        function frame:UnregisterEvent() events[self] = nil end
        function frame:SetScript(_, handler) self.handler = handler end
        return frame
    end
    local function Load(name, path, key, saved)
        setfenv(assert(loadfile(source .. "/" .. name .. "/" .. path)), env)(name)
        env[key] = saved
        local listeners = {}
        for frame in pairs(events) do table.insert(listeners, frame) end
        for _, frame in ipairs(listeners) do
            frame.handler(frame, "ADDON_LOADED", name)
        end
    end
    local attempts = 0
    env.C_AddOns = {
        GetAddOnInfo = function(name) if name == legacy and phase ~= "missing" then return name end end,
        GetAddOnMetadata = function(name, key)
            if key == "X-Yibo-Probe-Target" then return target end
            if name == legacy and key == "X-Yibo-Probe-Phase" then return phase end
        end,
        LoadAddOn = function(name)
            assert(name == legacy and phase == "bridge")
            attempts = attempts + 1
            if disabled then return false, "DISABLED" end
            env.C_Timer.After(0, function() Load(legacy, "Bridge.lua", oldKey, oldDB) end)
            return true
        end,
    }
    if phase == "seed" then Load(legacy, "Legacy.lua", oldKey, oldDB) end
    Load(new, "Probe.lua", newKey, newDB)
    while #deferred > 0 do table.remove(deferred, 1)() end
    if env.SlashCmdList.YIBOQUESTMIGRATIONPROBE then env.SlashCmdList.YIBOQUESTMIGRATIONPROBE("") end
    assert(output[#output]:find(expected, 1, true), output[#output])
    if expected == "state=migrated legacy=0 new=1" then
        assert(attempts == 1 and output[#output]:find("fixture=true", 1, true))
        assert(env[newKey] ~= oldDB and env[newKey].settings ~= oldDB.settings)
        env.SlashCmdList.YIBOQUESTMIGRATIONPROBE("mark")
        assert(env[newKey].marker == target .. "-new")
        assert(oldDB.marker == target .. "-legacy")
    elseif expected == "state=restored legacy=0 new=1" then
        assert(attempts == 0 and env[newKey].marker == target .. "-new")
    else
        assert(env[newKey] == nil)
    end
    return env[oldKey], env[newKey]
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local oldDB = Run(target, "seed", nil, nil, "state=legacy-entry-blocked legacy=1 new=0")
    local _, newDB = Run(target, "bridge", oldDB, nil, "state=migrated legacy=0 new=1")
    Run(target, "bridge", oldDB, newDB, "state=restored legacy=0 new=1")
    Run(target, "missing", oldDB, newDB, "state=restored legacy=0 new=1")
    Run(target, "missing", nil, nil, "state=missing-bridge legacy=0 new=0")
    Run(target, "bridge", nil, nil, "state=no-old-save legacy=0 new=0")
    Run(target, "bridge", oldDB, nil, "state=bridge-failed:DISABLED legacy=0 new=0", true)
    Run(target, "bridge", oldDB, nil, "Wrong target", false, true)
    oldDB.target = target == "Mists" and "Forever" or "Mists"
    Run(target, "bridge", oldDB, nil, "state=wrong-save-target legacy=0 new=0")
    print(target .. ": 9 probe scenarios passed")
end
