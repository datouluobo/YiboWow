-- LibSharedMedia reads WoW globals through getfenv(0), not the chunk's _G.
local bit = require("bit")
local function Setup(env, root)
    -- Resolve only packaged YiboUI assets, separately for clean and overlay.
    env.C_UIFileAsset = {}
    function env.C_UIFileAsset.IsKnownFile(path)
        local relative = type(path) == "string" and path:gsub("\\", "/"):match("^Interface/AddOns/YiboUI/(Media/.+)$")
        if not relative or relative:find("..", 1, true) then return false end
        local file = io.open(root .. "/" .. relative, "rb")
        if not file then return false end
        file:close()
        return true
    end
    env.bit = bit
    env.getfenv = function(level)
        if level == 0 then return env end
        if type(level) == "function" then return getfenv(level) end
        return getfenv((level or 1) + 1)
    end
end

return { Setup = Setup }
