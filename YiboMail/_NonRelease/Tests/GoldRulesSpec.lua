-- From repo root: lua YiboMail/_NonRelease/Tests/GoldRulesSpec.lua Mists|Forever zh|en
local target, language = arg[1], arg[2] or 'zh'
assert(target == 'Mists' or target == 'Forever')
dofile('YiboMail/_NonRelease/Tests/RecipientUISpec.lua')
local A = YiboMail
local methods = getmetatable(MailFrame).__index
function methods:SetNumeric(value) self.numeric = value end
A.Core.Locale.language = language
A.Core.Database = { GetDB = function() end }
dofile('YiboCore/Data/Characters.lua')
local forever = target == 'Forever'
local function Character(id, name)
    return { id = id, name = forever and name .. ' Doe' or name, realm = forever and '' or 'Realm', faction = 'Alliance' }
end
local a, b = Character('Player-1', 'Alpha'), Character('Player-2', 'Beta')
local roster, player = { a, b, Character('legacy:3', 'Temporary') }, a
local C = A.Core.Characters
function C:GetAllCached() return roster end
function C:GetCurrent() return player end
function C:GetCurrentID() return player.id end
local confirm
A.Core.ItemConfirmation = { Show = function(_, options) confirm = options end }
local writes = 0
local function Forbidden() writes = writes + 1; error('native write') end
SendMail, SetSendMailMoney, SetSendMailCOD, ClearSendMail = Forbidden, Forbidden, Forbidden, Forbidden
A.Compose = { WriteDraftFields = Forbidden }
GetMoney = function() return 25000 end
local outbox = SendMailNameEditBox; outbox:SetText('Manual')
local function Load(file) dofile('YiboMail/' .. file .. '.lua') end
Load(target .. '/Target'); Load('Recipients'); Load('Common/RecipientRuntime')
if forever then Load('Forever/RecipientRuntime') end
local address = forever and 'Beta Doe' or 'Beta-Realm'
A.db = { settings = {}, rules = { [4] = { recipient = address }, [5] = { recipient = address, kind = 'gold' },
    [6] = { recipient = address, money = 100 } }, sendRules = { r7 = { kind = 'fixed', recipient = address, itemID = 8 },
    r8 = { kind = 'item', recipient = address, itemID = 9, copper = 42 } } }
Load('SendRules'); A.SendRules:Initialize(); Load('ViewModel'); Load('SendRulesSettings')
Load('Common/GoldRules'); Load('Common/GoldSettings')
local G, S, UI = A.GoldRules, A.SendRulesSettings, A.GoldSettings
assert(#A.SendRules:List() == 1 and A.SendRules:List()[1].itemID == 4 and #G:List() == 0)
assert(not A.SendRules:Save(A.db.sendRules.r8))
assert(#G:Roster() == 2)
local rule = { senderID = a.id, recipientID = b.id, mode = 'fixed', copper = 1 }
local mixed = A.Copy(rule); mixed.itemID = 4; assert(not G:Save(mixed, 0))
A.db.goldRules = { version = 2 }; assert(not G:Save(rule, 0) and A.db.goldRules.version == 2); A.db.goldRules = nil
local profile = { balance = 100, limit = 100, postage = 1 }
local faction = b.faction; b.faction = nil; assert(not G:Preview(rule, profile)); b.faction = faction
player = b; assert(select(4, G:ReadPreview(rule)) == nil); player = a
if forever then
    b.name = 'Beta'; assert(not G:Save(rule, 0)); b.name = address
else
    b.realm = 'Other'; assert(not G:Preview(rule, profile)); b.realm = 'Realm'
end
for _, id in ipairs({ a.id, 'legacy:3', 'Manual', address }) do
    local bad = A.Copy(rule); bad.recipientID = id; assert(not G:Save(bad, 0))
end
for _, duplicate in ipairs({ Character('Player-5', 'Beta'), Character(b.id, 'Other') }) do
    roster[4] = duplicate; assert(not G:Save(rule, 0)); roster[4] = nil
end
for _, s in ipairs({ '1e5', '1.0', ' 2', '-1', '0x10', '100000000000000', '' }) do assert(not G:Parse(s)) end
for _, v in ipairs({ -1, 0/0, math.huge, 0.01, 1e14, '1', false }) do
    for i = 1, 4 do
        local values = { 1, 100, 1, 100 }; values[i] = v
        assert(not G:Calculate('fixed', unpack(values)))
    end
end
assert(not G:Calculate('fixed', 0, 20, 1, 100))
assert(not G:Calculate('fixed', 10, 11, 2, 100))
assert(not G:Calculate('reserve', 10, 12, 2, 100))
assert(not G:Calculate('reserve', 0, 103, 2, 100))
assert(not G:Calculate('fixed', 1, 20, nil, 10))
assert(not G:Calculate('fixed', 1, 20, 1, nil))
assert(G:Calculate('reserve', 10, 13, 2, 100).amount == 1)
assert(G:Calculate('reserve', 0, 102, 2, 100).remaining == 0)
assert(G:Calculate('fixed', 99999999999999, 99999999999999, 0, 99999999999999).remaining == 0)
local parent = CreateFrame('Frame', nil, UIParent)
local business, cache = CreateFrame('Frame', nil, parent), CreateFrame('Frame', nil, parent)
local host = { availableHeight = 500 }
function host.refreshPanel() return S:Host(parent, host, business, cache, 400, 376) end
local function Click(c) assert(c:IsEnabled()); c:GetScript('OnClick')(c) end
-- Start in the gold editor; GoldManifestSpec exercises both real editors.
S.ruleType = 'gold'
host.refreshPanel(); Click(parent.mailSettingsTabs.buttons.rules)
local p = parent.goldPanel
assert(p:IsShown() and not p.save:IsEnabled())
local function Pick(c, value)
    for _, button in ipairs(c.menu.buttons) do
        if button.option.value == value then Click(button); return end
    end
    error('option missing: ' .. value)
end
Pick(p.senderID, a.id); Pick(p.recipientID, b.id); p.gold:SetValue('10000', true)
assert(UI.draft.copper == 100000000)
for _, field in ipairs({ p.silver, p.copper }) do
    field:SetValue('100', true); assert(not p.save:IsEnabled() and not UI.draft.copper)
    field:SetValue('', true)
end
for _, value in ipairs({ '1.2', '-1', '10000000000', '1e4', ' 2', '' }) do
    p.gold:SetValue(value, true); assert(not p.save:IsEnabled())
end
for _, n in ipairs({ 0, 1, 99, 100, 9999, 10000, 125595892, 99999999999999 }) do
    assert(G:ParseCoins(G:Coins(n)) == n)
end
p.gold:SetValue('1', true)
assert(p.previewLabel:GetText():find(address, 1, true), p.previewLabel:GetText())
assert(p.lockLabel:GetText() == A:T('GOLD.lock') and not p.statusLabel:GetText():find('GOLD.'))
Click(p.save); local id = UI.draft.id
assert(id == 'g1' and #G:List() == 1 and not G:Save(rule, 0))
Click(p.new); Pick(p.savedRules, id); Pick(p.mode, 'reserve'); p.gold:SetValue('', true); p.silver:SetValue('50', true); Click(p.save)
local edited = A.Copy(A.db)
assert(edited.goldRules.revision == 2 and edited.goldRules.lastNumber == 1)
p.gold:SetValue('7', true); Click(p.copy)
assert(UI.draft.id == 'g2' and A.db.goldRules.entries.g1.copper == 5000 and A.db.goldRules.entries.g2.copper == 75000)
A.db = edited; A.SendRules:Initialize(); Load('Common/GoldRules'); Load('Common/GoldSettings')
G, UI = A.GoldRules, A.GoldSettings
parent.goldPanel = nil; host.refreshPanel(); p = parent.goldPanel; Pick(p.savedRules, id)
assert(p.gold:GetText() == '0' and p.silver:GetText() == '50' and UI.draft.mode == 'reserve' and #G:List() == 1)
assert(#A.SendRules:List() == 1 and A.db.sendRuleRevision == 0)
A.Core.ItemResolver = { GetInfo = function() return { name = 'Item', classID = 1 } end }
assert(#A.SendRules:Match({ { itemID = 8 }, { itemID = 9 } }, {}).groups == 0)
local facts = { balance = 25000, limit = 20000, postage = 30, session = 1, mailbox = true, idle = true, verified = true,
    draft = { recipient = address, money = 19970, cod = 0, codMode = false, items = 0, currencies = 0,
        subject = 'Test', body = '', revision = 4 } }
local function Begin()
    -- Each case is an independent simulation; a stopped lane cannot be reset.
    Load('Common/GoldRules'); G = A.GoldRules
    local f = A.Copy(facts)
    local review = G:OfflineReview(function() return f end)
    assert(G:OfflineReview(Forbidden) == review)
    assert(not review:Confirm({}, true))
    local q, ticket = review:Begin(id); assert(q and q.amount == 19970 and q.remaining == 5000, ticket)
    assert(not review:Begin(id)); q.amount = 0
    return review, ticket, f
end
for _, name in ipairs({ 'balance', 'postage', 'limit', 'session', 'mailbox', 'idle', 'verified' }) do
    local r, ticket, f = Begin(); f[name] = type(f[name]) == 'number' and f[name] + 1 or false
    assert(not r:Confirm(ticket, true) and not r:Confirm(ticket, true))
end
for key, value in pairs(facts.draft) do
    local r, ticket, f = Begin(); f.draft[key] = type(value) == 'number' and value + 1 or 'changed'
    assert(not r:Confirm(ticket, true))
end
local r, ticket = Begin(); player = b; assert(not r:Confirm(ticket, true)); player = a
r, ticket = Begin(); roster[2] = nil; assert(not r:Confirm(ticket, true)); roster[2] = b
r, ticket = Begin(); assert(not r:Confirm(ticket, false) and not r:Confirm(ticket, true))
r, ticket = Begin(); assert(r:Confirm(ticket, true)); assert(not r:Confirm(ticket, true)); r:Stop()
assert(r:Result(ticket, 'success') == 'unknown' and not r:Begin(id))
for result, state in pairs({ success = 'clientSuccess', failed = 'failed', timeout = 'unknown' }) do
    r, ticket = Begin(); assert(r:Confirm(ticket, true)); assert(r:Result(ticket, result) == state and not r:Begin(id))
end
r, ticket = Begin(); Click(p.save); assert(not r:Confirm(ticket, true))
Click(parent.mailSettingsTabs.buttons.cache); Click(cache.goldDelete); assert(#G:List() == 1)
confirm.OnAccept(); assert(#G:List() == 0 and #A.SendRules:List() == 1)
assert(outbox:GetText() == 'Manual' and writes == 0)
print('PASS GoldRules', target, language)
