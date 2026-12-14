local install, baseline, target = assert(arg[1]), assert(arg[2]), assert(arg[3])
local suffix = target == "Mists" and "Mists" or "Mainline"
local oldName, newName = "YiboBeastPaths", "YiboHunterPets"

local function Session(dependency, project, saved, withCore)
    local env, frames, messages = {}, {}, {}
    env._G = env
    setmetatable(env, { __index = _G })
    env.WOW_PROJECT_MAINLINE, env.WOW_PROJECT_MISTS_CLASSIC, env.WOW_PROJECT_ID = 1, 19, project
    env.GetLocale = function() return "enUS" end
    env.print = function(message) messages[#messages + 1] = message end
    env.SlashCmdList, env.StaticPopupDialogs = {}, {}
    env.OKAY, env.strtrim = "OK", function(s) return s:match("^%s*(.-)%s*$") end
    env.wipe = function(t) for key in pairs(t) do t[key] = nil end; return t end
    env.date = function(format) return os.date(format, 1760000000) end
    env.IsAddOnLoaded = function() return false end
    if saved then
        env.YiboHunterPetsDB = saved.routes
        env.YiboHunterPetsDebugDB = saved.debug
    end
    local function metadata(name, key)
        local value = dependency == "bridge" and ({ ["X-Yibo-Transition-For"] = newName,
            ["X-Yibo-Transition-Target"] = target })[key]
        return name == oldName and value or nil
    end
    env.C_AddOns = {
        GetAddOnInfo = function(name)
            if name == oldName and dependency then return oldName, oldName end
        end,
        GetAddOnMetadata = metadata,
    }
    if withCore then
        local core = { Locale = {}, Client = {} }
        env.YiboCore = core
        function core:CheckAPIVersion(version) return version <= 13 end
        function core:IsInitialized() return true end
        function core:HasCapability(name) return name == "localization" end
        function core.Locale:Register(_, lang, resources)
            if lang == "en" then self.resources = resources end
        end
        function core.Locale:Get(_, key) return self.resources[key] end
        function core.Client:ShowPopup(id, message)
            messages[#messages + 1] = message
            env.acceptRename = env.StaticPopupDialogs[id].OnAccept
            return true
        end
    end
    env.CreateFrame = function()
        local frame = { events = {} }
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        function frame:SetScript(_, callback) self.callback = callback end
        frames[#frames + 1] = frame
        return frame
    end

    local function loadToc(folder, name, toc)
        local ns = {}
        for file in io.lines(folder .. "/" .. toc) do
            file = file:match("^%s*(.-)%s*$"):gsub("\\", "/")
            -- Exercise the libraries' guards, without stubbing live map APIs for their active paths.
            if file:match("%.lua$") and (not file:match("^Libs/") or not ns.YBP_TARGET_OK) then
                setfenv(assert(loadfile(folder .. "/" .. file)), env)(name, ns)
            end
        end
        return ns
    end
    local function fire(event, name)
        -- Run newest first so migration does not depend on frame creation order.
        for index = #frames, 1, -1 do
            local frame = frames[index]
            if frame.events[event] then frame.callback(frame, event, name) end
        end
    end
    local function openNew()
        local ns = loadToc(install .. "/" .. newName, newName, newName .. ".toc")
        fire("ADDON_LOADED", newName)
        fire("ADDON_LOADED", newName)
        return ns
    end
    return env, loadToc, fire, openNew, frames, messages
end

local function Equal(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do if not Equal(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

local project = target == "Mists" and 19 or 1
local previous, loadPrevious, firePrevious = Session(nil, project)
local oldToc = oldName .. "_" .. suffix .. ".toc"
local original = loadPrevious(baseline .. "/" .. oldName, oldName, oldToc)
firePrevious("ADDON_LOADED", oldName)

local fresh, _, fireFresh, openFresh, _, freshMessages = Session(nil, project)
local freshNS = openFresh()
local count = 0
for id in pairs(original.pets) do
    local before = assert(previous.YiboBeastPaths:GetResolvedRoute(id))
    local after = assert(freshNS.routes:GetResolvedRoute(id))
    assert(Equal(before, after), "route changed: " .. id)
    count = count + 1
end
assert(count == 10)
local map = { IsShown = function() return true end, GetMapID = function() return 376 end }
previous.WorldMapFrame, fresh.WorldMapFrame = map, map
for _, view in ipairs({ "current", "footprints", "resolved", "map", "mapFusion" }) do
    local before = previous.YiboBeastPaths:GetDebugExportText(view)
    assert(before ~= "" and freshNS.routes:GetDebugExportText(view) == before, "export changed: " .. view)
end
previous.WorldMapFrame, fresh.WorldMapFrame = nil, nil
fireFresh("PLAYER_LOGIN")
assert(#freshMessages == 0 and fresh.YiboHunterPetsDB.visible)

local env, load, fire, open, frames, messages = Session("bridge", project)
local oldDB = { visible = false, selectedPet = 50821, offlinePets = { marker = true } }
local oldDebug = { ui = { activeTab = "fusion" }, footprint = { point = 1 } }
load(install .. "/" .. oldName, oldName, oldToc)
env.YiboBeastPathsDB, env.YiboBeastPathsDebugDB = oldDB, oldDebug
assert(#frames == 0 and env.YiboBeastPaths == nil and next(env.SlashCmdList) == nil)
local ns = open()
assert(ns.routes.db == env.YiboHunterPetsDB and not ns.routes.db.visible)
assert(ns.routes.db.selectedPet == 50821 and ns.routes.db.offlinePets.marker)
assert(env.YiboHunterPetsDebugDB.ui.activeTab == "fusion")
assert(env.YiboHunterPetsDebugDB.footprint.point == 1)
assert(oldDB.offlinePets ~= ns.routes.db.offlinePets and oldDebug.ui ~= env.YiboHunterPetsDebugDB.ui)
assert(not oldDB.visible and oldDB.renameNoticePending == nil and oldDebug.enabled == nil)
assert(env.SLASH_YIBOHUNTERPETS1 == "/ypt" and env.SLASH_YIBOHUNTERPETS2 == "/ybp")
env.SlashCmdList.YIBOHUNTERPETS("show")
assert(ns.routes.db.visible)
env.SlashCmdList.YIBOHUNTERPETS("hide")
assert(not ns.routes.db.visible)
fire("PLAYER_LOGIN")
fire("PLAYER_LOGIN")
assert(#messages == 1 and messages[1]:find("formerly Beast Paths", 1, true))

local function CheckReload(dependency)
    local reload, loadAgain, fireAgain, openAgain, _, reloadedMessages = Session(dependency, project,
        { routes = env.YiboHunterPetsDB, debug = env.YiboHunterPetsDebugDB })
    if dependency then loadAgain(install .. "/" .. oldName, oldName, oldToc) end
    reload.YiboBeastPathsDB, reload.YiboBeastPathsDebugDB = { visible = true }, {}
    assert(openAgain().routes.db == env.YiboHunterPetsDB and not reload.YiboHunterPetsDB.visible)
    assert(reload.YiboHunterPetsDebugDB == env.YiboHunterPetsDebugDB)
    fireAgain("PLAYER_LOGIN")
    assert(#reloadedMessages == 0)
end
CheckReload("bridge")
CheckReload(nil)

local popup, loadPopup, firePopup, openPopup, _, popupMessages = Session("bridge", project, nil, true)
loadPopup(install .. "/" .. oldName, oldName, oldToc)
popup.YiboBeastPathsDB = { visible = false }
openPopup()
firePopup("PLAYER_LOGIN")
assert(#popupMessages >= 1 and popup.acceptRename and popup.YiboHunterPetsDB.renameNoticePending)
popup.acceptRename()
assert(not popup.YiboHunterPetsDB.renameNoticePending)

local disabled, _, _, openDisabled = Session("bridge", project)
assert(openDisabled().routes.db.visible and disabled.YiboBeastPathsTransitionTarget == nil)

local blocked, _, _, openBlocked, blockedFrames, blockedMessages = Session("legacy", project)
assert(not openBlocked().routes and blocked.YiboHunterPetsDB == nil and #blockedFrames == 0)
assert(#blockedMessages == 1)

local wrong, loadWrong, _, openWrong, wrongFrames = Session("bridge", project == 1 and 19 or 1)
loadWrong(install .. "/" .. oldName, oldName, oldToc)
assert(not openWrong().routes and wrong.YiboHunterPetsDB == nil and wrong.YiboHunterPetsDebugDB == nil)
assert(wrong.YiboBeastPathsTransitionTarget == nil and #wrongFrames == 0 and next(wrong.SlashCmdList) == nil)
print(target .. ": 10 routes and five exports identical, store handoff, notices, commands and loader guards passed")
