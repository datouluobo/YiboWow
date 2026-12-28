-- Isolated manifests and actual Core confirmation. No client functions are used.
local Boot = dofile('_NonRelease/MailForever/Harness.lua')
local function Open(saved, mode)
    local p = { fee = 47, balance = 125595892, money = 0, calls = 0, digits = 6 }
    local e, core, a, fire, flush, box = Boot(saved, function(env)
        local m = getmetatable(env.UIParent).__index
        m.GetRegions = function() end
        m.SetParent = function(self, parent) self.parent = parent end
        m.IsVisible = m.IsShown
        env.TEST_GUID = 'Player-123-00000001'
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
        env.GetPlayerInfoByGUID = function() return nil,nil,nil,nil,nil,p.name or 'Beta','ProbeRealm' end
        env.GetCursorInfo = function() end
        env.GetSendMailPrice = function() return p.fee end
        env.GetSendMailCOD = function() return p.cod or 0 end
        env.GetSendMailMoney = function() return p.nativeMoney or (p.mirror and p.money or 0) end
        env.SendMailMoneyGold.GetMaxLetters = function() return p.digits end
        env.SendMailMoneySilver.GetMaxLetters = function() return 2 end
        env.SendMailMoneyCopper.GetMaxLetters = function() return 2 end
        env.COPPER_PER_GOLD, env.COPPER_PER_SILVER, env.ATTACHMENTS_MAX_SEND = 10000, 100, 12
        env.MoneyInputFrame_GetCopper = function() return p.money end
        env.MoneyInputFrame_SetCopper = function(_, amount) p.money = amount + (p.drift or 0) end
        env.HasSendMailItem = function(slot) return slot == 12 and p.item or false end
        env.MoneyInputFrame_ResetMoney = function() p.money = 0 end
        env.GetSendMailItem = function(slot) if slot == 12 and p.item then return nil, 123 end end
        env.GetSendMailItemLink = function() end
        env.CheckInbox = function() end
        env.MailFrameTab_OnClick = function() env.SendMailFrame:Show() end
        env.SendMailFrame_Update = function() end
        env.SendMailFrame_CanSend = function()
            env.SendMailMailButton:SetEnabled(not p.disabled and env.SendMailNameEditBox:GetText() ~= '' and env.SendMailSubjectEditBox:GetText() ~= '')
        end
        env.SendMailNameEditBox:SetScript('OnTextChanged', env.SendMailFrame_CanSend)
        env.SendMailSubjectEditBox:SetScript('OnTextChanged', env.SendMailFrame_CanSend)
        env.hooksecurefunc = function(name, fn) if name == 'SendMail' then p.observe = fn end end
        env.SendMail = function(to, subject, body)
            p.calls = p.calls + 1
            p.to, p.subject, p.body, p.sent, p.lock = to, subject, body, p.money, env.YiboMailDB.goldAttempt
            if p.throw then error('native blocked') end
            p.observe(to, subject, body)
        end
        env.SendMailMailButton_OnClick = function(button)
            button:SetEnabled(false)
            env.SendMail(env.SendMailNameEditBox:GetText(), env.SendMailSubjectEditBox:GetText(), env.MailEditBox:GetInputText())
        end
        env.SendMailMailButton:SetScript('OnClick', function(...) env.SendMailMailButton_OnClick(...) end)
    end, false)
    fire('PLAYER_ENTERING_WORLD')
    local me = { id = e.TEST_GUID, name = 'Alpha', realm = 'ProbeRealm', faction = 'Alliance', lastSeenAt = 90 }
    local alt = a.Copy(me); alt.id, alt.name = 'Player-123-00000002', 'Beta'
    e.UnitName = function() return me.name end
    p.roster = { me, alt }; p.alt = alt
    core.Characters.GetAllCached = function() return p.roster end
    core.Characters.GetAll = function() return p.fresh or p.roster end
    core.Characters.GetCurrent = function() return me end
    core.Locale.language = arg[1] or 'zh'
    core.Client.ShowPopup = function(_, key, text, _, data) p.dialog, p.text, p.data = e.StaticPopupDialogs[key], text, data; return {} end
    core.Client.HidePopup = function() end
    a.db.settings.confirmGoldSend = false
    if not saved then
        assert(a.GoldRules:Save({ senderID = me.id, recipientID = alt.id, mode = mode or 'reserve',
            copper = mode and 10001 or 100000000 }, 0))
    end
    e.MailEditBox = e.CreateFrame('Frame', nil, e.SendMailFrame)
    e.MailEditBox.GetInputText = function() return e.SendMailBodyEditBox:GetText() end
    e.MailEditBox.GetEditBox = function() return e.SendMailBodyEditBox end
    box.open = true; e.MailFrame:Show(); e.SendMailFrame:Show(); fire('MAIL_SHOW'); flush()
    local u = a.RuleSendUI
    if not u.active then u.tab:GetScript('OnClick')(u.tab) end
    p.row = u.root.goldRows[1]
    function p:Review()
        local button = self.row.review
        assert(button:IsEnabled(), self.row.label:GetText())
        local click = button:GetScript('OnClick'); click(button); click(button)
        assert(self.data and a.GoldSend.pending and self.calls == 0 and self.money == 0)
        assert(not a.RuleSendController:Guard() and self.text:find('Alpha-ProbeRealm',1,true) and self.text:find('Beta-ProbeRealm',1,true))
        assert(self.text:find(a:T('GOLD.coins','0','0','47'),1,true))
    end
    function p:Accept() self.dialog.OnAccept(nil, self.data); self.dialog.OnAccept(nil, self.data) end
    p.e, p.a, p.fire, p.flush, p.box = e, a, fire, flush, box
    return p
end
local p = Open(); p:Review(); p.dialog.OnCancel(nil,p.data); p:Accept(); assert(p.calls == 0 and not p.a.db.goldAttempt)
for _, mutate in ipairs({
    function(t) t.fresh = {} end, function(t) t.e.GetPlayerInfoByGUID = function() end end,
    function(t) t.fee = 48 end, function(t) t.balance = t.balance - 1 end, function(t) t.alt.faction = nil end,
    function(t) t.alt.realm = 'Other' end, function(t) t.alt.lastSeenAt = 0 end, function(t) t.name = 'Renamed' end,
    function(t) t.roster[3] = t.a.Copy(t.alt) end, function(t) t.a.db.goldRules.revision = 2 end,
    function(t) t.e.SendMailNameEditBox:SetText('Manual') end, function(t) t.e.SendMailBodyEditBox:SetText(' ') end,
    function(t) t.e.SendMailCODButton:SetChecked(true) end, function(t) t.cod = 1 end, function(t) t.item = true end,
    function(t) t.a.RuleSendController.owned = {} end, function(t) t.box.pending = true end,
    function(t) t.digits = 0 end, function(t) t.nativeMoney = 1 end, function(t) t.disabled = true end,
    function(t) t.drift = -1 end, function(t) t.flush() end, function(t) t.fire('MAIL_CLOSED') end,
}) do
    p = Open(); p:Review(); mutate(p); p:Accept(); assert(p.calls == 0 and p.money == 0 and not p.a.db.goldAttempt)
end
for _, result in ipairs({ 'MAIL_SEND_SUCCESS', 'MAIL_FAILED', 'SECURE_TRANSFER_CANCEL', 'PLAYER_LEAVING_WORLD', 'MAIL_CLOSED', 'timeout', 'throw', 'unrelated', 'UI_ERROR_MESSAGE' }) do
    p = Open(nil, result == 'MAIL_SEND_SUCCESS' and 'fixed' or nil); p:Review(); p.throw = result == 'throw'; p:Accept()
    assert(p.calls == 1 and p.lock and p.to == 'Beta-ProbeRealm' and p.body == '' and p.subject == p.a:T('UI.TEXT_0617'))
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
p = Open(); p.mirror = true; p.e.SendMailCODButton.checked = nil; p:Review(); p:Accept(); assert(p.calls == 1)
p = Open(); p.name = 'Other'; p.fire('PLAYER_MONEY')
assert(p.row.review.label:GetText() == p.a:T('GOLD.recheck'))
p.name = 'Beta'; p.row.review:GetScript('OnClick')()
assert(p.calls == 0 and not p.data and p.row.review.label:GetText() == p.a:T('GOLD.review'))
print('PASS GoldSend', arg[1])
