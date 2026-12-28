local target, language = arg[1], arg[2] or 'zh'
local forever = target == 'Forever'
local function Click(c) c:GetScript('OnClick')(c) end
-- Both actual target TOCs, lifecycle, settings entry and saved database reload.
local Boot = dofile('_NonRelease/MailForever/Harness.lua')
local function Open(saved)
    local balance = 125595892
    local env, core, mail, fire, flush, box = Boot(saved, function(e)
        local m = getmetatable(e.UIParent).__index
        m.GetRegions = function() end
        m.SetParent = function(self, parent) self.parent = parent end
        m.IsVisible = m.IsShown
        e.MailFrame = e.CreateFrame('Frame', nil, e.UIParent); e.MailFrame:Hide(); e.MailFrame:SetSize(340, 460)
        e.InboxFrame = e.CreateFrame('Frame', nil, e.MailFrame)
        e.SendMailFrame = e.CreateFrame('Frame', nil, e.MailFrame); e.SendMailFrame:Hide()
        for _, name in ipairs({ 'SendMailNameEditBox', 'SendMailSubjectEditBox', 'SendMailBodyEditBox',
            'SendMailCancelButton', 'SendMailMailButton', 'SendMailMoney', 'SendMailCODButton' }) do
            e[name] = e.CreateFrame('Button', nil, e.SendMailFrame)
        end
        e.GetMoney = function() return balance end
        e.MoneyInputFrame_GetCopper = function() return 0 end
        e.GetSendMailItem = function() end
        e.GetSendMailItemLink = function() end
        e.CheckInbox = function() end
        e.MailFrameTab_OnClick = function() e.SendMailFrame:Show() end
        e.SendMailFrame_Update = function() end
    end, forever)
    fire('PLAYER_ENTERING_WORLD')
    local me = core.Characters:GetCurrent()
    me.name = forever and 'Alpha First' or 'Alpha'
    local alt = { id = 'Player-Alt', name = forever and 'Beta Second' or 'Beta', realm = me.realm, faction = me.faction }
    core.Characters.GetCurrent = function() return me end
    core.Characters.GetAllCached = function() return { me, alt } end
    core.Characters.GetAll = core.Characters.GetAllCached
    assert(mail.initialized and mail.Target.id == target)
    core.Locale.language = language
    local root = env.CreateFrame('Frame', nil, env.UIParent)
    local helpers = {
        createSection = function(owner) return env.CreateFrame('Frame', nil, owner) end,
        createCheckbox = function(owner, text) return core.UITheme:CreateCheckbox(owner, text) end,
    }
    local render = mail.AccountSettings:GetDefinition().CreateSettingsPanel
    helpers.refreshPanel = function() return render(root, helpers) end
    root:SetWidth(1000); helpers.refreshPanel()
    local tabs, s = root.mailSettingsTabs, mail.SendRulesSettings
    assert(not tabs.buttons.gold)
    Click(tabs.buttons.rules)
    local types = root.ruleTypes
    assert(types.activeID == 'item' and s.panel:IsShown())
    Click(types.buttons.gold)
    assert(tabs.activeID == 'rules' and types.activeID == 'gold' and not s.panel:IsShown())
    root.goldPanel.gold:SetValue('123', true)
    s.requestedTab = 'rules'; helpers.refreshPanel()
    assert(types.activeID == 'item' and not root.goldPanel:IsShown())
    s.panel.target:SetValue('Unsaved', true)
    Click(types.buttons.gold)
    assert(mail.GoldSettings.changed and root.goldPanel.gold:GetText() == '123')
    Click(tabs.buttons.cache)
    assert(not types:IsShown() and not root.goldPanel:IsShown() and not s.panel:IsShown())
    Click(tabs.buttons.rules)
    assert(types:IsShown() and root.goldPanel:IsShown() and root.goldPanel.gold:GetText() == '123')
    Click(types.buttons.item)
    assert(s.dirty and s.draft.recipient == 'Unsaved' and s.panel.target:GetText() == 'Unsaved')
    Click(types.buttons.gold)
    for _, width in ipairs({ 280, 400, 1000 }) do
        root:SetWidth(width); helpers.refreshPanel()
        assert(root.goldPanel:IsShown() and root.goldPanel.lockLabel:GetText() == mail:T(forever and 'GOLD.doubleGuide' or 'GOLD.guide'))
        assert(root.goldPanel.lockLabel:GetHeight() >= root.goldPanel.lockLabel:GetStringHeight())
        local p = root.goldPanel
        local _, x, y = p.lockLabel:GetPoint(1)
        assert((width == 1000 and x > 404 and y == -8) or (width < 1000 and x == 12 and y < p.save.points[1][3]))
        assert(p.copperLabel.points[1][2] + p.copperLabel:GetWidth() <= width and p.senderID:GetWidth() <= 354)
    end
    local p, u = root.goldPanel, mail.RuleSendUI
    local function Pick(control, value)
        for _, button in ipairs(control.menu.buttons) do
            if button.option and button.option.value == value then Click(button); return end
        end
        error('missing option ' .. value)
    end
    if saved then
        p.gold:SetValue('', true)
        local discard
        core.ItemConfirmation.Show = function(_, options) discard = options end
        Pick(p.savedRules, 'g2'); discard.OnAccept()
        assert(p.gold:GetText() == '9999999999' and p.silver:GetText() == '99' and p.copper:GetText() == '99')
        Click(p.save); assert(mail.GoldRules:List()[1].copper == 99999999999999)
        assert(p.statusLabel:GetText() == mail:T('GOLD.updated', 'g2'))
        return mail
    end
    Pick(p.senderID, me.id); Pick(p.recipientID, alt.id); Pick(p.mode, 'reserve')
    p.gold:SetValue('10000', true)
    local excess = mail:T('GOLD.coins', '2559', '58', '92')
    assert(p.previewLabel:GetText():find(excess, 1, true), p.previewLabel:GetText())
    Click(p.save); assert(p.statusLabel:GetText() == mail:T('GOLD.saved', 'g1'))
    box.open = true; env.MailFrame:Show(); env.SendMailFrame:Show(); fire('MAIL_SHOW'); flush()
    if not u.active then Click(u.tab) end
    assert(u.active)
    local function Row(text)
        local row = u.root.goldRows[1]
        local label = row.label
        assert(row:IsShown() and row.icon:GetTexture() and not row.review:IsEnabled() and not row.review:GetScript('OnClick'))
        assert(row:GetHeight() >= label:GetStringHeight() + 10 and u.root.content:GetHeight() == row:GetHeight() + 2)
        assert(not u.action:IsShown() and not u.undo:IsShown() and u.status:GetText() == '')
        assert(label and label:IsShown() and label:GetText():find(text, 1, true), label and label:GetText() or 'no row')
        assert(not u.root.rows[1] or not u.root.rows[1]:IsShown())
    end
    Row(alt.name); Row(mail:T('GOLD.unavailable')); Row(mail:T('GOLD.reserve'))
    local originalName = alt.name
    alt.name = forever and 'Longcharacter Longsurname' or 'Longcharacter'
    local second = mail.Copy(mail.db.goldRules.entries.g1); second.id = nil
    assert(mail.GoldRules:Save(second, 1) == 'g2')
    u.root.scroll:SetWidth(240); fire('PLAYER_MONEY')
    local firstRow, secondRow = unpack(u.root.goldRows)
    assert(secondRow:IsShown() and firstRow.label:GetText():find(alt.name, 1, true))
    assert(secondRow.points[1][3] == -firstRow:GetHeight() - 2)
    local narrow = u.root.content:GetHeight()
    assert(narrow == firstRow:GetHeight() + secondRow:GetHeight() + 4)
    u.root.scroll:SetWidth(400); fire('PLAYER_MONEY'); assert(u.root.content:GetHeight() < narrow)
    assert(mail.GoldRules:Delete('g2', 2)); alt.name = originalName
    mail.GoldSettings:Load('g1')
    balance = 100000001; fire('PLAYER_MONEY')
    assert(not secondRow:IsShown() and not secondRow.review:GetScript('OnClick'))
    local penny = mail:T('GOLD.coins', '0', '0', '1')
    assert(p.previewLabel:GetText():find(penny, 1, true))
    Pick(p.mode, 'fixed'); p.gold:SetValue('2', true); Click(p.save)
    Row(mail:T('GOLD.fixed')); Row(mail:T('GOLD.coins', '2', '0', '0'))
    assert(not u.action:IsEnabled() and not mail.RuleSendController.owned and #mail.SendRules:List() == 0)
    Pick(p.senderID, alt.id); Pick(p.recipientID, me.id); Click(p.save)
    assert(u.action:IsShown() and not u.root.goldRows[1]:IsShown() and u.root.rows[1]:IsShown())
    Pick(p.senderID, me.id); Pick(p.recipientID, alt.id); Click(p.save)
    Row(alt.name)
    assert((env.SendMailNameEditBox:GetText() or '') == '' and not mail.Compose.pendingSend)
    local confirm
    core.ItemConfirmation.Show = function(_, options) confirm = options end
    Click(tabs.buttons.cache); Click(root.mailCacheSettings.goldDelete); confirm.OnAccept()
    assert(not u.root.goldRows[1]:IsShown() and u.root.rows[1]:IsShown())
    Click(tabs.buttons.rules); Click(p.new)
    assert(not p.copy:IsShown() and p.save.label:GetText() == mail:T('GOLD.save'))
    Pick(p.senderID, me.id); Pick(p.recipientID, alt.id); p.gold:SetValue('7', true); Click(p.save)
    assert(mail.GoldSettings.draft.id == 'g3') -- deleted g2 not reused
    p.gold:SetValue('8', true); Click(p.save)
    assert(p.statusLabel:GetText() == mail:T('GOLD.updated', 'g3'))
    Pick(p.mode, 'reserve'); p.gold:SetValue('7000', true)
    assert(p.statusLabel:GetText() == mail:T('GOLD.editing', 'g3'))
    for _, width in ipairs({280, 400, 1000}) do
        root:SetWidth(width); helpers.refreshPanel()
        assert(p.copy:IsShown() and p.copy:IsEnabled() and p.copy.label:GetText() == mail:T('GOLD.copy'))
        assert(p.save.label:GetText() == mail:T('GOLD.update'))
        local _, x, y = p.copy:GetPoint(1)
        assert(x + p.copy:GetWidth() <= width and (x >= 232 or y <= p.save.points[1][3] - 28))
    end
    Click(p.copy)
    local entries = mail.db.goldRules.entries
    assert(entries.g3.copper == 80000 and entries.g3.mode == 'fixed')
    assert(entries.g4.copper == 70000000 and entries.g4.mode == 'reserve')
    assert(mail.GoldSettings.draft.id == 'g4' and p.statusLabel:GetText() == mail:T('GOLD.saved', 'g4'))
    return mail
end
local mail = Open()
mail.db.goldRules = { version = 1, revision = 2, entries = { g2 = { id = 'g2', mode = 'fixed', copper = 99999999999999,
    senderID = 'Player-Test-1', recipientID = 'Player-Alt' } } }
mail = Open(mail.Copy(mail.db))
assert(mail.GoldRules:List()[1].id == 'g2' and #mail.SendRules:List() == 0)
assert(not mail.GoldRules:ReadPreview(mail.GoldRules:List()[1]))
local store = mail.db.goldRules
store.entries.g1, store.entries.g3 = mail.Copy(store.entries.g2), mail.Copy(store.entries.g2)
store.entries.g1.id, store.entries.g3.id = 'g1', 'g3'
store.entries.g2, store.lastNumber, store.revision = nil, nil, 21
local rule = mail.Copy(store.entries.g1)
assert(mail.GoldRules:Save(rule, 21) == 'g1')
rule.id = nil
for n = 4, 10 do assert(mail.GoldRules:Save(rule, store.revision) == 'g' .. n) end
local sorted = mail.GoldRules:List()
assert(sorted[1].id == 'g1' and sorted[2].id == 'g3' and sorted[8].id == 'g9' and sorted[9].id == 'g10')
print('PASS GoldManifest', target, language)
