local root = assert(arg[1], "pass the YiboMounts directory as the first argument")

function GetLocale()
    return "enUS"
end

local namespace = {}
WOW_PROJECT_MISTS_CLASSIC, WOW_PROJECT_ID = 19, 19
CreateFrame = CreateFrame or function()
    return { RegisterEvent = function() end, SetScript = function(self, name, fn) self[name] = fn end }
end

local function Load(relativePath)
    local chunk = assert(loadfile(root .. "/" .. relativePath))
    chunk("YiboMounts", namespace)
end

-- Runtime file list and order come from the Mists target TOC. Bootstrap and
-- Commands are skipped (event frame / slash registration are covered by
-- _NonRelease/OtherPluginsFix20261030/MountsManifestSpec.lua).
local SKIPPED = { ["Mists/Bootstrap.lua"] = true, ["Mists/Commands.lua"] = true }
local toc = assert(io.open(root .. "/YiboMounts_Mists.toc", "r"))
for line in toc:lines() do
    local path = line:gsub("\r", ""):match("^%s*(.-)%s*$"):gsub("\\", "/")
    if path ~= "" and not path:find("^#") and not SKIPPED[path] then Load(path) end
end
toc:close()
Load("_NonRelease/Tests/FormatterSmoke.lua")
Load("_NonRelease/Tests/TooltipStateSmoke.lua")
Load("_NonRelease/Tests/AuraTooltipSmoke.lua")
Load("_NonRelease/Tests/PvpSeasonTooltipSmoke.lua")

print("Lua smoke tests passed")
