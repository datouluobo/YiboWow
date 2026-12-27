local target, language = arg[1], arg[2] or 'zh'
local forever = target == 'Forever'
local function Click(c) c:GetScript('OnClick')(c) end
-- Both actual target TOCs, lifecycle, settings entry and saved database reload.
local Boot = dofile('_NonRelease/MailForever/Harness.lua')
local function Open(saved)
    local env, core, mail = Boot(saved, nil, forever)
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
    root.goldPanel.amount:SetValue('123', true)
    s.requestedTab = 'rules'; helpers.refreshPanel()
    assert(types.activeID == 'item' and not root.goldPanel:IsShown())
    s.panel.target:SetValue('Unsaved', true)
    Click(types.buttons.gold)
    assert(mail.GoldSettings.changed and root.goldPanel.amount:GetText() == '123')
    Click(tabs.buttons.cache)
    assert(not types:IsShown() and not root.goldPanel:IsShown() and not s.panel:IsShown())
    Click(tabs.buttons.rules)
    assert(types:IsShown() and root.goldPanel:IsShown() and root.goldPanel.amount:GetText() == '123')
    Click(types.buttons.item)
    assert(s.dirty and s.draft.recipient == 'Unsaved' and s.panel.target:GetText() == 'Unsaved')
    Click(types.buttons.gold)
    for _, width in ipairs({ 280, 400, 1000 }) do
        root:SetWidth(width); helpers.refreshPanel()
        assert(root.goldPanel:IsShown() and root.goldPanel.lockLabel:GetText() == mail:T('GOLD.lock'))
        assert(root.goldPanel.lockLabel:GetHeight() >= root.goldPanel.lockLabel:GetStringHeight())
    end
    return mail
end
local mail = Open()
mail.db.goldRules = { version = 1, revision = 2, entries = { g2 = { id = 'g2', mode = 'fixed', copper = 1,
    senderID = 'Player-1', recipientID = 'Player-2' } } }
mail = Open(mail.Copy(mail.db))
assert(mail.GoldRules:List()[1].id == 'g2' and #mail.SendRules:List() == 0)
assert(not mail.GoldRules:ReadPreview(mail.GoldRules:List()[1]))
print('PASS GoldManifest', target, language)
