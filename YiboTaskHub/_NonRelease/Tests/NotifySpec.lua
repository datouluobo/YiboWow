-- NotifySpec: chat lines for newly appeared opportunities (redo plan §5.1,
-- §8.3). Chat once per id per session; default chat only for priority 1;
-- explicit notify modes hub / chat / both; chatDefault off; no sound unless
-- the setting is on; auto-expand only when enabled.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/NotifySpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("NotifySpec")
local Check = C.Check

local function Opp(id, interestID, priority)
    return { id = id, title = "T " .. id, interestID = interestID, kind = "buy", scope = "character", priority = priority }
end
local function Count(messages, text, from)
    local count = 0
    for index = from or 1, #messages do if messages[index]:find(text, 1, true) then count = count + 1 end end
    return count
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local sounds = 0
    local hub = H.Boot(target, { configure = function(env) env.PlaySound = function() sounds = sounds + 1 end end })
    local env, core, addon = hub.env, hub.core, hub.addon
    local Notify, I = addon.Notify, addon.Interests
    local messages = env.TEST_MESSAGES
    H.Owner(core, "NoteSource")
    local current = {}
    local source = H.Provider(hub, "NoteSource", "NoteSource:opps", { triggers = { "zone" },
        types = { { id = "NoteSource:urgent", title = "Urgent", defaultEnabled = true, priority = 1 },
            { id = "NoteSource:normal", title = "Normal", defaultEnabled = true, priority = 2 } },
        produce = function(request)
            local list = {}
            for _, value in ipairs(current) do
                for _, interest in ipairs(request.interests) do if interest.id == value.interestID then list[#list + 1] = value end end
            end
            return list
        end })
    Check(addon.db.settings.chatDefault == true and addon.db.settings.sound == false and addon.db.settings.autoExpand == false,
        target .. ": quiet defaults (chat for priority 1, no sound, no auto-expand)")

    current = { Opp("u:1", "NoteSource:urgent", 1), Opp("n:1", "NoteSource:normal", 2) }
    local start = #messages
    source.register(); hub.run(1)
    Check(Count(messages, addon:T("NOTIFY.LINE", "T u:1"), start + 1) == 1, target .. ": priority 1 announced in chat")
    Check(Count(messages, "T n:1", start + 1) == 0, target .. ": priority 2 stays in the hub by default")
    Check(sounds == 0, target .. ": no sound by default")

    -- Same id, any later publish: never twice per session.
    start = #messages
    addon.Opportunities:Publish("again"); addon.Context:Queue("refresh", { all = true }); hub.run(1)
    Check(Count(messages, "T u:1", start + 1) == 0, target .. ": same id not repeated")
    current = {}; addon.Opportunities:InterestChanged("NoteSource:urgent", "NoteSource:opps"); hub.run(1)
    current = { Opp("u:1", "NoteSource:urgent", 1) }; addon.Opportunities:InterestChanged("NoteSource:urgent", "NoteSource:opps"); hub.run(1)
    Check(Count(messages, "T u:1", start + 1) == 0, target .. ": reappearing id not repeated in the session")

    -- Explicit notify modes.
    Check(I:SetNotify("NoteSource:normal", "chat"), target .. ": set chat mode")
    current = { Opp("u:1", "NoteSource:urgent", 1), Opp("n:2", "NoteSource:normal", 2) }
    start = #messages
    addon.Opportunities:InterestChanged("NoteSource:normal", "NoteSource:opps"); hub.run(1)
    Check(Count(messages, addon:T("NOTIFY.LINE", "T n:2"), start + 1) == 1, target .. ": notify chat announces normal priority")
    I:SetNotify("NoteSource:urgent", "hub")
    current = { Opp("u:2", "NoteSource:urgent", 1) }
    start = #messages
    addon.Opportunities:InterestChanged("NoteSource:urgent", "NoteSource:opps"); hub.run(1)
    Check(Count(messages, "T u:2", start + 1) == 0, target .. ": notify hub silences priority 1")
    I:SetNotify("NoteSource:urgent", "both")
    Check(Notify:Mode(Opp("x", "NoteSource:urgent", 1)) == "both" and Notify:WantsChat(Opp("x", "NoteSource:urgent", 1)), target .. ": both includes chat")
    I:Reset("NoteSource:urgent"); I:Reset("NoteSource:normal")

    -- chatDefault off: unconfigured priority 1 stays quiet.
    addon.Settings:Set("chatDefault", false)
    Check(Notify:Mode(Opp("y", "NoteSource:urgent", 1)) == "hub", target .. ": chatDefault off -> hub")
    addon.Settings:Set("chatDefault", true)

    -- Sound and auto-expand only when enabled.
    addon.Settings:Set("sound", true)
    local frameID = addon.HubFeed:GetFrameID()
    Check(core.FloatingFrames:IsCollapsed(frameID), target .. ": hub collapsed by default")
    Notify:OnSnapshot({ groups = { here = {}, current = { Opp("u:3", "NoteSource:urgent", 1) }, others = {} } })
    Check(sounds == 1, target .. ": sound when enabled")
    Check(core.FloatingFrames:IsCollapsed(frameID), target .. ": no auto-expand by default")
    addon.Settings:Set("autoExpand", true)
    Notify:OnSnapshot({ groups = { here = {}, current = { Opp("u:4", "NoteSource:urgent", 1) }, others = {} } })
    Check(not core.FloatingFrames:IsCollapsed(frameID), target .. ": auto-expand on new priority 1 when enabled")
    addon.Settings:Set("sound", false); addon.Settings:Set("autoExpand", false)

    -- Burst: at most MAX_LINES lines plus one summary.
    local burst = {}
    for index = 1, 6 do burst[index] = Opp("b:" .. index, "NoteSource:urgent", 1) end
    start = #messages
    Check(Notify:OnSnapshot({ groups = { here = {}, current = burst, others = {} } }) == Notify.MAX_LINES, target .. ": burst capped")
    Check(Count(messages, addon:T("NOTIFY.MORE", 3), start + 1) == 1, target .. ": burst summary line")

    -- New session forgets.
    Notify:ResetSession()
    start = #messages
    Notify:OnSnapshot({ groups = { here = {}, current = { Opp("u:1", "NoteSource:urgent", 1) }, others = {} } })
    Check(Count(messages, "T u:1", start + 1) == 1, target .. ": a new session announces again")
    Check(Notify:OnSnapshot(nil) == 0, target .. ": invalid snapshot ignored")
end

C.Done()
