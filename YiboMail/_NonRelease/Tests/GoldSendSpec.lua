-- Isolated manifests and actual Core confirmation. No client functions are used.
local Boot = dofile('_NonRelease/MailForever/Harness.lua')
local forever = arg[2] == 'Forever'
local recipient = forever and 'Beta Second' or 'Beta-ProbeRealm'
local name = forever and 'Beta Second' or 'Beta'
local realm = forever and '' or 'ProbeRealm'
local function Open(saved, mode, screenshot)
    local p = { fee = 47, balance = 125595892, money = 0, calls = 0, digits = forever and 7 or 6 }
    if screenshot then p.fee, p.balance = 30, 73954561 end
    if screenshot == 'g4' then
        p.balance, p.deferred = 135205941, true
    end
    local e, core, a, fire, flush, box = Boot(saved, function(env)
        local m = getmetatable(env.UIParent).__index
        m.GetRegions = function() end
        m.SetParent = function(self, parent) self.parent = parent end
        m.IsVisible = m.IsShown
        env.TEST_GUID = 'Player-6957-28A00001'
        if forever then
            env.UnitName = function() return 'Alpha', 'First' end
            env.NameUtil = { FormatUnitNameForDisplay = function(unit)
                local first, second = env.UnitName(unit)
                return first .. ' ' .. second
            end }
            env.GetRealmName = function() return '' end
        end
        env.MailFrame = env.CreateFrame('Frame', nil, env.UIParent); env.MailFrame:Hide(); env.MailFrame:SetSize(340, 460)
        env.InboxFrame = env.CreateFrame('Frame', nil, env.MailFrame)
        env.SendMailFrame = env.CreateFrame('Frame', nil, env.MailFrame); env.SendMailFrame:Hide()
        for _, name in ipairs({ 'SendMailNameEditBox', 'SendMailSubjectEditBox', 'SendMailBodyEditBox',
            'SendMailCancelButton', 'SendMailMailButton', 'SendMailMoney', 'SendMailCODButton', 'SendMailSendMoneyButton',
            'SendMailFrameLockSendMail', 'SendMailMoneyGold', 'SendMailMoneySilver', 'SendMailMoneyCopper' }) do
            env[name] = env.CreateFrame('Button', nil, env.SendMailFrame)
        end
        env.SendMailFrameLockSendMail:Hide()
        env.SendMailSendMoneyButton:SetChecked(true); env.SendMailCODButton:SetChecked(false)
        env.GetMoney = function() return p.balance end
        env.GetPlayerInfoByGUID = function() return nil,nil,nil,nil,nil,p.name or name,realm end
        env.GetCursorInfo = function() end
        env.GetSendMailPrice = function() return p.fee end
        env.GetSendMailCOD = function() return p.cod or 0 end
        env.GetSendMailMoney = function() return p.nativeMoney or (p.mirror and p.money or 0) end
        env.SendMailMoneyGold.GetMaxLetters = function() return p.digits end
        env.SendMailMoneySilver.GetMaxLetters = function() return 2 end
        env.SendMailMoneyCopper.GetMaxLetters = function() return 2 end
        env.COPPER_PER_GOLD, env.COPPER_PER_SILVER, env.ATTACHMENTS_MAX_SEND = 10000, 100, 12
        local gold, silver, copper = env.SendMailMoneyGold, env.SendMailMoneySilver, env.SendMailMoneyCopper
        env.MoneyInputFrame_GetCopper = function(frame)
            assert(frame == env.SendMailMoney)
            return (tonumber(gold:GetText()) or 0)*10000 + (tonumber(silver:GetText()) or 0)*100 + (tonumber(copper:GetText()) or 0)
        end
        for _, field in ipairs({gold, silver, copper}) do
            field:SetScript('OnTextChanged', function()
                p.money = env.MoneyInputFrame_GetCopper(env.SendMailMoney)
                if not p.deferred then env.SendMailFrame_CanSend() end
            end)
        end
        env.MoneyInputFrame_SetCopper = function(frame, amount)
            assert(frame == env.SendMailMoney)
            amount = amount + (p.drift or 0)
            copper:SetText(amount % 100); silver:SetText(math.floor(amount / 100) % 100); gold:SetText(math.floor(amount / 10000))
            if p.afterFill then p.afterFill() end
        end
        env.HasSendMailItem = function(slot) return slot == 12 and p.item or false end
        env.MoneyInputFrame_ResetMoney = function() gold:SetText(''); silver:SetText(''); copper:SetText('') end
        env.GetSendMailItem = function(slot) if slot == 12 and p.item then return nil, 123 end; if slot == 11 and p.currency then return nil,nil,nil,nil,nil,nil,true end end
        env.GetSendMailItemLink = function() end
        env.CheckInbox = function() end
        env.MailFrameTab_OnClick = function() env.SendMailFrame:Show() end
        local button = env.SendMailMailButton
        function button:SetEnabled(value)
            if self.enabled == value then return end
            self.enabled = value
            self:Fire(value and 'OnEnable' or 'OnDisable')
        end
        button:SetEnabled(false)
        env.SendMailFrame_CanSend = function()
            button:SetEnabled(not p.disabled and env.SendMailNameEditBox:GetText() ~= '' and env.SendMailSubjectEditBox:GetText() ~= '')
        end
        env.SendMailFrame_Update = function()
            env.SendMailFrame_CanSend()
            if p.layout then p.layout() end
            if p.onUpdate then p.onUpdate() end
        end
        local function Changed() if not p.deferred then env.SendMailFrame_CanSend() end end
        env.SendMailNameEditBox:SetScript('OnTextChanged', Changed)
        env.SendMailSubjectEditBox:SetScript('OnTextChanged', Changed)
        env.hooksecurefunc = function(name, fn)
            if name == 'SendMail' then p.observe = fn end
            if name == 'SendMailFrame_Update' then p.layout = fn end
        end
        env.SendMail = function(to, subject, body)
            p.calls = p.calls + 1
            p.to, p.subject, p.body, p.sent, p.lock = to, subject, body, p.money, env.YiboMail.db.goldAttempt
            if p.throw then error('native blocked') end
            p.observe(to, subject, body)
        end
        env.SetSendMailMoney = function(value) p.nativeMoney = value end
        env.SetSendMailCOD = function(value) p.cod = value end
        env.SendMailMailButton_OnClick = function(button)
            assert(button:IsEnabled() and env.SendMailSendMoneyButton:GetChecked())
            button:SetEnabled(false)
            local amount = env.MoneyInputFrame_GetCopper(env.SendMailMoney)
            env.SetSendMailCOD(0); env.SetSendMailMoney(0); env.SetSendMailMoney(amount)
            p.parts = {gold:GetText(), silver:GetText(), copper:GetText()}
            env.SendMail(env.SendMailNameEditBox:GetText(), env.SendMailSubjectEditBox:GetText(), env.MailEditBox:GetInputText())
        end
        env.SendMailMailButton:SetScript('OnClick', function(...) env.SendMailMailButton_OnClick(...) end)
        if forever then
            env.SendMailFrame.SendButton = button
            env.SendMailFrame_SendMail = function()
                env.SendMail(env.SendMailNameEditBox:GetText(), env.SendMailSubjectEditBox:GetText(), env.SendMailBodyEditBox:GetText())
            end
            env.SendMailButtonMixin = { OnClick = function(self)
                assert(self:IsEnabled() and env.SendMailSendMoneyButton:GetChecked())
                self:SetEnabled(false)
                env.SetSendMailCOD(0); env.SetSendMailMoney(0)
                env.SetSendMailMoney(env.MoneyInputFrame_GetCopper(env.SendMailMoney))
                p.parts = {gold:GetText(), silver:GetText(), copper:GetText()}
                env.SendMailFrame_SendMail()
            end }
            button.OnClick = env.SendMailButtonMixin.OnClick
            button:SetScript('OnClick', function(self) self:OnClick() end)
            button.Click = function(self) self:GetScript('OnClick')(self) end
        end
    end, forever)
    fire('PLAYER_ENTERING_WORLD')
    local me = core.Characters:GetCurrent({ identityOnly = true })
    if forever then
        assert(me.name == 'Alpha First' and me.realm == '' and me.lastSeenAt == e.GetServerTime(), tostring(me.name))
    else
        me = { id = e.TEST_GUID, name = 'Alpha', realm = realm, faction = 'Alliance', lastSeenAt = 90 }
        e.UnitName = function() return me.name end
    end
    local alt = a.Copy(me); alt.id, alt.name = 'Player-6957-28A00002', name
    p.roster = { me, alt }; p.alt = alt
    if forever and screenshot == 'metadata' then
        -- Use Core's actual directory writes and reads for both characters.
        local unitName = e.UnitName
        e.GetRealmName = function() return 'Probe Realm' end
        e.TEST_GUID, e.UnitName = alt.id, function() return 'Beta', 'Second' end
        fire('PLAYER_ENTERING_WORLD')
        e.TEST_GUID, e.UnitName = me.id, unitName
        fire('PLAYER_ENTERING_WORLD')
        e.GetRealmName = function() return '' end
        fire('PLAYER_ENTERING_WORLD')
        assert(core.Characters:GetCurrent().realm == 'Probe Realm')
        assert(core.Characters:Get(alt.id).realm == 'Probe Realm')
    else
        core.Characters.GetAllCached = function() return p.roster end
        core.Characters.GetAll = function() return p.fresh or p.roster end
        core.Characters.GetCurrent = function() return me end
    end
    function p:LastMessage() return e.TEST_MESSAGES[#e.TEST_MESSAGES] end
    core.Locale.language = arg[1] or 'zh'
    core.Client.ShowPopup = function(_, key, text, _, data) p.dialog, p.text, p.data = e.StaticPopupDialogs[key], text, data; return {} end
    core.Client.HidePopup = function() end
    a.db.settings.confirmGoldSend = false
    if not saved then
        if screenshot == 'g4' then a.db.goldRules = { version = 1, revision = 0, lastNumber = 3, entries = {} } end
        assert(a.GoldRules:Save({ senderID = me.id, recipientID = alt.id, mode = mode or 'reserve',
            copper = (screenshot == 'g1' or screenshot == 'metadata') and 100 or mode and 10001 or screenshot == 'g4' and 10000000 or screenshot and 70000000 or 100000000 }, 0))
    end
    e.MailEditBox = e.CreateFrame('Frame', nil, e.SendMailFrame)
    e.MailEditBox.GetInputText = function() return e.SendMailBodyEditBox:GetText() end
    e.MailEditBox.GetEditBox = function() return e.SendMailBodyEditBox end
    if forever then e.MailEditBox = nil end
    box.open = true; e.MailFrame:Show(); e.SendMailFrame:Show(); fire('MAIL_SHOW'); flush()
    local u = a.RuleSendUI
    if not u.active then u.tab:GetScript('OnClick')(u.tab) end
    p.row = u.root.goldRows[1]
    function p:Review()
        local button = self.row.review
        assert(button:IsEnabled() and button.label:GetText() == a:T('GOLD.review'), self.row.label:GetText())
        local click = button:GetScript('OnClick'); click(button); click(button)
        assert(self.data and a.GoldSend.pending and self.calls == 0 and self.money == 0)
        assert(self.row.label:GetText():find(a:T('GOLD.waiting'), 1, true) and not self.row.review:IsEnabled())
        assert(a.RuleSendController:Guard(false, true))
        assert(not a.RuleSendController:Guard() and self.text:find(forever and 'Alpha First' or 'Alpha-ProbeRealm',1,true) and self.text:find(recipient,1,true))
        assert(self.text:find(a:T('GOLD.coins','0','0',tostring(self.fee)),1,true))
    end
    function p:Accept() self.dialog.OnAccept(nil, self.data); self.dialog.OnAccept(nil, self.data) end
    p.e, p.a, p.fire, p.flush, p.box = e, a, fire, flush, box
    return p
end
local p = Open(); p:Review(); p.dialog.OnCancel(nil,p.data); p:Accept(); assert(p.calls == 0 and not p.a.db.goldAttempt)
-- Screenshot g1: one silver, 30 copper postage. Review and cancel only.
p = Open(nil, 'fixed', 'g1')
assert(p.row.label:GetText():find(p.a:T('GOLD.ready', p.a:T('GOLD.coins','0','1','0'), p.a:T('GOLD.coins','0','0','30')), 1, true))
p:Review(); p.dialog.OnCancel(nil,p.data); assert(p.calls == 0 and not p.a.db.goldAttempt)
if forever then
    p = Open(nil, 'fixed', 'metadata')
    assert(p.row.review.label:GetText() == p.a:T('GOLD.review'), p.row.label:GetText())
    p.e.GetPlayerInfoByGUID = function() return nil,nil,nil,nil,nil,name,'Other' end
    p.fire('PLAYER_MONEY')
    assert(p.row.label:GetText():find(p.a:T('GOLD.lookupRealm'), 1, true))
    p.e.GetPlayerInfoByGUID = function() return nil,nil,nil,nil,nil,name,'Probe Realm' end
    p.row.review:GetScript('OnClick')()
    assert(p:LastMessage():find(p.a:T('GOLD.checked', 'g1'), 1, true) and not p.data and p.calls == 0)
    assert(p.e.SendMailNameEditBox:GetText() == '' and p.money == 0 and not p.a.db.goldAttempt)
    p:Review(); assert(not p.text:find('Probe Realm', 1, true)); p.dialog.OnCancel(nil,p.data)
end
-- Exercise the rendered rule, not just Quote's second return or a chat message.
local function Blocked(key, mutate, side)
    local t = Open()
    mutate(t)
    t.fire('PLAYER_MONEY')
    local text, expected = t.row.label:GetText(), t.a:T('GOLD.' .. key)
    if side then expected = t.a:T('GOLD.memberIssue', t.a:T('GOLD.' .. side), expected) end
    assert(text:find(expected, 1, true) and not text:find('GOLD.', 1, true), text .. ' vs ' .. expected)
    assert(not text:find('Player-', 1, true) and (key == 'tooOld' or not text:find('24', 1, true)), text)
    assert(t.row.review.label:GetText() == t.a:T('GOLD.recheck'))
    t.row.review:GetScript('OnClick')()
    assert(t:LastMessage():find(t.a:T('GOLD.recheckFailed', 'g1', expected), 1, true), t:LastMessage())
    assert(not t.data and t.calls == 0 and not t.a.db.goldAttempt)
end
Blocked('noMember', function(t) t.fresh = { t.roster[1] } end, 'recipientID')
Blocked('duplicateID', function(t) t.roster[3] = t.a.Copy(t.alt) end, 'recipientID')
Blocked('duplicateAddress', function(t) t.roster[3] = { id = 'legacy:x', name = name, realm = realm } end, 'recipientID')
Blocked('noTime', function(t) t.roster[1].lastSeenAt = nil end, 'senderID')
Blocked('future', function(t) t.alt.lastSeenAt = t.e.GetServerTime() + 10 end, 'recipientID')
Blocked('tooOld', function(t)
    t.e.GetServerTime = function() return 86500 end
    t.roster[1].lastSeenAt, t.alt.lastSeenAt = 100, 99
end, 'recipientID')
Blocked('noFaction', function(t) t.alt.faction = nil end, 'recipientID')
Blocked('differentFaction', function(t) t.alt.faction = 'Horde' end)
Blocked('lookupMiss', function(t) t.e.GetPlayerInfoByGUID = function() end end)
Blocked('lookupFailed', function(t) t.e.GetPlayerInfoByGUID = function() error('private') end end)
Blocked('lookupRealm', function(t) t.e.GetPlayerInfoByGUID = function() return nil,nil,nil,nil,nil,name,'Other' end end)
Blocked('guid', function(t) t.name = 'BetaOnly' end)
Blocked('playerName', function(t) t.e.UnitName = function() return 'AlphaChanged', 'First' end end)
Blocked('region', function(t)
    t.alt.id = 'Player-6958-28A00002'; t.a.db.goldRules.entries.g1.recipientID = t.alt.id
end)
Blocked('guidFormat', function(t)
    t.alt.id = 'Player-6957-28A0002'; t.a.db.goldRules.entries.g1.recipientID = t.alt.id
end, 'recipientID')
if forever then
    Blocked('noPlayerName', function(t) t.e.NameUtil = nil end)
    Blocked('doubleFormat', function(t) t.alt.name = 'Beta  Second' end, 'recipientID')
    Blocked('realmMetadata', function(t) t.roster[1].realm = 'Old'; t.e.GetRealmName = function() return 'Live' end end, 'senderID')
    Blocked('realmMetadata', function(t) t.roster[1].realm, t.alt.realm = 'One', 'Two' end, 'recipientID')
    Blocked('realmMetadata', function(t) t.alt.realm = '  ' end, 'recipientID')
    for _, index in ipairs({1, 2}) do
        local t = Open()
        t.roster[index].realm = 'Retained'
        t.fire('PLAYER_MONEY')
        t:Review(); t.dialog.OnCancel(nil,t.data)
    end
end
for _, mutate in ipairs({
    function(t) t.fresh = {} end, function(t) t.e.GetPlayerInfoByGUID = function() end end,
    function(t) t.fee = 48 end, function(t) t.balance = t.balance - 1 end, function(t) t.alt.faction = nil end,
    function(t) t.alt.realm = 'Other' end, function(t) t.alt.lastSeenAt = 0 end, function(t) t.name = 'Renamed' end,
    function(t) t.roster[3] = t.a.Copy(t.alt) end, function(t) t.a.db.goldRules.revision = 2 end,
    function(t) t.e.SendMailNameEditBox:SetText('Manual') end, function(t) t.e.SendMailBodyEditBox:SetText(' ') end,
    function(t) t.e.SendMailCODButton:SetChecked(true) end, function(t) t.cod = 1 end, function(t) t.item = true end,
    function(t) t.a.RuleSendController.owned = {} end, function(t) t.box.pending = true end,
    function(t) t.digits = 0 end, function(t) t.nativeMoney = 1 end, function(t) t.disabled = true end,
    function(t) t.drift = -1; t.truncated = forever end, function(t) t.flush() end, function(t) t.fire('MAIL_CLOSED') end,
}) do
    p = Open(); p:Review(); mutate(p); p:Accept(); assert(p.calls == 0 and p.money == (p.truncated and 25595844 or 0) and not p.a.db.goldAttempt)
end
for _, result in ipairs({ 'MAIL_SEND_SUCCESS', 'MAIL_FAILED', 'SECURE_TRANSFER_CANCEL', 'PLAYER_LEAVING_WORLD', 'MAIL_CLOSED', 'timeout', 'throw', 'unrelated', 'UI_ERROR_MESSAGE' }) do
    p = Open(nil, result == 'MAIL_SEND_SUCCESS' and 'fixed' or nil); p:Review(); p.throw = result == 'throw'; p:Accept()
    assert(p.calls == 1 and p.lock and p.to == recipient and p.body == '' and p.subject == p.a:T('UI.TEXT_0617'))
    assert(p.sent == (result == 'MAIL_SEND_SUCCESS' and 10001 or 25595845))
    if result == 'MAIL_SEND_SUCCESS' then p.balance = p.balance - p.sent - p.fee end
    if result == 'unrelated' then p.fire('MAIL_SEND_SUCCESS')
    elseif result == 'timeout' then p.flush() elseif not p.throw then p.fire(result) end
    assert(p.money == 0 and p.e.SendMailNameEditBox:GetText() == '' and p.e.SendMailSubjectEditBox:GetText() == '')
    if result == 'MAIL_SEND_SUCCESS' then assert(not p.a.db.goldAttempt) else
        p.balance = p.balance - p.sent - p.fee
        p.fire('MAIL_SEND_SUCCESS'); assert(p.a.db.goldAttempt and p.calls == 1)
        local nextSession = Open(p.a.Copy(p.a.db)); assert(not nextSession.row.review:IsEnabled() and nextSession.calls == 0)
    end
end
p = Open(); p.mirror = true
if not forever then p.e.SendMailCODButton.checked = nil end
p:Review(); p:Accept(); assert(p.calls == 1)
p = Open(); p.name = 'Other'; p.fire('PLAYER_MONEY')
assert(p.row.review.label:GetText() == p.a:T('GOLD.recheck'))
local recheck = p.row.review:GetScript('OnClick')
p.name = name; recheck()
assert(p:LastMessage():find(p.a:T('GOLD.checked', 'g1'), 1, true))
-- The original button can now be reused for a different, ready rule.
local store = p.a.db.goldRules
store.entries.g2, store.entries.g1 = store.entries.g1, nil
store.entries.g2.id, store.lastNumber, store.revision = 'g2', 2, store.revision + 1
recheck()
assert(p:LastMessage():find(p.a:T('GOLD.recheckFailed', 'g1', p.a:T('GOLD.store')), 1, true))
assert(p.calls == 0 and not p.data and p.row.review.label:GetText() == p.a:T('GOLD.review'))
p = Open(nil, nil, true); p:Review(); p:Accept()
assert(p.calls == 1 and p.nativeMoney == 3954531 and p.lock.remaining == 70000000)
assert(table.concat(p.parts, '/') == '395/45/31' and p.lock.balance == 73954561 and p.lock.postage == 30)
for _, case in ipairs({
    {'accept', 'command', function(t) t.box.pending = true end},
    {'accept', 'seen', function(t) t.alt.lastSeenAt = 91 end},
    {'accept', 'future', function(t) t.alt.lastSeenAt = t.e.GetServerTime() + 1 end},
    {'accept', 'feeChanged', function(t) t.fee = 31 end},
    {'accept', 'cashChanged', function(t) t.balance = t.balance - 1 end},
    {'accept', 'guid', function(t) t.name = 'Private' end},
    {'writeMoney', 'moneyField', function(t) t.drift = -1 end},
    {'readback', 'subjectField', function(t) t.afterFill = function() t.e.SendMailSubjectEditBox:SetText('Private') end end},
    {'readback', 'nativeMoney', function(t) t.afterFill = function() t.nativeMoney = 1 end end},
    {'button', 'disabled', function(t) t.disabled = true end},
    {'button', 'handler', function(t) t.e.SendMailMailButton:SetScript('OnClick', nil) end},
    {'writeText', 'unavailable', function(t) t.e.SendMailNameEditBox.SetText = function() error('Private') end end},
}) do
    p = Open(nil, nil, true); p:Review(); case[3](p); p:Accept()
    local messages = p.e.TEST_MESSAGES
    local detail = p.a:T('GOLD.' .. case[2])
    if case[2] == 'future' then detail = p.a:T('GOLD.memberIssue', p.a:T('GOLD.recipientID'), detail) end
    local expected = p.a:T('APP.PREFIX') .. p.a:T('GOLD.failed', p.a:T('GOLD.' .. case[1]), detail)
    assert(messages[#messages] == expected and not expected:find('GOLD.',1,true), tostring(messages[#messages]) .. ' vs ' .. expected)
    assert(p.calls == 0 and not p.a.db.goldAttempt and not p.a.GoldSend.pending)
end
-- Hidden fields already read back correctly, but text notifications have not refreshed eligibility.
p = Open(nil, nil, 'g4'); p:Review()
local native = p.e.SendMailMailButton
assert(p.layout and p.a.RuleSendUI.active and not native:IsShown() and not native:IsEnabled())
p.onUpdate = function()
    assert(native:IsEnabled() and p.money == 125205911 and not p.a.db.goldAttempt)
    p.updated = true
end
p:Accept()
assert(p.calls == 1 and p.updated, tostring(p.e.TEST_MESSAGES[#p.e.TEST_MESSAGES]))
assert(p.lock.id == 'g4' and p.lock.remaining == 10000000 and p.lock.postage == 30)
assert(p.sent == 125205911 and table.concat(p.parts, '/') == '12520/59/11')
p.flush(); assert(p.calls == 1)
for _, block in ipairs({
    function(t) t.e.SendMailMailButton:SetEnabled(false) end,
    function(t) t.balance = t.balance - 1 end,
    function(t) t.fire('MAIL_CLOSED') end,
    function() error('refresh failed') end,
}) do
    p = Open(nil, nil, 'g4'); p:Review()
    p.onUpdate = function() block(p) end
    p:Accept(); p.flush()
    assert(p.calls == 0 and not p.a.db.goldAttempt and not p.a.GoldSend.pending and p.money == 0)
end
-- The hidden native button still drives the separate manual action through its hooks.
p = Open(); p.a.RuleSendUI:SetActive(false)
local action = p.a.RuleSendUI.action
assert(not action:IsEnabled())
p.e.SendMailNameEditBox:SetText(recipient); p.e.SendMailSubjectEditBox:SetText('Manual')
assert(action:IsEnabled() and not p.e.SendMailMailButton:IsShown())
action:GetScript('OnClick')(action)
assert(p.calls == 1 and p.subject == 'Manual' and p.sent == 0 and not p.lock and not action:IsEnabled())
if forever then
    for _, change in ipairs({
        function(t) t.currency = true end,
        function(t) t.e.HasSendMailItem = function() end end,
        function(t) t.e.GetSendMailItem = function() return nil, 123 end end,
        function(t) t.e.SendMailMailButton.OnClick = function() error('changed') end end,
        function(t) t.e.SendMailBodyEditBox:SetText('Manual') end,
        function(t) t.e.SendMailFrame.sendMode = 'reply' end,
        function(t) t.e.SendMailCODButton:SetChecked(true) end,
        function(t) t.e.GetPlayerInfoByGUID = function() return nil,nil,nil,nil,nil,name,'Realm' end end,
        function(t) t.alt.name = 'Beta  Second'; t.name = t.alt.name end,
        function(t) t.roster[3] = { id = 'legacy:alias', name = 'Beta Second' } end,
        function(t) t.alt.id = 'temporary'; t.a.db.goldRules.entries.g1.recipientID = 'temporary' end,
        function(t) t.a.Compose.transferEvents = false end,
        function(t) t.fee = 31 end,
    }) do
        p = Open(); p:Review(); p.onUpdate = function() change(p) end; p:Accept()
        assert(p.calls == 0 and not p.a.db.goldAttempt and p.money == 0)
    end
    p = Open(); p:Review(); p.afterFill = function() p.e.SendMailMoneyCopper:SetText('7') end
    p:Accept(); p.a.NativeUI:SendCurrentDraft(false)
    assert(p.a.GoldSend.residual and p.calls == 0 and p.e.SendMailMoneyCopper:GetText() == '7')
    p = Open(); p:Review(); p:Accept(); p.observe(p.to, p.subject)
    p.balance = p.lock.remaining; p.fire('MAIL_SEND_SUCCESS'); assert(p.a.db.goldAttempt and not p.a.Compose.pendingSend)
    p = Open(); p.fee, p.balance = 30, 1172
    local rule = p.a.db.goldRules.entries.g1
    rule.mode, rule.copper = 'fixed', 100
    p.fire('PLAYER_MONEY'); p:Review()
    p.onUpdate = function()
        assert(p.money == 100 and p.e.GetSendMailMoney() == 0 and p.e.SendMailMailButton:IsEnabled())
        p:Accept(); p.a.NativeUI:SendCurrentDraft(false)
    end
    p:Accept(); p.fire('SECURE_TRANSFER_CONFIRM_SEND_MAIL'); p:Accept()
    assert(p.calls == 1 and p.a.GoldSend.inFlight and p.lock.remaining == 1042 and p.sent == 100)
    p.fire('SECURE_TRANSFER_CANCEL'); p.flush()
    assert(p.a.db.goldAttempt and not p.a.GoldSend.inFlight and p.calls == 1)
end
print('PASS GoldSend', arg[1], arg[2] or 'Mists')
