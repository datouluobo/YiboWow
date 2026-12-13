-- Offline smoke test for YiboTransmogMistsProbe (not loaded by the TOC).
-- Run from repo root: lua _NonRelease/YiboTransmogMistsProbe/ProbeSpec.lua
local pass, fail = 0, 0
local function check(name, cond) if cond then pass = pass + 1 else fail = fail + 1; io.write("FAIL " .. name .. "\n") end end
local printed = {}
print = (function(orig) return function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end printed[#printed + 1] = table.concat(t, " ") end end)(print)
local realPrint = io.write

local function Frame()
    local f = { events = {} }
    function f:RegisterEvent(e) if e:match("^BOGUS") then error("unknown event") end self.events[e] = true end
    function f:UnregisterAllEvents() self.events = {} end
    function f:SetScript(k, fn) self[k] = fn end
    for _, m in ipairs({ "SetSize", "SetPoint", "SetFrameStrata", "EnableMouse", "SetAllPoints", "SetColorTexture", "SetText",
        "SetMultiLine", "SetAutoFocus", "SetFontObject", "SetWidth", "SetMaxLetters", "SetScrollChild", "Show", "Hide",
        "SetFocus", "HighlightText", "SetOwner", "ClearLines", "SetBagItem", "SetInventoryItem", "SetHyperlink" }) do f[m] = function() end end
    function f:CreateTexture() return Frame() end
    function f:CreateFontString() return Frame() end
    function f:NumLines() return 0 end
    return f
end
local frames = {}
CreateFrame = function(kind, name) local f = Frame(); frames[#frames + 1] = f; if name then _G[name] = f end return f end
UIParent, WorldFrame, ChatFontNormal = {}, {}, {}
WOW_PROJECT_ID, WOW_PROJECT_MISTS_CLASSIC = 19, 19
GetLocale = function() return "zhCN" end
GetBuildInfo = function() return "5.5.4", "71317", "", 50504 end
GetTime = function() return 100 end
GetServerTime = function() return 1765600000 end
UnitName = function() return "Tester" end
UnitFullName = function() return "Tester", "Realm" end
UnitClass = function() return "Paladin", "PALADIN", 2 end
UnitLevel = function() return 90 end
UnitGUID = function() return "Player-1-0001" end
local timers = {}
C_Timer = { After = function(d, fn) timers[#timers + 1] = fn end }
local function runTimers() local n = 0 while #timers > 0 and n < 500 do local fn = table.remove(timers, 1); fn(); n = n + 1 end end
ERR_LEARN_TRANSMOG_S = "%s已加入了你的外观收藏。"
ERR_REVOKE_TRANSMOG_S = "%s已从你的外观收藏中移除。"
BIND_TRADE_TIME_REMAINING = "你可以将此物品交易给符合条件的玩家：%s。"
Enum = { TransmogCollectionType = { Head = 1, Shoulder = 2, Wand = 12 } }
local owned = { [501] = true }
C_TransmogCollection = {
    GetCategoryAppearances = function(id) return { { visualID = 10 + id, isCollected = id == 1, isUsable = true }, { visualID = 20 + id } } end,
    GetAllAppearanceSources = function(v) return { 500 + (v % 3) } end,
    PlayerHasTransmogItemModifiedAppearance = function(s) return owned[s] == true end,
    GetSourceInfo = function(s) return { sourceID = s, itemID = 9000 + s, name = "Item" .. s, sourceType = 1, isCollected = owned[s] == true } end,
    GetItemInfo = function(ref) return 77, 502 end,
    GetAppearanceInfoBySource = function(s) return { appearanceID = 77, sourceIsCollectedPermanent = owned[s] == true, sourceIsCollectedConditional = false } end,
    GetCategoryInfo = function(id) return "Cat" .. id, id >= 12 end,
    GetCategoryCollectedCount = function() return 1 end, GetCategoryTotal = function() return 2 end,
    GetAppearanceSources = function(v) return { { sourceID = 501, itemID = 9501, sourceType = 1, isCollected = true } } end,
}
C_TransmogSets = { GetAllSets = function() return { { setID = 1, name = "T14", collected = false, expansionID = 4 } } end }
C_Item = { GetItemInfoInstant = function(ref) return 9502, "", "", "INVTYPE_HEAD", 0, 4, 4 end,
    GetItemInfo = function(ref) return "Helm", "|cff0070dd|Hitem:9502::|h[Helm]|h|r", 3, 463, 85 end }
C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
    GetContainerItemInfo = function(bag, slot) if slot == 1 then return { hyperlink = "|cff0070dd|Hitem:9502::|h[Helm]|h|r", quality = 3, isBound = false } end end,
    GetContainerItemLink = function(bag, slot) if slot == 1 then return "|cff0070dd|Hitem:9502::|h[Helm]|h|r" end end,
    GetContainerItemPurchaseInfo = function() return 0, 0, 7000 end }
GetInventoryItemLink = function() return nil end
debugprofilestop = function() return 0 end
SlashCmdList = {}

local P = {}
assert(loadfile("_NonRelease/YiboTransmogMistsProbe/Locale.lua"))("YiboTransmogMistsProbe", P)
assert(loadfile("_NonRelease/YiboTransmogMistsProbe/Probe.lua"))("YiboTransmogMistsProbe", P)
local main = frames[1]
local fire = function(e, ...) main.OnEvent(main, e, ...) end
local cmd = SlashCmdList.YIBOTRANSMOGMISTSPROBE
check("slash registered", type(cmd) == "function" and SLASH_YIBOTRANSMOGMISTSPROBE1 == "/ytmm")

fire("ADDON_LOADED", "YiboTransmogMistsProbe")
check("db created", type(YiboTransmogMistsProbeDB) == "table" and YiboTransmogMistsProbeDB.sessions == 1)
fire("ADDON_LOADED", "YiboTransmogMistsProbe")
check("idempotent load", YiboTransmogMistsProbeDB.sessions == 1)
cmd("scan"); check("not ready before world", YiboTransmogMistsProbeDB.nextSample == 0)
fire("PLAYER_ENTERING_WORLD")

for _, c in ipairs({ "api", "scan", "cat 1", "item 9502", "bags", "class" }) do
    cmd(c); runTimers()
    local s = YiboTransmogMistsProbeDB.samples[#YiboTransmogMistsProbeDB.samples]
    check("sample " .. c, s and s.kind == c:match("^%S+"))
    local ok, text = pcall(P.reportText)
    check("report " .. c, ok and type(text) == "string" and #text > 50)
    if not ok then print(text) end
end
local api = YiboTransmogMistsProbeDB.samples[1].api
check("api required all present", #api.missingRequired == 0)
check("api namespace listed", type(api.namespaces.C_TransmogCollection) == "table" and #api.namespaces.C_TransmogCollection > 5)
check("api C_Transmog missing reported", api.namespaces.C_Transmog == "<nil>")

-- Loot → watch → timeline; then gain → SOURCE_ADDED + chat line
fire("CHAT_MSG_LOOT", "你获得了物品：|cff0070dd|Hitem:9502::|h[Helm]|h|r。", "", "", "", "Tester")
runTimers()
fire("CHAT_MSG_LOOT", "Other获得了物品：|cff0070dd|Hitem:9502::|h[Helm]|h|r。", "", "", "", "Other")
owned[502] = true
fire("TRANSMOG_COLLECTION_SOURCE_ADDED", 502)
fire("CHAT_MSG_SYSTEM", "|cff0070dd|Hitem:9502::|h[Helm]|h|r已加入了你的外观收藏。")
fire("BAG_UPDATE_DELAYED"); runTimers()
cmd("watch")
local s = YiboTransmogMistsProbeDB.samples[#YiboTransmogMistsProbeDB.samples]
check("watch entry", type(s.watch) == "table" and #s.watch == 1 and s.watch[1].via == "loot")
check("timeline has change", type(s.timeline) == "table" and #s.timeline >= 2)
check("other looter ignored", s.lootOthers == 1)
check("chat matched", s.chatTotal == 1 and s.chat[1].sourceID == 502)
check("added logged", s.addedTotal == 1 and s.added[1].permanent == true)
local text = P.reportText()
check("report shows chat + timeline", text:find("chat ERR_LEARN_TRANSMOG_S", 1, true) and text:find("timeline", 1, true))

-- Wrong client: no writes
YiboTransmogMistsProbeDB = nil
WOW_PROJECT_ID = 99
frames = {}
local P2 = {}
assert(loadfile("_NonRelease/YiboTransmogMistsProbe/Locale.lua"))("YiboTransmogMistsProbe", P2)
assert(loadfile("_NonRelease/YiboTransmogMistsProbe/Probe.lua"))("YiboTransmogMistsProbe", P2)
frames[1].OnEvent(frames[1], "ADDON_LOADED", "YiboTransmogMistsProbe")
check("wrong client no db", YiboTransmogMistsProbeDB == nil)

-- Unknown schema preserved
WOW_PROJECT_ID = 19
YiboTransmogMistsProbeDB = { schema = 9 }
frames = {}
local P3 = {}
assert(loadfile("_NonRelease/YiboTransmogMistsProbe/Locale.lua"))("YiboTransmogMistsProbe", P3)
assert(loadfile("_NonRelease/YiboTransmogMistsProbe/Probe.lua"))("YiboTransmogMistsProbe", P3)
frames[1].OnEvent(frames[1], "ADDON_LOADED", "YiboTransmogMistsProbe")
check("unknown schema preserved", YiboTransmogMistsProbeDB.schema == 9 and YiboTransmogMistsProbeDB.samples == nil)

realPrint(string.format("ProbeSpec: %d passed, %d failed\n", pass, fail))
os.exit(fail == 0 and 0 or 1)
