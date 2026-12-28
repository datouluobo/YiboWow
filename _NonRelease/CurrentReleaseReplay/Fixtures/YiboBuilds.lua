-- Mists scans equipped items for enchants during login. Model an empty tooltip.
local function Setup(env)
    local methods = getmetatable(env.UIParent).__index
    methods.SetInventoryItem = function() end
    methods.NumLines = function() return 0 end
end

return { Setup = Setup }
