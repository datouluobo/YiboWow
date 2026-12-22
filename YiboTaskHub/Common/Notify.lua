-- Notifications (redo plan §5.1, §8.3): one chat line for each newly
-- appeared opportunity whose interest notify mode includes chat. Quiet by
-- default:
--   * an interest the player never configured chats only for priority 1
--     opportunities (setting chatDefault, on by default);
--   * an explicit notify mode (hub | chat | both) is honored as set;
--   * the same opportunity id never chats twice in one session;
--   * no sound unless the sound setting is on;
--   * the collapsed hub icon flash and badge are Core's (badgeFlash); the
--     optional auto-expand on priority 1 is off by default.
local Addon = _G.YiboTaskHub
local Notify = { seen = {}, MAX_LINES = 3 }
Addon.Notify = Notify

local CHAT = { chat = true, both = true }

local function Settings() return Addon.db.settings end

function Notify:Mode(opportunity)
    local saved = Addon.db.interests[opportunity.interestID]
    if saved and (saved.notify == "hub" or saved.notify == "chat" or saved.notify == "both") then return saved.notify end
    if opportunity.priority == 1 and Settings().chatDefault ~= false then return "both" end
    return "hub"
end

function Notify:WantsChat(opportunity)
    return CHAT[self:Mode(opportunity)] == true
end

local function Line(opportunity)
    local text = opportunity.title
    if opportunity.where and opportunity.where.label then text = Addon:T("HUB.WHERE_TITLE", opportunity.where.label, text) end
    return Addon:T("NOTIFY.LINE", text)
end

-- OnSnapshot(snapshot) -> number of chat lines printed.
function Notify:OnSnapshot(snapshot)
    if type(snapshot) ~= "table" or type(snapshot.groups) ~= "table" then return 0 end
    local fresh, urgent = {}, false
    for _, group in ipairs({ "here", "current", "others" }) do
        for _, opportunity in ipairs(snapshot.groups[group] or {}) do
            if not self.seen[opportunity.id] then
                self.seen[opportunity.id] = true
                if opportunity.priority == 1 then urgent = true end
                if self:WantsChat(opportunity) then fresh[#fresh + 1] = opportunity end
            end
        end
    end
    for index, opportunity in ipairs(fresh) do
        if index > self.MAX_LINES then
            Addon:Print(Addon:T("NOTIFY.MORE", #fresh - self.MAX_LINES))
            break
        end
        Addon:Print(Line(opportunity))
    end
    if #fresh > 0 and Settings().sound == true and PlaySound then
        pcall(PlaySound, SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081)
    end
    if urgent and Settings().autoExpand == true and Addon.HubFeed then Addon.HubFeed:Expand() end
    self.printed = (self.printed or 0) + math.min(#fresh, self.MAX_LINES)
    return math.min(#fresh, self.MAX_LINES)
end

function Notify:Start()
    if self.token then return true end
    self.seen = {}
    self.token = Addon.Opportunities:Subscribe(function(snapshot) Notify:OnSnapshot(snapshot) end)
    return true
end

-- A new session forgets which ids were announced.
function Notify:ResetSession() self.seen = {} end
