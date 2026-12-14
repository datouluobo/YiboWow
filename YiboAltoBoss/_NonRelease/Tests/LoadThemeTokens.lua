-- Test-only: copy the real YiboCore layout tokens into a hand-built UITheme stub.
-- Usage: dofile("YiboAltoBoss/_NonRelease/Tests/LoadThemeTokens.lua")(stubTheme)
-- The real Theme.lua runs in an isolated environment so its load-time
-- registrations (events, capabilities, locale binding) never touch the
-- fixture's own YiboCore stub. Stub fields that already exist are kept, so a
-- fixture can still override individual values it measures.
local TOKENS = { "Space", "Size", "Font", "Table", "Geometry" }

local function Merge(target, source)
    for key, value in pairs(source) do
        if target[key] == nil then
            target[key] = value
        elseif type(target[key]) == "table" and type(value) == "table" then
            Merge(target[key], value)
        end
    end
end

return function(stub)
    local noop = { Register = function() end }
    local sandboxCore = {
        Locale = { Bind = function(_, builder) return builder end },
        Events = noop,
        Capabilities = noop,
        Text = function(_, key) return key end,
    }
    local env = setmetatable({ YiboCore = sandboxCore }, { __index = _G })
    env._G = env
    local chunk = assert(loadfile("YiboCore/UI/Theme.lua"))
    setfenv(chunk, env)
    chunk()
    local real = assert(sandboxCore.UITheme, "Theme.lua did not publish Core.UITheme")
    for _, name in ipairs(TOKENS) do
        stub[name] = stub[name] or {}
        Merge(stub[name], real[name])
    end
    return stub
end
