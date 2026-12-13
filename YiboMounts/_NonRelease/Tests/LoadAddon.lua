-- Test-only: load YiboMounts the way the client does, for smoke fragments run
-- directly from the repository root (lua YiboMounts/_NonRelease/Tests/<Name>.lua).
-- The file list and order come from the Mists target TOC, never from a copy here.
-- RunLuaSmokeTests.lua still passes its own namespace and skips this loader.
local ROOT, ADDON, TOC = "YiboMounts", "YiboMounts", "YiboMounts_Mists.toc"

GetLocale = GetLocale or function() return "enUS" end
WOW_PROJECT_MISTS_CLASSIC = WOW_PROJECT_MISTS_CLASSIC or 19
WOW_PROJECT_ID = WOW_PROJECT_ID or WOW_PROJECT_MISTS_CLASSIC
CreateFrame = CreateFrame or function()
    return { RegisterEvent = function() end, SetScript = function(self, name, fn) self[name] = fn end }
end
SlashCmdList = SlashCmdList or {}

local namespace = {}
local toc = assert(io.open(ROOT .. "/" .. TOC, "r"))
for line in toc:lines() do
    local path = line:gsub("\r", ""):match("^%s*(.-)%s*$")
    if path ~= "" and not path:find("^#") then
        local chunk = assert(loadfile(ROOT .. "/" .. path:gsub("\\", "/")))
        chunk(ADDON, namespace)
    end
end
toc:close()
return namespace
