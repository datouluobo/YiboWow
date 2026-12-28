-- Run from the repository root: lua YiboMail/_NonRelease/Tests/NativeInboxSpec.lua
local methods = {}
methods.SetJustifyV = function() end
methods.SetWordWrap = function() end
methods.SetVertexColor = function() end
methods.SetTextInsets = function() end
function methods:SetHitRectInsets(...) self.hitRect = { ... } end
local function Frame(parent)
    local control = setmetatable({ parent = parent, children = {}, shown = true, enabled = true, width = 340, height = 400, level = parent and parent.level + 1 or 1, scripts = {}, points = {}, alpha = 1 }, { __index = methods })
    if parent then parent.children[#parent.children + 1] = control end
    return control
end
for _, name in ipairs({ "SetBackdrop", "EnableMouse", "SetJustifyH", "SetFont", "SetAllPoints", "SetAutoFocus", "SetMaxLetters", "RegisterForClicks", "SetTexture", "SetDesaturated", "SetOwner", "SetHyperlink", "AddLine", "Raise", "ClearFocus", "SetChecked", "SetColorTexture", "SetToplevel", "SetTextColor", "SetBackdropColor", "SetBackdropBorderColor" }) do methods[name] = function() end end
function methods:GetChildren() return unpack(self.children) end
function methods:SetTexCoord(...) self.texCoord = { ... } end
function methods:SetBackdropBorderColor(...) self.borderColor = { ... } end
function methods:SetTextColor(...) self.textColor = { ... } end
function methods:GetRegions() return end
function methods:GetParent() return self.parent end
function methods:SetParent(parent)
    for i, child in ipairs(self.parent.children) do if child == self then table.remove(self.parent.children, i); break end end
    self.parent = parent; parent.children[#parent.children + 1] = self
end
function methods:GetAlpha() return self.alpha end
function methods:SetAlpha(value) self.alpha = value end
function methods:SetPoint(...) self.points[#self.points + 1] = { ... } end
function methods:ClearAllPoints() self.points = {} end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetWidth(w) self.width = w end
function methods:SetHeight(h) self.height = h end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetFrameLevel() return self.level end
function methods:SetFrameLevel(v) self.level = v end
function methods:GetFrameStrata() return self.strata or "MEDIUM" end
function methods:SetFrameStrata(v) self.strata = v end
function methods:SetText(v) self.text = v end
function methods:GetText() return self.text or "" end
function methods:SetScript(k, v) self.scripts[k] = v end
function methods:GetScript(k) return self.scripts[k] end
function methods:RegisterEvent() end
function methods:HookScript(k, v) self.hooks = self.hooks or {}; self.hooks[k] = v end
function methods:CreateFontString() return Frame() end
function methods:CreateTexture() return Frame() end
function methods:SetShown(v) self.shown = v end
function methods:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:SetEnabled(v) self.enabled = v end
function methods:IsEnabled() return self.enabled end
function methods:SetScrollChild(v) self.child = v end
function methods:SetContentHeight(v) self.contentHeight = v end
function methods:SetVerticalScroll(v) self.offset = v end
function CreateFrame(_, _, parent) return Frame(parent) end
UIParent = Frame(); MailFrame = Frame(UIParent); InboxFrame = Frame(MailFrame); GameTooltip = Frame()
OpenMailFrame = Frame(UIParent); OpenMailFrame:Hide()
local openedLetters = 0
function OpenMail_Update()
    assert(OpenMailFrame.updateButtonPositions == true, "Native attachment layout must refresh on each open")
    openedLetters = openedLetters + 1; OpenMailFrame.updateButtonPositions = false
end
function ShowUIPanel(control) control:Show() end
function HideUIPanel(control) control:Hide() end
YiboCore = { Capabilities = { Register = function() end } }; dofile("YiboCore/_NonRelease/Tests/LoadLocale.lua"); dofile("YiboCore/UI/Theme.lua"); dofile("YiboCore/UI/Input.lua")
InCombatLockdown = InCombatLockdown or function() return false end
dofile("_NonRelease/CoreIdentityDomainsR1/LoadClient.lua")
dofile('YiboCore/Runtime/ItemResolver.lua')
-- Keep the real dropdown/buttons; scroll geometry is outside this regression.
function YiboCore.UITheme:CreateScrollFrame(parent) return Frame(parent) end
dofile("YiboMail/Namespace.lua")
dofile("YiboMail/Locales/zh.lua"); dofile("YiboMail/Locales/en.lua")
local Addon = YiboMail; Addon.Core = YiboCore
Addon.db = { settings = {} }
local current = { id = "char", name = "Current", realm = "Realm" }
Addon.Core.Database = { GetDB = function() return nil end }
dofile("YiboCore/Data/Characters.lua")
local formatName = Addon.Core.Characters.FormatName
Addon.Core.Characters = { GetCurrent = function() return current end, GetAllCached = function() return { current } end, FormatName = formatName }
dofile('_NonRelease/MailPerformance20261029/IdentityMock.lua')(Addon.Core.Characters)
local opened
Addon.Core.AccountView = { NotifyPageChanged = function() end, Toggle = function(_, page) opened = page end }
Addon.GetInboxPreferences = function() return { rememberFilters = false, selectItems = true, selectMoney = true } end
Addon.SelectByDefault = function() return true end
local first = { attachmentIndex = 1, variantKey = "item:A", quantity = 2, name = "A" }
local second = { attachmentIndex = 2, variantKey = "item:B", quantity = 3, name = "B" }
local mail = { signature = "sig", inboxIndex = 1, sender = "sender", subject = "subject", money = 100, cod = 0, attachments = { first, second } }
local entry = { character = current, key = "key", actionable = true, mail = mail }
Addon.ViewModel = {
    GetMails = function(_, _, options) return options.search == "missing" and {} or { entry } end,
    GetGroups = function() return {} end,
    ActionID = function(_, _, key, slot) return key .. ":" .. tostring(slot) end,
    Escape = function(_, value) return value end,
    Money = function(_, value) return tostring(value) end,
    Expiry = function() return "20 days" end,
    ExpiryColor = function() return 0.25, 0.9, 0.35 end,
}
Addon.Items = { GetState = function() return { currentCount = 1, totalCount = 1 } end }
Addon.Scanner = { updated = true, ReadVisible = function() return { mail }, 1, 1 end, ReadTarget = function() return mail, 1, 1 end, BeginCollection = function() end, Schedule = function() end, Signature = function() return "after" end }
GetTime = function() return 0 end
C_Timer = { After = function() end }
local calls = 0
TakeInboxMoney = function() calls = calls + 1 end
local takenSlot
TakeInboxItem = function(index, slot) assert(index == 1); calls = calls + 1; takenSlot = slot end
GetContainerNumFreeSlots = function() return 10, 0 end
local stubView = Addon.ViewModel
dofile("YiboMail/ViewModel.lua")
local realView = Addon.ViewModel
dofile("YiboMail/CacheUI.lua")
function methods:GetStringWidth() return #(self.text or "") * 7 end
function methods:GetStringHeight() return math.max(1, math.ceil(self:GetStringWidth() / math.max(1, self:GetWidth()))) * 14 end
local realExpiry = Addon.ViewModel.Expiry
stubView.ItemBorder, stubView.AttachmentBorder = Addon.ViewModel.ItemBorder, Addon.ViewModel.AttachmentBorder
stubView.AttachmentName, stubView.AttachmentLink = Addon.ViewModel.AttachmentName, Addon.ViewModel.AttachmentLink
stubView.CharacterLabel, stubView.CounterpartLabel = Addon.ViewModel.CharacterLabel, Addon.ViewModel.CounterpartLabel
Addon.ViewModel = stubView
dofile("YiboMail/Inbox.lua"); dofile("YiboMail/Common/CollectionRuntime.lua"); dofile("YiboMail/Mists/CollectionRuntime.lua"); dofile("YiboMail/Common/Queue.lua"); dofile("YiboMail/Common/Returns.lua"); dofile("YiboMail/NativeUI.lua"); dofile("YiboMail/Common/MoneySendConfirmation.lua"); dofile("YiboMail/Mists/NativeSend.lua"); dofile("YiboMail/Common/InboxUI.lua"); dofile("YiboMail/Common/ReturnUI.lua")
local native, queue = Addon.NativeUI, Addon.Queue
native:CreateInbox(); native:RefreshInbox()
local panel = native.inbox
assert(panel.collect.label:GetText() == "收取")
local function Click(control) assert(control:IsShown() and control:IsEnabled()); control:GetScript("OnClick")(control) end
assert(panel.rows[1].summary:GetText():find("附件 2 个", 1, true) and panel.rows[1].detail:GetText():find("金币", 1, true))
assert(panel.rows[1].count:GetText() == "", "Multi-attachment envelopes must not display the first stack as their total")
mail.openedByUser = true; native:RefreshInbox()
assert(panel.rows[1].title.textColor[1] == 0.60 and panel.rows[1].detail.textColor[1] == 0.65)
mail.openedByUser, mail.wasRead = false, true; native:RefreshInbox()
assert(panel.rows[1].title.textColor[1] == 1 and panel.rows[1].detail.textColor[1] == 1)
mail.attachments = { first }; native:RefreshInbox()
assert(panel.rows[1].summary:GetText():find("附件 1 个", 1, true) and panel.rows[1].count:GetText() == "2")
mail.attachments, mail.money, mail.cod = {}, 0, 250; native:RefreshInbox()
assert(panel.rows[1].summary:GetText():find("附件 0 个", 1, true) and panel.rows[1].detail:GetText():find("付款", 1, true))
mail.attachments, mail.money, mail.cod = { first, second }, 100, 0; native:RefreshInbox()
local readCalls = 0
GetInboxText = function(index) assert(index == 1); readCalls = readCalls + 1 end
assert(not mail.openedByUser and readCalls == 0)
Click(panel.rows[1]); assert(panel.expanded.key and panel.used > 1 and openedLetters == 0)
assert(mail.openedByUser and readCalls == 1)
Click(panel.rows[1]); assert(not panel.expanded.key and openedLetters == 0)
assert(readCalls == 1, "Collapsing must not read the mail again")
panel.rows[1]:GetScript("OnClick")(panel.rows[1], "RightButton"); assert(openedLetters == 1 and OpenMailFrame:IsShown() and InboxFrame.openMailID == 1 and not panel.expanded.key)
Click(panel.rows[1]); assert(panel.expanded.key and OpenMailFrame:IsShown() and openedLetters == 1)
panel.rows[1]:GetScript("OnClick")(panel.rows[1], "RightButton"); assert(not OpenMailFrame:IsShown() and panel.expanded.key and openedLetters == 1)
panel.rows[1]:GetScript("OnClick")(panel.rows[1], "RightButton"); assert(OpenMailFrame:IsShown() and openedLetters == 2)
Click(panel.rows[1]); assert(not panel.expanded.key and OpenMailFrame:IsShown())
panel.rows[1]:GetScript("OnClick")(panel.rows[1], "RightButton"); assert(not OpenMailFrame:IsShown() and not panel.expanded.key)
local function Menu(value)
    Click(panel.menu)
    assert(panel.menu.menu:GetParent() == panel)
    assert(panel.menu.menu:GetFrameLevel() > panel.rows[1]:GetFrameLevel())
    native:SuppressInboxContent(); assert(panel.menu.menu:IsShown())
    for index, option in ipairs(panel.menu.options) do
        if option.value == value then Click(panel.menu.menu.buttons[index]); return end
    end
    error("Missing menu action: " .. value)
end
Menu("select"); assert(panel.selection["key:money"] and panel.selection["key:1"] and panel.selection["key:2"])
assert(panel.collect.label:GetText() == "收取 2", "Attachment count excludes coins and stack quantity")
assert(panel.rows[1].check:GetCheckState() == "checked")
Click(panel.rows[1].check); assert(not next(panel.selection) and panel.rows[1].check:GetCheckState() == "unchecked")
Click(panel.rows[1]); Click(panel.rows[2].check)
assert(panel.selection["key:1"] and not panel.selection["key:2"] and not panel.selection["key:money"])
assert(panel.rows[1].check:GetCheckState() == "partial" and panel.expanded.key)
assert(panel.rows[2].check:GetHeight() == 32 and panel.rows[2].check:GetFrameLevel() > panel.rows[2]:GetFrameLevel())
Click(panel.rows[1].check); assert(panel.rows[1].check:GetCheckState() == "checked")
Click(panel.rows[1].check); assert(not next(panel.selection) and not panel.collect:IsEnabled())
native:Collect(); assert(panel.notice and calls == 0)
Menu("clear"); assert(queue.state == "idle")
Menu("sort"); assert(panel.options.sort == "inbox" and panel.notice)
local hasAccount
for _, option in ipairs(panel.menu.options) do if option.value == "account" then hasAccount = true end end
assert(hasAccount)
native:InboxMenuAction("account"); assert(opened == "mail-inbox")
panel.options.search = "missing"; Menu("select"); assert(not next(panel.selection) and panel.notice)
panel.options.search = ""; Menu("select")
local changed = Addon.Copy(mail); changed.attachments[1].attachmentIndex, changed.attachments[2].attachmentIndex = 2, 1
Addon.Scanner.ReadVisible = function() return { changed } end
Click(panel.collect); assert(panel.notice and calls == 0 and queue.state == "idle")
Addon.Scanner.ReadVisible = function() return { mail }, 1, 1 end
Menu("clear"); Click(panel.rows[2].check)
assert(panel.collect.label:GetText() == "收取 1")
Click(panel.collect); assert(queue.pending and calls == 1 and takenSlot == 1 and #queue.actions == 1)
assert(panel.rows[1].summary:GetText() ~= "" and panel.expanded.key and not panel.rows[2].check:IsEnabled())
native:Collect(); assert(calls == 1 and panel.notice)
Menu("pause"); assert(queue.state == "paused" and queue.pending)
local pausedActions = queue.actions
native:InboxMenuAction("clear"); assert(queue.actions == pausedActions and panel.notice)
panel.rows[2].check:GetScript("OnClick")(panel.rows[2].check); assert(panel.selection["key:1"])
queue.pending = nil; native:RefreshInbox(); Menu("clear"); assert(queue.state == "idle" and not next(panel.selection))
entry.actionable, entry.restriction = false, "同签名邮件：无法唯一定位"; native:RefreshInbox()
assert(not panel.rows[1].check:IsEnabled() and panel.rows[1].check:GetAlpha() == 0.45)
entry.actionable = true; native:RefreshInbox(); Click(panel.rows[1].check); Click(panel.rows[1].check); assert(not next(panel.selection))
local ok = queue:Start({}); assert(not ok and calls == 1)
-- COD attachment clicks open the native letter and delegate payment confirmation.
mail.cod, entry.actionable, entry.restriction = 250, false, "付款取信请使用原生邮箱"
panel.expanded.key = true; native:RefreshInbox()
local confirmations, availableMoney, lastPopup = 0, 1000
local originalOpenMailUpdate = OpenMail_Update
OpenMail_Update = function() originalOpenMailUpdate(); OpenMailFrame.cod = mail.cod end
OpenMailAttachment_OnClick = function(_, slot)
    assert(OpenMailFrame:IsShown() and InboxFrame.openMailID == 1 and slot == 1)
    confirmations = confirmations + 1
    lastPopup = availableMoney < OpenMailFrame.cod and "COD_ALERT" or "COD_CONFIRMATION"
end
assert(not panel.rows[1].check:IsEnabled() and not panel.rows[2].check:IsEnabled())
Click(panel.rows[2]); assert(lastPopup == "COD_CONFIRMATION" and confirmations == 1 and calls == 1)
Click(panel.rows[2]); assert(confirmations == 2 and OpenMailFrame:IsShown() and calls == 1)
availableMoney = 0; Click(panel.rows[2]); assert(lastPopup == "COD_ALERT" and calls == 1)
panel.rows[2]:GetScript("OnClick")(panel.rows[2], "RightButton"); assert(not OpenMailFrame:IsShown())
panel.rows[2]:GetScript("OnClick")(panel.rows[2], "RightButton"); assert(OpenMailFrame:IsShown())
local codGroup = { item = first, quantity = first.quantity, sources = { { entry = entry, item = first } } }
native:ItemTile(codGroup, 1, 6); assert(panel.tiles[1]:IsEnabled())
Click(panel.tiles[1]); assert(confirmations == 4 and calls == 1)
local staleCOD = Addon.Copy(mail); staleCOD.signature = "changed"
Addon.Scanner.ReadVisible = function() return { staleCOD } end
native:CollectCOD(entry, first); assert(confirmations == 4 and panel.notice)
Addon.Scanner.ReadVisible = function() return { mail }, 1, 1 end
queue.pending = {}; native:CollectCOD(entry, first); assert(confirmations == 4)
queue.pending = nil; mail.cod, entry.actionable = 0, true
print("PASS: COD expanded attachment opens native letter; native payment and insufficient-funds paths; repeated clicks; right-click toggle; COD grid; stale/pending guards; no direct charge")
local savedAttachments, savedMoney = mail.attachments, mail.money
mail.attachments, mail.money = {}, 0; native:RefreshInbox()
assert(panel.rows[1].delete:IsShown() and not panel.rows[1].check:IsShown())
local deleted, canDelete = 0, true
InboxItemCanDelete = function() return canDelete end
DeleteInboxItem = function(index) assert(index == 1); deleted = deleted + 1 end
Click(panel.rows[1].delete); assert(deleted == 1 and not panel.rows[1].delete:IsEnabled())
assert(not OpenMailFrame:IsShown() and InboxFrame.openMailID == nil, "Deleting the open empty letter must not leave the next mail open")
native:DeleteEmptyMail(entry); assert(deleted == 1)
native.deleting = nil; canDelete = false; native:DeleteEmptyMail(entry); assert(deleted == 1)
canDelete = true; mail.money = 1; native:DeleteEmptyMail(entry); assert(deleted == 1)
mail.money, mail.attachments = savedMoney, savedAttachments; native:RefreshInbox()
assert(not panel.rows[1].delete:IsShown() and panel.rows[1].check:IsShown())
print("PASS: empty-mail X; native deletion permission; repeat-click guard; recheck contents; pooled row restores checkbox")
Addon.Items.Events = { Register = function() end, RegisterSignal = function() end }
SendMailFrame = Frame(MailFrame)
Addon.FEATURES.send = false -- This spec stubs only the inbox-side native widgets.
local originalHeight = MailFrame:GetHeight()
native:Install(); assert(native.installed and not native.send and not native.fillPreview)
assert(MailFrame:GetHeight() == originalHeight and not Addon.Compose and not Addon.Rules and not Addon.MailUI)
MailFrame.hooks.OnHide(); SendMailFrame.hooks.OnShow()
-- Quality comes from cached item data or a saved link, and pooled tiles reset it.
local qualityItem = { itemID = 123, itemLink = "|cff0070dd|Hitem:123|h[Rare]|h|r" }
local group = { item = qualityItem, quantity = 1, sources = {} }
local requested = 0
C_Item = { RequestLoadItemDataByID = function(id) assert(id == 123); requested = requested + 1 end }
GetItemInfo = function() return nil end
native:ItemTile(group, 1, 6); native:ItemTile(group, 1, 6)
local tile = native.inbox.tiles[1]
assert(tile.itemLink == qualityItem.itemLink, "attachment item link available before hover")
assert(tile.borderColor[1] == 0 and tile.borderColor[2] == 112 / 255 and tile.borderColor[3] == 221 / 255 and tile.borderColor[4] == 1)
assert(tile.icon.texCoord[1] == 0.08 and tile.icon.texCoord[2] == 0.92 and requested == 1)
local refreshed = 0
local refreshInbox = native.RefreshInbox
native.RefreshInbox = function() refreshed = refreshed + 1 end
native:OnEvent("GET_ITEM_INFO_RECEIVED", 999, true); assert(refreshed == 0)
local itemTimers, previousTimers = {}, C_Timer
C_Timer = { After = function(_, callback) itemTimers[#itemTimers + 1] = callback end }
Addon.Scanner.IsOpen = function() return true end
native:OnEvent("GET_ITEM_INFO_RECEIVED", 123, true)
assert(refreshed == 0 and #itemTimers == 1 and not native.pendingItemInfo[123])
table.remove(itemTimers, 1)(); assert(refreshed == 1)
C_Timer = previousTimers
GetItemInfo = function() return 'Name without quality' end
native:ItemTile(group, 1, 6)
assert(refreshed == 1 and requested == 1, 'cached name without quality must not recursively refresh the inbox')
native.RefreshInbox = refreshInbox
ITEM_QUALITY_COLORS = { [4] = { r = 0.64, g = 0.21, b = 0.93 } }
GetItemInfo = function() return "Epic", nil, 4 end
native:ItemTile(group, 1, 6); assert(tile.borderColor[1] == 0.64 and tile.borderColor[3] == 0.93)
group.item = {}; GetItemInfo = function() return nil end
native:ItemTile(group, 1, 6); assert(tile.borderColor[1] == 0.55 and tile.borderColor[4] == 1)
print("PASS: checkbox toggle/partial/pooling/hit area/layers/disabled guards; one-click selected-only collection; no automatic all-selection; atomic batch validation; original letter and dropdown operations")
print("PASS: attachment quality border; link fallback; item data arrival; pooled tile color reset; cropped icon")
-- A complete seven-column row consumes the usable width, at multiple panel sizes.
local gridGroups = {}
panel = native.inbox
-- WoW frame geometry is separate from Lua metadata such as panel.width.
panel.GetWidth = function(control) return control.viewportWidth end
for index = 1, 8 do gridGroups[index] = { item = { name = 'Grid ' .. index }, quantity = 1, sources = {} } end
Addon.ViewModel.GetGroups = function() return gridGroups end
Addon.Queue.state, Addon.Queue.pending = 'idle', nil
MailFrame:Show(); InboxFrame:Show(); panel:Show()
panel.mode, panel.options.search, panel.notice = 'items', 'grid', nil
for _, width in ipairs({ 340, 420 }) do
    panel.viewportWidth = width; panel.scroll:SetWidth(width - 16)
    native:RefreshInbox()
    local usable = width - 16 - Addon.Core.UITheme.Geometry.scrollbarGutter
    local lastTile = panel.tiles[7]
    assert(math.abs(lastTile.points[1][2] + lastTile:GetWidth() - usable) < 0.001, tostring(lastTile.points[1][2]) .. ' + ' .. lastTile:GetWidth() .. ' vs ' .. usable)
    assert(panel.tiles[1]:GetWidth() == lastTile:GetWidth())
    assert(panel.tiles[8].points[1][2] == 0 and panel.tiles[8].points[1][3] < 0)
    assert(panel.status.points[1][4] == 8 and panel.status.points[2][2] == panel.menu)
end
panel.mode = 'mail'; native:RefreshInbox()
assert(panel.status.points[1][4] == 32 and panel.status.points[2][2] == panel.collect)
assert(panel.collect:GetHeight() == Addon.Core.UITheme.Size.compact)
print('PASS: attachment grid fills seven-column width with scrollbar gutter; responsive tile sizing; single-row inbox/attachment footers')
local expiryNow = 1000
Addon.Now = function() return expiryNow end
assert(realExpiry(Addon.ViewModel, { expiresAtEstimate = expiryNow + 29.6 * 86400 }) == '29.6d')
assert(realExpiry(Addon.ViewModel, { expiresAtEstimate = expiryNow + 2 * 3600 }) == '2.0h')
assert(realExpiry(Addon.ViewModel, {}) == '期限未知')
assert(realExpiry(Addon.ViewModel, { expiresAtEstimate = expiryNow - 1 }) == '到期待核实')
print('PASS: expiry numbers without approximation prefix; hourly, unknown and expired states retained')

panel.options.search = 'missing'
Addon.Scanner.validAt, Addon.Scanner.lastError = nil, nil
native:RefreshInbox(); assert(panel.rows[1].title:GetText() == '正在更新邮箱')
Addon.Scanner.lastError = 'header-unavailable'
native:RefreshInbox(); assert(panel.rows[1].title:GetText() == '邮件读取失败')
Addon.Scanner.validAt, Addon.Scanner.lastError = 1000, nil
native:RefreshInbox(); assert(panel.rows[1].title:GetText() == '暂无匹配邮件')
HasNewMail, GetInboxNumItems = function() return true end, function() return 0, 0 end
native:RefreshInbox(); assert(panel.rows[1].title:GetText() == '正在更新邮箱')
print('PASS: pending/failed mailbox reads are distinct from completed empty search results')

-- A visible mailbox list acknowledges mail through the native read API.
local autoReads, marked = {}, 0
local autoOpen, validEntry, textOK = true, true, true
Addon.Scanner.IsOpen = function() return autoOpen end
Addon.Scanner.ReadEntry = function(_, candidate) return validEntry and candidate.mail or nil end
GetInboxText = function(index)
    if not textOK then error('text pending') end
    autoReads[#autoReads + 1] = index
end
Addon.MarkMailOpened = function(_, candidate)
    marked = marked + 1; candidate.mail.openedByUser = true; return true
end
HasNewMail = function() return false end
panel.mode, panel.options.search = 'mail', ''
mail.wasRead, mail.openedByUser = false, false
native:RefreshInbox()
assert(#autoReads == 1 and marked == 1 and mail.wasRead and mail.openedByUser)
native:RefreshInbox(); assert(#autoReads == 1 and marked == 1, 'Repeated renders do not reread acknowledged mail')
mail.wasRead, mail.openedByUser = false, false
panel.options.search = 'missing'; native:RefreshInbox()
assert(#autoReads == 1 and not mail.openedByUser, 'Filtered mail remains unread')
panel.options.search = ''; autoOpen = false; native:RefreshInbox()
assert(#autoReads == 1, 'Closed mailbox snapshots remain unread')
autoOpen, validEntry = true, false; native:RefreshInbox()
assert(#autoReads == 1 and not mail.openedByUser, 'Changed indexes must be revalidated before reading')
validEntry, textOK = true, false; native:RefreshInbox()
assert(marked == 1 and not mail.wasRead and not mail.openedByUser, 'Failed native reads cannot acknowledge mail')
Addon.Queue.message, Addon.Queue.completed, Addon.Queue.actions = '收取中', 0, {}
textOK, Addon.Queue.state = true, 'running'; native:RefreshInbox()
assert(#autoReads == 1, 'Active collection defers automatic reads')
Addon.Queue.state = 'idle'
panel.mode = 'items'
Addon.ViewModel.GetGroups = function()
    return { { item = first, quantity = 2, sources = { { entry = entry }, { entry = entry } } } }
end
native:RefreshInbox()
assert(#autoReads == 2 and marked == 2 and mail.wasRead and mail.openedByUser, 'Attachment sources acknowledge each mail once')
mail.wasRead, mail.openedByUser = false, false
Addon.ViewModel.GetGroups = function() return {} end
native:RefreshInbox()
assert(#autoReads == 2 and not mail.openedByUser, 'Mail without a displayed attachment source is not acknowledged')
panel.mode = 'mail'; local autoAttachments = mail.attachments; mail.attachments = {}
native:RefreshInbox()
assert(#autoReads == 3 and mail.wasRead and mail.openedByUser, 'Text-only letters are acknowledged by the inbox list')
mail.attachments = autoAttachments
print('PASS: inbox/attachment automatic native read; deduplication; filters; closed/changed/failed/collecting guards; text-only mail')

Addon.Core.Locale.language = 'en'
native:RefreshInbox()
local regularHeight = panel.rows[1]:GetHeight()
panel.options.search = 'missing'; native:RefreshInbox()
local emptyRow = panel.rows[1]
assert(emptyRow.title:GetText() == 'No mail found')
assert(emptyRow.title:GetWidth() >= emptyRow.title:GetStringWidth())
assert(emptyRow.detail:GetWidth() == emptyRow:GetWidth() - 64 and emptyRow:GetHeight() > 32)
assert(emptyRow.detail.points[1][3] < emptyRow.title.points[1][3], 'Empty-state guidance is below the title, not in a tiny adjacent subject cell')
panel.options.search = ''; native:RefreshInbox()
assert(panel.rows[1]:GetHeight() == regularHeight, 'A recycled empty-state row restores ordinary mail geometry')
print('PASS: English empty title and wrapped guidance use full row width; pooled mail rows restore their layout')

-- Style the real native send controls with Chinese client text while Core is
-- in English. Native enable/hover callbacks must not restore client labels.
SendMailCancelButton, SendMailMailButton, SendMailNameEditBox = Frame(SendMailFrame), Frame(SendMailFrame), Frame(SendMailFrame)
SendMailCancelButton:SetText('取消'); SendMailMailButton:SetText('发送')
local savedCreate = native.CreateBasicSend
native.CreateBasicSend = function() end -- Native edit widgets are outside this regression.
Addon.FEATURES.send, native.installed = true, nil
native:Install(); native.CreateBasicSend = savedCreate
for _, language in ipairs({ 'en', 'zh' }) do
    Addon.Core.Locale.language = language
    for _, event in ipairs({ 'OnEnable', 'OnDisable', 'OnEnter', 'OnLeave' }) do
        SendMailCancelButton.hooks[event](); SendMailMailButton.hooks[event]()
        assert(SendMailCancelButton.yiboMailSkin.label:GetText() == (language == 'en' and 'Cancel' or '取消'))
        assert(SendMailMailButton.yiboMailSkin.label:GetText() == (language == 'en' and 'Send' or '发送'))
    end
    assert(realExpiry(Addon.ViewModel, { expiresAtEstimate = expiryNow + 29.6 * 86400 }) == '29.6d')
    assert(realExpiry(Addon.ViewModel, { expiresAtEstimate = expiryNow + 2 * 3600 }) == '2.0h')
end
print('PASS: Chinese native send/cancel text respects Core English/Chinese on hover and enable changes; compact d/h units in both languages')

do
    local g = { id = 'stable-attachment', item = first, quantity = first.quantity,
        sources = { { entry = entry, item = first } } }
    local scanner = Addon.Scanner
    panel = native.inbox; MailFrame:Show(); InboxFrame:Show(); panel:Show()
    panel.mode, panel.options.search = 'items', ''
    queue.state, queue.pending, panel.keepTilesDuringQueue = 'idle', nil, nil
    entry.actionable, mail.cod, scanner.refreshPending, scanner.lastError = true, 0, nil, nil
    local groupQuery = Addon.ViewModel.GetGroups
    Addon.ViewModel.GetGroups = function() return { g } end
    native:RefreshInbox()
    local iconTile = panel.tiles[1]
    local hides, textures, desaturations = 0, 0, 0
    local hide, setTexture = iconTile.Hide, iconTile.icon.SetTexture
    iconTile.Hide = function(self) hides = hides + 1; return hide(self) end
    iconTile.icon.SetTexture = function(self, value) textures = textures + 1; return setTexture(self, value) end
    iconTile.icon.SetDesaturated = function(self, value) self.desaturated = value; desaturations = desaturations + 1 end
    iconTile.icon.desaturated = not iconTile.displayAvailable
    native:RefreshInbox(); native:RefreshInbox()
    assert(hides == 0 and textures == 0 and desaturations == 0 and iconTile:IsEnabled(),
        'Unchanged attachment refreshes retain mounted tiles and loaded textures')
    entry.actionable, scanner.refreshPending = false, true
    assert(g.sources[1].entry == entry and not Addon:GetInboxActions(entry, first)[1].actionable)
    native:RefreshInbox(); native:RefreshInbox()
    assert(iconTile.mailGroup == g, tostring(iconTile.mailGroup and iconTile.mailGroup.id))
    assert(not iconTile.icon.desaturated and not iconTile:IsEnabled() and iconTile.eligibleCount == 0,
        tostring(iconTile.icon.desaturated) .. '/' .. tostring(iconTile:IsEnabled()) .. '/' .. tostring(iconTile.eligibleCount) .. '/' .. tostring(iconTile.displayAvailable))
    assert(hides == 0 and textures == 0 and desaturations == 0)
    local collectionCalls = calls; iconTile:GetScript('OnClick')()
    assert(calls == collectionCalls, 'Stable appearance never permits collection from an unverified snapshot')
    g.id = 'replacement-attachment'; native:RefreshInbox()
    assert(iconTile.icon.desaturated and not iconTile:IsEnabled(), 'Recycled tiles cannot lend availability to another group')
    entry.actionable, scanner.refreshPending = true, nil; native:RefreshInbox()
    assert(not iconTile.icon.desaturated and iconTile:IsEnabled())
    entry.actionable, scanner.refreshPending, scanner.lastError = false, true, 'scan-error'
    native:RefreshInbox(); assert(iconTile.icon.desaturated and not iconTile:IsEnabled())
    scanner.lastError, scanner.refreshPending = nil, nil
    native:RefreshInbox(); assert(iconTile.icon.desaturated, 'Persistent stale data still appears unavailable')
    Addon.ViewModel.GetGroups = function() return {} end
    native:RefreshInbox(); assert(hides == 1 and not iconTile:IsShown())
    Addon.ViewModel.GetGroups = function() return { g } end
    entry.actionable = true; native:RefreshInbox(); assert(iconTile:IsShown())
    panel.mode = 'mail'; native:RefreshInbox(); assert(not iconTile:IsShown())
    iconTile.Hide, iconTile.icon.SetTexture = hide, setTexture
    Addon.ViewModel.GetGroups = groupQuery
    local inboxRefresh, sendRefresh, inboxCalls, sendCalls = native.RefreshInbox, native.RefreshSend, 0, 0
    native.RefreshInbox = function() inboxCalls = inboxCalls + 1 end
    native.RefreshSend = function() sendCalls = sendCalls + 1 end
    native:OnEvent('BAG_UPDATE_DELAYED'); native:OnEvent('MAIL_SEND_INFO_UPDATE'); native:OnEvent('MAIL_SEND_SUCCESS')
    assert(inboxCalls == 0 and sendCalls == 3, 'Bag and compose changes only refresh the send surface')
    native:OnEvent('MAIL_INBOX_UPDATE'); assert(inboxCalls == 1)
    native.RefreshInbox, native.RefreshSend = inboxRefresh, sendRefresh
end
print('PASS: attachment tiles/textures remain mounted; scan rechecks retain appearance but block collection; new groups/errors/stale states reset gray; removed/hidden groups unmount; send/bag events skip inbox redraw')

do
    local savedRecords, savedInbox = Addon.db.byCharacter, Addon.Copy(Addon.db.settings.inbox)
    local savedState, savedMails, savedGroups = Addon.Items.GetState, Addon.ViewModel.GetMails, Addon.ViewModel.GetGroupsFromEntries
    local savedMode, savedOptions, savedView = panel.mode, Addon.Copy(panel.options), panel.attachmentView.value
    local old, newest = Addon.Copy(mail), Addon.Copy(mail)
    old.inboxIndex, old.subject, old.expiresAtEstimate = 2, 'Old mail', 10000
    newest.inboxIndex, newest.subject, newest.expiresAtEstimate = 1, 'New mail', 20000
    old.state, newest.state, old.cod, newest.cod = 'observed', 'observed', 0, 0
    old.attachments, newest.attachments = { first }, { first, Addon.Copy(first) }
    newest.attachments[2].attachmentIndex = 2
    old.money, newest.money = 20, 30
    Addon.db.byCharacter = { [current.id] = { visibleKeys = { 'old', 'new' }, records = { old = old, new = newest } } }
    Addon.Items.GetState = function() return { status = 'known', currentCount = 2, totalCount = 2 } end
    Addon.ViewModel.GetMails, Addon.ViewModel.GetGroupsFromEntries = realView.GetMails, realView.GetGroupsFromEntries
    panel.mode, panel.options.search, panel.options.sort, panel.options.kind = 'items', '', 'expiry', 'all'
    native:RememberInboxSort()
    queue.state, queue.pending, panel.keepTilesDuringQueue = 'idle', nil, nil
    native:RefreshInbox()
    assert(panel.attachmentView:IsShown() and panel.filter.points[1][2] == panel.attachmentView)
    assert(#panel.tiles[1].mailGroup.sources + #panel.tiles[2].mailGroup.sources == 5)
    assert(not panel.tiles[3] or not panel.tiles[3]:IsShown())
    assert(panel.attachmentView.label:GetText() == "|cff20e070Group|r/Split")
    Click(panel.attachmentView)
    assert(panel.attachmentView.value == 'separate' and Addon.db.settings.inbox.attachmentView == 'separate')
    assert(panel.attachmentView.label:GetText() == "Group/|cff20e070Split|r")
    assert(panel.tiles[1].mailGroup.money and panel.tiles[1].mailGroup.quantity == 30)
    assert(panel.tiles[2].mailGroup.sources[1].entry.key == 'new' and panel.tiles[2].mailGroup.item.attachmentIndex == 1)
    assert(panel.tiles[3].mailGroup.sources[1].entry.key == 'new' and panel.tiles[3].mailGroup.item.attachmentIndex == 2)
    assert(panel.tiles[4].mailGroup.money and panel.tiles[4].mailGroup.quantity == 20)
    assert(panel.tiles[5].mailGroup.sources[1].entry.key == 'old' and #panel.tiles[5].mailGroup.sources == 1)
    local prepare = queue.Prepare
    queue.Prepare = function(_, selection) assert(next(selection) == 'old:1' and next(selection, 'old:1') == nil) end
    Click(panel.tiles[5])
    queue.Prepare = prepare
    panel.keepTilesDuringQueue = true
    native:OnCollected('old:1', { characterID = current.id, mailKey = 'old', signature = old.signature, slot = 1, item = first })
    assert(panel.tiles[2]:IsShown() and not panel.tiles[5]:IsShown(), 'Identical mail signatures must not remove a different source tile')
    panel.keepTilesDuringQueue = nil
    panel.options.search = 'old mail'; native:RefreshInbox()
    assert(panel.tiles[1].mailGroup.sources[1].entry.key == 'old' and not panel.tiles[3]:IsShown())
    native:ApplyInboxPreferences()
    assert(panel.attachmentView.value == 'separate' and not panel.attachmentView:IsShown() and panel.filter.points[1][2] == panel.close)
    panel.mode = 'items'; native:RefreshInbox()
    Click(panel.attachmentView)
    assert(Addon.db.settings.inbox.attachmentView == 'grouped' and panel.options.sort == 'expiry')
    -- Real pooled tile, grouping/search, Core bus and recipe renderer, without OnEnter.
    local target = arg[1] or 'Mists'
    local id = target == 'Forever' and 16112 or 66117
    dofile('YiboCore/Runtime/Events.lua')
    function YiboCore:HasCapability(name, version) return name == 'events' and version == 1 end
    function methods:GetFont() return 'test-font' end
    function methods:SetAtlas(atlas) self.atlas = atlas end
    function hooksecurefunc() end
    YiboCrafting = { NAME = 'YiboCrafting', Store = { db = { settings = {} } } }
    dofile('YiboCrafting/' .. target .. '/RecipeCatalog.lua')
    if target == 'Mists' then dofile('YiboCrafting/Mists/TeachingItems.lua') end
    dofile('YiboCrafting/Common/MerchantRecipes.lua')
    dofile('YiboCrafting/Common/MerchantRecipeDisplay.lua')
    local craft = YiboCrafting
    craft.MerchantRecipes:Configure(craft.RecipeCatalog.professions or craft.RecipeCatalog, function(row, spell)
        return row.teachingItemID and { row.teachingItemID } or row.teachingItems
            or (craft.MistsTeachingItems and craft.MistsTeachingItems[spell])
    end, function() return 'learned' end)
    local recipe = assert(craft.MerchantRecipes:Find(id))
    YiboCore.Characters.GetCurrentID = function() return current.id end
    YiboCore.DataDomains = { Get = function() return { state = 'known', data = {
        professions = { { id = recipe.professionID } } } } end }
    local display = craft.MerchantRecipeDisplay
    local late = arg[2] == 'late'
    if not late then display:Install() end
    local loaded, callbacks = false, {}
    GetItemInfo = function() if loaded then return 'Recipe', nil, 4 end end
    C_Item.RequestLoadItemDataByID = function(request) assert(request == id) end
    C_Timer.After = function(_, callback) callbacks[#callbacks + 1] = callback end
    old.money, newest.money = 0, 0
    first.itemID, newest.attachments[2].itemID = id, id
    panel.options.search = ''
    native:RefreshInbox()
    local tile = panel.tiles[1]
    if late then display:Install() end
    local mark = assert(tile.children[1], 'missing attachment recipe badge: ' .. target)
    assert(mark:IsShown() and mark.icon.atlas == 'common-icon-checkmark' and tile.count.text == '6')
    local settings = Frame()
    display.CreateSettingsPanel(settings, { createButton = Frame, bindTooltip = function() end })
    for _, corner in ipairs({'TOPLEFT', 'BOTTOMLEFT', 'BOTTOMRIGHT', 'TOPRIGHT'}) do
        Click(settings.craftingCorner)
        assert(mark.points[1][1] == corner and tile.count.points[1][1] ~= corner)
    end
    Click(panel.attachmentView)
    local third = assert(panel.tiles[3].children[1])
    assert(third:IsShown() and tile.count.text == '2')
    panel.scroll:SetVerticalScroll(40)
    panel.options.search = 'old mail'; native:RefreshInbox()
    assert(mark:IsShown() and not third.shown)
    for _ = 1, 3 do Click(settings.craftingCorner) end
    assert(tile.count.points[1][1] == 'BOTTOMLEFT')
    first.itemID = 6451; native:RefreshInbox()
    assert(not mark.shown and tile.count.points[1][1] == 'BOTTOMRIGHT')
    assert(native.pendingItemInfo[id])
    loaded = true
    native:OnEvent('GET_ITEM_INFO_RECEIVED', id, true)
    for _, callback in ipairs(callbacks) do callback() end
    assert(not mark.shown and tile.mailGroup.item.itemID == 6451)
    first.itemID = nil; native:RefreshInbox(); assert(not mark.shown)
    first.itemLink = 'item:' .. id; native:RefreshInbox(); assert(mark:IsShown())
    first.itemLink, first.currencyID = nil, id; native:RefreshInbox(); assert(not mark.shown)
    first.currencyID, first.itemID = nil, id; native:RefreshInbox(); assert(mark:IsShown())
    old.money = 20; native:RefreshInbox(); assert(tile.mailGroup.money and not mark.shown)
    old.money = 0; native:RefreshInbox(); assert(mark:IsShown())
    Click(panel.attachmentView)
    panel.keepTilesDuringQueue = true
    native:OnCollected('old:1', { characterID = current.id, mailKey = 'old', slot = 1, item = first })
    assert(tile.count.text == '0' and not mark.shown)
    panel.keepTilesDuringQueue = nil
    panel.options.search = ''; native:RefreshInbox(); assert(mark:IsShown())
    panel.mode = 'mail'; native:RefreshInbox(); assert(not mark.shown)
    first.itemID = nil
    print('PASS: attachment recipe badges', target, late and 'late' or 'first paint')
    Addon.db.byCharacter, Addon.db.settings.inbox = savedRecords, savedInbox
    Addon.Items.GetState, Addon.ViewModel.GetMails, Addon.ViewModel.GetGroupsFromEntries = savedState, savedMails, savedGroups
    panel.mode, panel.options = savedMode, savedOptions
    panel.attachmentView:SetValue(savedView)
    native:RefreshInbox()
end
print('PASS: attachment view toolbar, native mail and slot order, separate gold amounts, exact collection, search, and persisted mode')
