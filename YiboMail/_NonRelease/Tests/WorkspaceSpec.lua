-- Lua 5.1: actual workspace/models/theme, simulated WoW frames and snapshots.
local methods = {}
function wipe(value) for key in pairs(value) do value[key] = nil end; return value end
function methods:SetClampedToScreen() end
function methods:GetStringHeight()
    return math.max(1, math.ceil(self:GetStringWidth() / math.max(1, self:GetWidth()))) * (self.fontSize or 16)
end
local function Frame(parent)
    local frame = setmetatable({ parent = parent, children = {}, shown = true, enabled = true,
        scripts = {}, hooks = {}, points = {}, level = parent and parent.level + 1 or 1 }, { __index = methods })
    if parent then parent.children[#parent.children + 1] = frame end
    return frame
end
for _, name in ipairs({ "SetJustifyV", "SetWordWrap", "SetVertexColor", "SetTextInsets", "SetBackdrop", "EnableMouse", "SetJustifyH",
    "SetAutoFocus", "SetMaxLetters", "SetNumeric", "SetAlpha", "SetClipsChildren", "EnableMouseWheel", "SetOrientation", "SetValueStep", "SetObeyStepOnDrag", "RegisterForClicks", "SetTexture", "SetDesaturated", "SetOwner", "SetHyperlink", "AddLine",
    "Raise", "ClearFocus", "SetColorTexture", "SetToplevel", "SetBackdropColor", "SetBackdropBorderColor", "SetTexCoord", "SetHighlightTexture" }) do methods[name] = function() end end
function methods:SetAllPoints(target) self.allPoints = target or self.parent end
function methods:SetFont(_, size) self.fontSize = size end
function methods:GetStringWidth() return #(self.text or ""):gsub("[\128-\191]", "") * (self.fontSize or 16) * 0.75 end
function methods:GetChildren() return unpack(self.children) end
-- This mock models font strings/textures in children rather than a separate region list.
function methods:GetRegions() return end
function methods:GetParent() return self.parent end
function methods:GetFrameLevel() return self.level end
function methods:SetFrameLevel(v) self.level = v end
function methods:GetFrameStrata() return self.strata or "MEDIUM" end
function methods:SetFrameStrata(v) self.strata = v end
function methods:SetPoint(...) self.points[#self.points + 1] = { ... } end
function methods:ClearAllPoints() self.points = {}; self.allPoints = nil end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetWidth(w) self.width = w end
function methods:SetHeight(h) self.height = h end
function methods:GetWidth() return self.allPoints and self.allPoints:GetWidth() or self.width or (self.parent and self.parent:GetWidth()) or 1000 end
function methods:GetHeight() return self.allPoints and self.allPoints:GetHeight() or self.height or (self.parent and self.parent:GetHeight()) or 620 end
function methods:SetTextColor(...) self.textColor = { ... } end
function methods:Fire(event, ...)
    if self.scripts[event] then self.scripts[event](self, ...) end
    for _, hook in ipairs(self.hooks[event] or {}) do hook(self, ...) end
end
function methods:SetText(v)
    self.textWrites = (self.textWrites or 0) + 1
    self.text, self.cursor, self.composing = tostring(v or ""), #tostring(v or ""), false
    self:Fire("OnTextChanged", false)
end
function methods:InputText(v)
    self.text, self.cursor = tostring(v or ""), #tostring(v or "")
    self:Fire("OnTextChanged", true)
end
function methods:IsInIMEComposition() return self.composing == true end
function methods:GetText() return self.text or "" end
function methods:SetFocus() self.focused = true; self:Fire("OnEditFocusGained") end
function methods:ClearFocus() self.focused, self.composing = false, false end
function methods:ClearLines() self.lines = {} end
function methods:NumLines() return #(self.lines or {}) end
function methods:SetHyperlink(link) self.link = link; self.lines = { { text = "Native item: " .. link } } end
function methods:AddLine(text, red, green, blue, wrap)
    self.lines = self.lines or {}; self.lines[#self.lines + 1] = { text = text, color = { red, green, blue }, wrap = wrap }
end
function methods:AddDoubleLine(label, value)
    self.lines = self.lines or {}; self.lines[#self.lines + 1] = { label = label, value = value }
end
function methods:SetScript(k, v) self.scripts[k] = v end
function methods:GetScript(k) return self.scripts[k] end
function methods:HookScript(k, v) self.hooks[k] = self.hooks[k] or {}; table.insert(self.hooks[k], v) end
function methods:CreateFontString() return Frame(self) end
function methods:CreateTexture() return Frame(self) end
function methods:CreateLine() return Frame(self) end
function methods:SetStartPoint() end
function methods:SetEndPoint() end
function methods:SetThickness() end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function methods:Show() local was = self.shown; self.shown = true; if not was then self:Fire("OnShow") end end
function methods:Hide() local was = self.shown; self.shown = false; if was then self:Fire("OnHide") end end
function methods:SetEnabled(v) self.enabled = v end
function methods:IsEnabled() return self.enabled end
function methods:SetScrollChild(v) self.child = v end
function methods:GetVerticalScroll() return self.offset or 0 end
function methods:GetVerticalScrollRange() return math.max(0, (self.child and self.child:GetHeight() or 0) - self:GetHeight()) end
function methods:SetMinMaxValues(low, high) self.min, self.max = low, high end
function methods:SetValue(v) if self.value ~= v then self.value = v; self:Fire("OnValueChanged", v) end end
function methods:SetThumbTexture(v) self.thumb = v end
function methods:GetThumbTexture() return self.thumb end
function methods:GetNumPoints() return #self.points end
function methods:GetPoint(index) return unpack(self.points[index]) end
function methods:SetContentHeight(v) self.contentHeight = v end
function methods:SetVerticalScroll(v) if self.offset ~= v then self.offset = v; self:Fire("OnVerticalScroll", v) end end
function methods:SetChecked(v) self.checked = not not v end
function methods:GetChecked() return self.checked end
function methods:GetBottom() return 500 end
function CreateFrame(_, _, parent) return Frame(parent) end
UIParent, GameTooltip = Frame(), Frame()
date = os.date
local now = 20000000
function GetServerTime() return now end
local nativeCalls = 0
for _, fn in ipairs({ "TakeInboxItem", "TakeInboxMoney", "ReturnInboxItem", "DeleteInboxItem", "SendMail", "GetInboxText" }) do
    _G[fn] = function() nativeCalls = nativeCalls + 1; error("Workspace must only browse cached facts") end
end
YiboCore = {}; dofile("YiboCore/_NonRelease/Tests/LoadLocale.lua"); dofile("YiboCore/UI/Theme.lua")
YiboCore.Capabilities = { Register = function() end }
YiboCore.ItemResolver = {GetInfo=function(_, id) return {itemID=id, name="Item", state="ready"} end}
STANDARD_TEXT_FONT = "font"
dofile("YiboCore/UI/Input.lua")
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, DRUID = { r = 1, g = 0.49, b = 0.04 } }
dofile("YiboMail/Namespace.lua")
dofile("YiboMail/Locales/zh.lua"); dofile("YiboMail/Locales/en.lua")
local Addon = YiboMail; Addon.Core = YiboCore
if ... == "Forever" then Addon.Target = { id = "Forever" } end
local a = { id = "A", name = "Alpha", realm = "One", class = "MAGE" }
local b = { id = "B", name = "Beta", realm = "Two", class = "DRUID" }
local c = { id = "C", name = "SendOnly", realm = "One" }
local hidden = { id = "Hidden", name = "Hidden", realm = "Three" }
local chars = { a, b, c }
YiboCore.Characters = {
    GetCurrent = function() return a end,
    GetDisplayName = function(_, character) return character.name end,
    GetAllCached = function() return chars end,
    GetAll = function(self) return self:GetAllCached() end,
}
YiboCore.Database = { GetDB = function() return nil end }
local characterAPI = YiboCore.Characters
dofile("YiboCore/Data/Characters.lua")
characterAPI.FormatName = YiboCore.Characters.FormatName; YiboCore.Characters = characterAPI
local definition
YiboCore.Events = { Register = function() end }
dofile("YiboCore/Util/CharacterOrder.lua")
dofile("YiboCore/UI/AccountView.lua")
YiboCore.AccountView.NotifyPageChanged = function() end
YiboCore.AccountView.RegisterPage = function(_, _, page) definition = page; return true end
YiboCore.Entry = { RegisterBusinessEntry = function() return true end }
for _, file in ipairs({ "Store", "Recipients", "Common/RecipientRuntime", "ViewModel", "WorkspaceState", "MailUI", "CacheModel", "HistoryModel", "AccountPage", "Common/AccountSettings", "CacheUI" }) do dofile("YiboMail/" .. file .. ".lua") end
Addon.Items = {
    Events = { Emit = function() end },
    GetState = function(_, id) return { status = id == "B" and "stale" or "known" } end,
}
Addon:InitializeDatabase(); Addon.AccountPage:Register()
local function Item(id, quantity, variant, name)
    return { itemID = id, quantity = quantity, variantKey = variant or tostring(id), name = name or ("Item" .. id), attachmentIndex = 1 }
end
local function Mail(subject, items, expiry, cod, money)
    return { subject = subject, sender = "Sender", signature = subject, inboxIndex = 1, attachments = items or {},
        expiresAtEstimate = expiry, cod = cod or 0, money = money or 0, observedAt = now, state = "observed" }
end
local function Snapshot(character, mails, partial)
    local snapshot = { records = {}, visibleKeys = {}, history = {}, coverage = { status = partial and "partial" or "known",
        observedAt = now, currentCount = #mails, totalCount = partial and #mails + 3 or #mails, unscannedCount = partial and 3 or 0 } }
    for index, mail in ipairs(mails) do local key = character.id .. index; mail.mailKey, mail.inboxIndex = key, index; snapshot.records[key] = mail; snapshot.visibleKeys[index] = key end
    Addon.db.byCharacter[character.id] = snapshot; return snapshot
end
local sA = Snapshot(a, { Mail("Alpha mail", { Item(100, 2, "v1", "Ore"), Item(100, 3, "v2", "Ore") }, now + 86400, 0, 50000), Mail("Long | subject", {}, 0) })
local sB = Snapshot(b, { Mail("Beta mail", { Item(100, 4, "v1", "Ore"), Item(100, 5, "v1", "Ore") }, now + 259200, 25000, 90000), Mail("Expired", {}, now - 1) }, true)
Snapshot(hidden, { Mail("Ore hidden", { Item(100, 99, "v1", "Ore") }, now + 1) })
Addon:AddHistory(c.id, { state = "in-transit", recipient = "Friend-One", subject = "send", observedAt = now, attachments = { Item(900, 1) }, copper = 100, cod = true })
Addon:AddHistory(a.id, { state = "collected-archived", mail = sA.records.A1, item = Item(100, 1, "v1", "Ore"), money = 0, observedAt = now - 5 })
Addon:AddHistory(a.id, { state = "collected-archived", mail = sA.records.A1, money = 200, observedAt = now - 4 })
Addon:AddHistory(a.id, { state = "unverified", mail = sA.records.A1, observedAt = now - 31 * 86400 })
Addon:AddHistory(a.id, { state = "discovered", mail = sA.records.A1, observedAt = now - 91 * 86400 })
local shownFields = {}
local context = { characters = chars, preview = false, GetFieldVisible = function(_, id)
    if shownFields[id] ~= nil then return shownFields[id] end
    return id ~= "backlog"
end }
local eligible = definition.GetEligibleCharacters(chars, context); assert(#eligible == 3)
local metrics = definition.GetSurfaceMetrics(context)
assert(metrics.minContentWidth <= 470 and metrics.naturalContentWidth >= 1154)
assert(#definition.GetEligibleCharacters(chars, { preview = true }) == 2)
assert(#Addon.CacheModel:Characters(context) == 2)
local result = Addon.CacheModel:GetMails(context, { character = "A", search = " ore ", sort = "expiry" })
assert(#result == 2 and result[1].character.id == "A" and result[2].character.id == "B")
assert(#Addon.CacheModel:GetMails({ characters = { a } }, { search = "Ore" }) == 1)
assert(#Addon.CacheModel:GetMails(context, { search = "900" }) == 0, "Send-only history must not become mailbox content")
local groups = Addon.CacheModel:GetGroups(result, "expiry", "Ore")
assert(#groups == 2 and groups[1].normalQuantity == 2 and groups[1].codQuantity == 9 and groups[1].mailCount == 2 and #groups[1].sources == 3)
local totals = Addon.CacheModel:Totals(result); assert(totals.money == 50000 and totals.cod == 1 and totals.attachmentMails == 2)
local risk = Addon.CacheModel
assert(risk:Risk(Mail("", {}, now)) == "expired")
assert(risk:Risk(Mail("", {}, now + 86400)) == "urgent")
assert(risk:Risk(Mail("", {}, now + 86401)) == "soon")
assert(risk:Risk(Mail("", {}, now + 259200)) == "soon")
assert(risk:Risk(Mail("", {}, 0)) == "unknown" and risk:Risk(Mail("", {})) == "unknown")
assert(#risk:GetMails(context, { risk = "threeDays" }) == 2)
sA.records.A2.wasReturned = true
assert(#risk:GetMails(context, { kind = "returned" }) == 1 and risk:MailDetail({ mail = sA.records.A2 }):find("退回邮件", 1, true))
assert(Addon.ViewModel:Expiry(Mail("", {}, 0)) == "期限未知")
local history = Addon.HistoryModel:Query(context, { days = 90 })
assert(#history == 3 and history[1].character.id == "C" and history[1].result == "已发送 · 在途")
-- Expected wording comes from the locale resource (UI.TEXT_0356), not a frozen copy of the text.
assert(Addon.HistoryModel:Content(history[1]):find(Addon:T("UI.TEXT_0356"), 1, true), "whole-mail COD history uses the localized COD label")
local actual = Addon.HistoryModel:Query(context, { kind = "collected", search = "100" })
assert(#actual == 1 and actual[1].items[1].quantity == 1, "Actual collection must not repeat the original whole mail")
assert(#Addon.HistoryModel:Query(context, { kind = "collected", search = "900" }) == 0)
assert(#Addon.HistoryModel:Query(context, { character = "C", kind = "send" }) == 1)
assert(#Addon.HistoryModel:Query(context, { days = 7, result = "in-transit" }) == 1)
local state = Addon.WorkspaceState:Get(); local inbox = state.inbox
Addon.WorkspaceState:ValidateCharacters({ a, b }); assert(inbox.character == "A")
inbox.scroll, inbox.anchor = 46, "A2"; Addon.WorkspaceState:Search("Ore"); assert(inbox.scroll == 0)
Addon.WorkspaceState:SelectCharacter("B", { a, b }, result, 1); assert(inbox.anchor == result[2].id and inbox.character == "A")
Addon.WorkspaceState:Search(""); assert(inbox.scroll == 46 and inbox.anchor == "A2" and inbox.character == "A")
inbox.search, inbox.scroll, inbox.anchor = "", 0, nil
local host = Frame(UIParent); host:SetSize(1000, 620)
Addon.AccountPage:Create(host); Addon.AccountPage:Refresh(host, context)
local root = host.mailWorkspace
if ... == "Forever" then
    for _, row in ipairs(root.ownerRows) do
        assert(row.icon.points[1][2] == 8 and row.name.points[1][2] == row.risk.points[1][2])
        assert(row.meta.points[1][2] + row.meta:GetWidth() == row:GetWidth() - 8)
        assert(row.risk.points[1][2] + row.risk:GetWidth() + 4 <= row.meta.points[1][2])
    end
    assert(root.ownerRows[2].characterMarker:IsShown() and not root.ownerRows[1].characterMarker:IsShown())
    assert(root.sort.points[1][2] == root.risk.points[1][2] + root.risk:GetWidth() + 8)
end
local function Click(control) assert(control:IsShown() and control:IsEnabled()); control:Fire("OnClick") end
assert(root.search.placeholder and root.search.SetValue, "Search must use Core's input control")
assert(not root.clear:IsEnabled() and root.clear.state == "disabled", "Default inbox has no conditions to clear")
assert(root.tabs.activeGap:IsShown() and root.tabs.activeGap.points[1][2] == root.tabs.buttons.inbox)
assert(root.ownerRows[2]:GetHeight() == 40 and root.ownerRows[2].name.points[1][3] > root.ownerRows[2].meta.points[1][3])
assert(root.owners:IsShown() and not root.heading:IsShown() and root.note:IsShown()
    and root.note.points[1][3] == root.owners.points[1][3], "Wide inbox starts with scan status beside the roster")
host:SetSize(850, 620); Addon.AccountPage:Refresh(host, context)
assert(root.ownerPicker:IsShown() and root.ownerPicker.value == a.id and not root.heading:IsShown() and root.note:IsShown()
    and root.note.points[1][3] == root.ownerPicker.points[1][3] - root.ownerPicker:GetHeight() - YiboCore.UITheme.Space.xs,
    "Compact inbox shows the selected character once and puts scan status directly below")
host:SetSize(1000, 620); Addon.AccountPage:Refresh(host, context)
Click(root.tabs.buttons.history); assert(state.tab == "history" and root.total == 3)
assert(root.tabs.activeGap.points[1][2] == root.tabs.buttons.history)
local characterOption
for _, option in ipairs(root.historyCharacter.options) do if option.value == a.id then characterOption = option end end
assert(characterOption and characterOption.label:find("|cff", 1, true), "Character filters need class colors")
assert(root.rows[2].cells[2]:GetText():find("|cff", 1, true), "Historical character names need class colors")
-- Wubi d -> dy -> dyt is native composition text, not a search query.
root.search:SetFocus(); root.search.composing = true
local textWrites = root.search.textWrites or 0
for _, preedit in ipairs({ "d", "dy", "dyt" }) do
    root.search:InputText(preedit)
    root.refresh() -- Also cover a periodic/data refresh during composition.
    assert(root.search.composing and root.search:GetText() == preedit and root.search.focused)
    assert(state.history.search == "" and root.total == 3)
    assert((root.search.textWrites or 0) == textWrites, "Refreshing must not write back native composition text")
end
root.search:Fire("OnEnterPressed"); assert(root.search.focused and root.search.composing)
root.search:Fire("OnEscapePressed"); assert(root.search.focused and root.search.composing)
root.search:InputText("矿") -- Final text may arrive before the IME flag clears.
assert(state.history.search == "")
root.search.composing = false; root.search:Fire("OnUpdate", 0)
assert(state.history.search == "矿" and root.search:GetText() == "矿" and not root.search.imePending)
assert((root.search.textWrites or 0) == textWrites)
root.search.cursor = 0; root.refresh()
assert(root.search.cursor == 0 and (root.search.textWrites or 0) == textWrites, "Refresh must preserve the caret")
root.search:SetFocus(); root.search:InputText("Friend"); assert(state.history.search == "Friend" and root.total == 1)
assert(root.search.focused, "Filtering must retain keyboard focus in Core's input")
Click(root.tabs.buttons.inbox); assert(root.search:GetText() == "" and inbox.character == "A")
root.search:InputText("Ore"); assert(root.total == 2 and #root.ownerRows == 3)
assert(root.heading:IsShown() and root.heading:GetText():find(Addon:T("UI.TEXT_0128"), 1, true),
    "Global search keeps its distinct scope heading")
assert(root.clear:IsEnabled() and root.clear.state == "default", "Active inbox search enables clearing")
assert(root.ownerRows[2].current:IsShown() and not root.ownerRows[3].current:IsShown())
Click(root.ownerRows[3]); assert(inbox.character == "A" and root.total == 2 and inbox.search == "Ore")
Click(root.items); assert(root.total == 2)
assert(not root.tableHeader:IsShown() and root.tiles[1].count:GetText() == "11" and root.tiles[1]:GetWidth() == 42)
root.tiles[1]:Fire("OnEnter")
-- Source-line labels come from the locale resources the tooltip itself uses (UI.TEXT_0608 / UI.TEXT_0005).
local mailboxLabel = Addon:T("UI.TEXT_0608")
local senderLabel = (Addon:T("UI.TEXT_0005"):gsub("^[%s·]+", ""))
local sourceLines = {}
for _, line in ipairs(GameTooltip.lines) do
    if line.text and line.text:find(senderLabel, 1, true) then sourceLines[#sourceLines + 1] = line end
end
assert(GameTooltip.link == "item:100" and #sourceLines == 3)
assert(sourceLines[1].text:find(mailboxLabel, 1, true) and sourceLines[1].text:find("Alpha", 1, true) and sourceLines[1].text:find(senderLabel .. "Sender", 1, true))
assert(sourceLines[1].text:find("×2", 1, true) and sourceLines[2].text:find("×4", 1, true) and sourceLines[3].text:find("×5", 1, true))
for _, line in ipairs(sourceLines) do
    assert(line.wrap == false and not line.text:find("\n", 1, true), "Each source must occupy a single line")
end
local sameNameGroup = Addon.Copy(root.data[1])
for _, source in ipairs(sameNameGroup.sources) do source.entry.character.name = "Twin" end
local sameNameLines = Addon.CacheUI:AttachmentTooltip(sameNameGroup)
assert(sameNameLines[4]:find("One", 1, true) and sameNameLines[5]:find("Two", 1, true), "Sources retain each mailbox's realm even with identical display names")
root.tiles[2]:Fire("OnEnter")
local sourceCount = 0
for _, line in ipairs(GameTooltip.lines) do if line.text and line.text:find(senderLabel, 1, true) then sourceCount = sourceCount + 1 end end
assert(sourceCount == 1, "Pooled item tooltips must clear the previous item's sources")
Click(root.tiles[1]); assert(inbox.detail.type == "item")
Click(root.detailRows[2]); assert(inbox.detail.type == "mail" and inbox.detailReturn.type == "item")
Click(root.back); assert(inbox.detail.type == "item")
Click(root.back); assert(inbox.detail == nil)
Click(root.tabs.buttons.overview); assert(root.total == 2)
assert(root.overview.mailRows[1].cells[3]:GetText() == "2", "Overview counts attachment slots independently of stack quantity")
Click(root.overview.mailRows[2].links[1]); assert(state.tab == "inbox" and inbox.character == "B" and inbox.risk == "expired" and root.total == 1)
Click(root.back); assert(state.tab == "overview")
inbox = state.inbox -- Return restores an independent snapshot of the prior inbox state.
local previewContext = { characters = { a, b }, preview = true, GetFieldVisible = function(_, id) return Addon.db.settings.previewColumns[id] == true end }
local before = Addon.Copy(state)
Addon.AccountPage:Refresh(host, previewContext)
assert(root:IsShown() == false and host.mailPreview:IsShown())
assert(host.mailPreview.mailRows[2].cells[3]:GetText() == root.overview.mailRows[2].cells[3]:GetText())
assert(state.tab == before.tab and state.inbox.search == before.inbox.search)
Addon.AccountPage:Refresh(host, context)
host:Hide(); host:Show(); Addon.AccountPage:Refresh(host, context); assert(state.tab == "overview")
host:SetSize(640, 480); Addon.AccountPage:Refresh(host, context)
assert(root.overview.mailRows[1]:GetWidth() <= host:GetWidth() - 30)
Click(root.tabs.buttons.inbox)
assert(root.list:GetHeight() > 0 and not root.previous:IsShown() and not root.next:IsShown())
assert(root.ownerPicker:IsShown() and not root.owners:IsShown() and root.ownerPicker.value == inbox.character,
    "compact Mail uses a role dropdown bound to the same inbox selection")
-- 1.5.2: the switch is the Core character choice (adaptive-choice:2).
assert(root.ownerPicker.choiceKind == "character" and root.ownerPicker:GetMode() == "dropdown"
    and root.ownerPicker.dropdown:IsShown() and root.ownerPicker.dropdown.kind == "character",
    "compact Mail uses the Core character choice in dropdown mode")
assert(root.ownerRows[1].kind == "character" and root.historyCharacter.kind == "character"
    and root.source.kind == "secondary", "mail role selectors use their dedicated style")
local filterY = root.source.points[1][3]
assert(root.mail.points[1][3] == root.items.points[1][3]
    and math.abs(root.items.points[1][2] - root.mail.points[1][2] - root.mail:GetWidth()) < 0.01,
    "The segmented inbox switch wraps intact and its two segments touch")
Click(root.mail)
assert(root.list.points[1][3] == root.tableHeader.points[1][3] - root.tableHeader:GetHeight(),
    "Wrapped filters keep the table header flush with the first row")
for _, control in ipairs({ root.kind, root.risk, root.sort, root.mail, root.items }) do
    assert(control.points[1][3] <= filterY, "Whole filter controls wrap to additional rows")
    assert(control.points[1][2] + control:GetWidth() <= host:GetWidth() - 8)
end
local matchingID = root.data[1] and root.data[1].id
host:SetSize(1100, 620); Addon.AccountPage:Refresh(host, context)
assert(inbox.anchor == matchingID)
assert(not root.ownerPicker:IsShown() and root.owners:IsShown(), "wide Mail restores the role roster")
assert(root.ownerPicker:GetMode() == "list", "wide Mail puts the Core character choice in list mode")
Click(root.tabs.buttons.history); assert(root.search:GetText() == "Friend" and root.total == 1)
assert(nativeCalls == 0)
-- More than 20 roles are available through height-based overview and paged history filters.
local many = { a, b, c }
for index = 1, 23 do
    local character = { id = "Many" .. index, name = "角色" .. index, realm = "One" }
    Snapshot(character, { Mail("Many", { Item(100, 1, "v1", "Ore") }, now + 900000) }); Addon:AddHistory(character.id, { state = "in-transit", recipient = "Target", subject = "Many", observedAt = now })
    many[#many + 1] = character
end
local manyContext = { characters = many, preview = false, GetFieldVisible = context.GetFieldVisible }
Addon:AddHistory(a.id, { state = "in-transit", recipient = "角色5-One", subject = "Participant", observedAt = now })
Addon.AccountPage:Refresh(host, manyContext); root.search:InputText("")
assert(root.historyCharacter.menuPageSize == 8 and root.historyCharacter.menu:GetHeight() <= 300)
Click(root.historyCharacter); Click(root.historyCharacter.menu.next)
assert(root.historyCharacter.menu.buttons[1].option.value == "Many5")
Click(root.historyCharacter.menu.buttons[1]); assert(state.history.participant == "Many5" and root.total == 1)
local historyAnchor = state.history.anchor
root:Hide()
assert(root.data == nil and root.listLayout == nil and root.rows[1].recordID == nil,
    "Hiding Mail releases the history projection and row binding")
root:Show(); Addon.AccountPage:Refresh(host, manyContext)
assert(root.total == 1 and state.history.anchor == historyAnchor, "Reopening restores the selection and anchor")
Click(root.tabs.buttons.overview); assert(root.total == 25 and root.pageCount > 1)
assert(root.data == nil and root.listLayout == nil, "Overview does not retain the history projection")
Click(root.next); assert(state.overview.page == 2 and root.overview.mailRows[1].cells[1]:GetText() == "角色" .. (root.overview.capacity - 1))
-- Real Core scrollbars must follow hidden viewports and retain their offsets.
Click(root.tabs.buttons.inbox); root.search:InputText("Many"); Click(root.mail)
assert(root.list.ScrollBar:IsShown() and root.owners.ScrollBar:IsShown())
root.list:SetVerticalScroll(92)
local scrollAnchor = state.inbox.anchor
assert(root.rows[1].recordID == scrollAnchor and #root.rows < root.total, "Rows are recycled within a continuous list")
root.list:SetVerticalScroll(root.list.scrollRange)
local lastID = root.data[#root.data].id
local foundLast
for _, row in ipairs(root.rows) do if row:IsShown() and row.recordID == lastID then foundLast = true end end
assert(foundLast, "The final record must remain accessible through scrolling")
root.list:SetVerticalScroll(92)
Click(root.tabs.buttons.history)
assert(root.owners:IsShown(), "History keeps the role sidebar for owner selection")
Click(root.tabs.buttons.overview)
assert(not root.owners.ScrollBar:IsShown(), "Hidden role sidebar must hide its sibling scrollbar")
root.owners:UpdateScrollbar(); assert(not root.owners.ScrollBar:IsShown(), "Delayed updates must not resurrect the track")
Click(root.tabs.buttons.history)
state.history.days = 7; root.refresh()
assert(root.clear:IsEnabled(), "A changed history time filter enables clearing")
Click(root.clear)
assert(state.history.days == 30 and not root.clear:IsEnabled() and root.list.ScrollBar:IsShown())
local historyWidth = host:GetWidth()
host:SetWidth(360); root.refresh()
assert(root.panLeft == nil and root.panRight == nil and #root.listLayout.fields == 6)
assert(root.listContent:GetWidth() == root.list:GetWidth())
local fittedWidth = 0
for _, field in ipairs(root.listLayout.fields) do fittedWidth = fittedWidth + field.fittedWidth end
assert(math.abs(fittedWidth - root.list:GetWidth()) < 0.01)
host:SetWidth(historyWidth); root.refresh()
root.list:SetVerticalScroll(76); local historyAnchor = state.history.anchor
Click(root.tabs.buttons.overview)
assert(not root.list.ScrollBar:IsShown() and not root.owners.ScrollBar:IsShown())
Click(root.tabs.buttons.history); assert(root.list:GetVerticalScroll() == 76 and state.history.anchor == historyAnchor)
Click(root.tabs.buttons.inbox); assert(root.list:GetVerticalScroll() == 92 and state.inbox.anchor == scrollAnchor)
Click(root.tabs.buttons.inbox); root.search:InputText("Ore"); Click(root.items); Click(root.tiles[1])
root.detail:Fire("OnVerticalScroll", 48)
Click(root.tabs.buttons.history); Click(root.tabs.buttons.inbox)
assert(state.inbox.detail.type == "item" and root.detail.offset == 48)
Click(root.detailRows[2]); Click(root.back); assert(root.detail.offset == 48, "Source return must restore detail reading position")
Addon.AccountPage:Refresh(host, context)
state.history.search, state.history.character = "Friend", nil
-- Unverified scan projections stay separate from current holdings and actual operations.
local missing = Mail("Missing", { Item(777, 8) }, now + 1000)
missing.state, missing.stateEnteredAt = "unverified", now - 10
sB.records.missing = missing
local backlog = Addon.HistoryModel:Query(context, { result = "unverified", search = "777" })
assert(#backlog == 0, "Unverified legacy projections are not confirmed history events")
assert(#Addon.CacheModel:GetMails(context, { search = "777" }) == 0)
assert(#Addon.CacheModel:GetMails(context, { search = "777", scope = "unverified" }) == 0,
    "Legacy scope must not turn a missing mail into active inbox content")
-- Settings controls are pooled; decreasing retention requires the player's in-game confirmation.
local settingsHost = Frame(UIParent); settingsHost:SetWidth(600)
local helpers = { createSection = function(parent) return Frame(parent) end,
    createCheckbox = function(parent, label) return YiboCore.UITheme:CreateCheckbox(parent, label) end }
definition.settings.CreateSettingsPanel(settingsHost, helpers)
local children = #settingsHost.children
definition.settings.CreateSettingsPanel(settingsHost, helpers); assert(#settingsHost.children == children)
local business = settingsHost.mailBusinessSettings
business.groups.contacts:GetScript("OnClick")(business.groups.contacts)
assert(Addon.db.settings.recipientGroups.contacts == false)
business.shortcutRows.onValueChanged(2); business.shortcutColumns.onValueChanged(4)
assert(business.gridCount:GetText() == "当前显示：8 格")
assert(business.previewSlots[8]:IsShown() and not business.previewSlots[9]:IsShown())
settingsHost:SetWidth(400); definition.settings.CreateSettingsPanel(settingsHost, helpers)
assert(business:GetHeight() >= business.previewY + 2 * 26)
settingsHost:SetWidth(1000); definition.settings.CreateSettingsPanel(settingsHost, helpers)
assert(business.previewX > 12, "wide settings use two columns")
local goldNote = business.goldConfirmationNote
assert(goldNote and goldNote:IsShown(), "gold confirmation explanation stays visible")
local notePoint = goldNote.points[1]
local noteY = notePoint[#notePoint]
assert(business:GetHeight() >= -noteY + goldNote:GetHeight(), "section contains the final setting explanation")
business.shortcutRows.onValueChanged(12); business.shortcutColumns.onValueChanged(6)
assert(business.gridCount:GetText() == "当前显示：72 格" and business.previewSlots[72]:IsShown())
local previewBottom = business.previewY + 11 * 17 + business.previewSlots[72]:GetHeight()
assert(previewBottom < business:GetHeight())
StaticPopupDialogs = {}; local popupData
StaticPopup_Show = function(id, _, _, data) assert(id == "YIBOMAIL_RETENTION"); popupData = data; return {} end
local retention = settingsHost.mailCacheSettings.historyDays
retention.onValueChanged(30); assert(Addon.db.settings.historyDays == 90 and retention.value == 90 and popupData)
StaticPopupDialogs.YIBOMAIL_RETENTION.OnAccept({}, popupData); assert(Addon.db.settings.historyDays == 30 and retention.value == 30)
retention.onValueChanged(90); assert(Addon.db.settings.historyDays == 90)
assert(Addon.AccountPage:SetRetention("historyDays", -1) == false)
-- A read-only target shares cache settings without requiring send modules.
local sendFeature, sourceDefinitions, ruleSettings = Addon.FEATURES.send, Addon.RECIPIENT_SOURCES, Addon.SendRulesSettings
Addon.FEATURES.send, Addon.RECIPIENT_SOURCES = false, nil
Addon.SendRulesSettings = {Host=function() error("Read-only settings must not host send rules") end}
local readOnlyHost = Frame(UIParent); readOnlyHost:SetWidth(600)
assert(definition.settings.CreateSettingsPanel(readOnlyHost, helpers)==156)
assert(not readOnlyHost.mailBusinessSettings and readOnlyHost.mailCacheSettings:IsShown())
assert(readOnlyHost.mailCacheSettings.points[1][5]==0, "Cache settings start at the content origin")
definition.settings.CreateSettingsPanel(settingsHost, helpers)
assert(not business:IsShown(), "A reused settings host must hide unavailable business controls")
Addon.FEATURES.send, Addon.RECIPIENT_SOURCES, Addon.SendRulesSettings = sendFeature, sourceDefinitions, ruleSettings
definition.settings.CreateSettingsPanel(settingsHost, helpers)
assert(business:IsShown() and Addon.db.settings.historyDays==90, "Feature composition preserves existing settings")
-- Verify grouped Core field controls address the displayed option, not index in another group.
local selections = { x = true, y = false }
local multi = YiboCore.UITheme:CreateMultiSelectDropdown(host, 180, {
    { title = "X", group = "Inbox", isSelected = function() return selections.x end, setSelected = function(v) selections.x = v end },
    { title = "Y", group = "History", isSelected = function() return selections.y end, setSelected = function(v) selections.y = v end },
})
multi.groupSelector.onValueChanged("History"); multi.menu:Show(); Click(multi.menu.checks[1])
assert(selections.y and selections.x and multi.label:GetText() == "字段 2/2")
-- Reloading state module models /reload: no persisted search or active tab.
local historyFields = {}
for _, field in ipairs(Addon.AccountPage.Fields) do
    if field.group == '历史记录' then
        assert(field.key ~= 'event')
        historyFields[#historyFields + 1] = field
        if field.key == 'result' then assert(field.title == '事件/结果') end
    end
end
assert(#historyFields == 6)
local shortHistory = { character = a, time = now, counterpart = 'Target', subject = 'Short', event = '首次发现', result = '首次发现', state = 'discovered', record = {}, items = { Item(100, 2) }, money = 0 }
local longHistory = Addon.Copy(shortHistory)
longHistory.subject = string.rep('较长的多行主题', 12)
longHistory.items = { Item(100, 2), Item(101, 3), Item(102, 4), Item(103, 5) }
local historyRoot = Frame(host)
local offsets, heights, total, fittedWidth = Addon.CacheUI:HistoryLayout(historyRoot, historyFields, 1000, { shortHistory, longHistory })
assert(heights[2] > heights[1] and heights[1] == 38 and offsets[2] == heights[1] and total == heights[1] + heights[2] and fittedWidth == 1000)
for _, width in ipairs({ 320, 1000, 1200, 1800 }) do
    local columns = Addon.Copy(historyFields)
    Addon.CacheUI:HistoryLayout(historyRoot, columns, width, { shortHistory, longHistory })
    local totalWidth = 0
    for _, field in ipairs(columns) do
        totalWidth = totalWidth + field.fittedWidth
        if field.key == 'subject' then assert(field.fittedWidth <= 240) end
        if field.key == 'content' and width == 1800 then assert(field.fittedWidth > 280) end
    end
    assert(#columns == 6 and math.abs(totalWidth - width) < 0.01)
end
local cappedOnly = { Addon.Copy(historyFields[4]), Addon.Copy(historyFields[5]) }
Addon.CacheUI:HistoryLayout(historyRoot, cappedOnly, 1800, { longHistory })
assert(cappedOnly[1].fittedWidth <= 240 and cappedOnly[1].fittedWidth + cappedOnly[2].fittedWidth == 1800,
    "A sparse history table fills the viewport with its content column")
local inboxFields, stackMail = {}, { mail = { attachments = {} } }
for _, field in ipairs(Addon.AccountPage.Fields) do
    if field.groupID == "inbox" and field.key ~= "character" then inboxFields[#inboxFields + 1] = field end
end
for index = 1, 12 do stackMail.mail.attachments[index] = Item(100, 20) end
local function MeasureInbox(width)
    local fitted = Addon.CacheUI:FitInboxColumns(inboxFields, width, width)
    local used = 0
    for _, field in ipairs(fitted) do used = used + field.fittedWidth end
    assert(#fitted == #inboxFields and math.abs(used - width) < 0.01, "Inbox columns fill the viewport")
    local _, heights = Addon.CacheUI:RecordHeights(fitted, { stackMail }, false)
    return heights[1]
end
assert(MeasureInbox(960) < MeasureInbox(650), "A wider attachment column reduces the height of a 12-stack mail")
local recordIndex, recordTop = Addon.CacheUI:ListIndex({ offsets = offsets, heights = heights }, offsets[2] + 10)
assert(recordIndex == 2 and recordTop == offsets[2])
local historyValues = Addon.CacheUI:HistoryValues(shortHistory)
assert(not historyValues.character:find(a.realm, 1, true) and historyValues.result == '首次发现')
local compactHistoryFields = Addon.Copy(historyFields)
Addon.CacheUI:HistoryLayout(historyRoot, compactHistoryFields, 390, { shortHistory, longHistory }, { a, b })
local fittedOwner
for _, field in ipairs(compactHistoryFields) do if field.key == "character" then fittedOwner = field.fittedWidth end end
local otherRealmHistory = Addon.Copy(shortHistory)
otherRealmHistory.character = b
local ownerWidth = YiboCore.UITheme:MeasureText(YiboCore.UITheme.Font.body, Addon.CacheUI:HistoryValues(otherRealmHistory).character) + 12
assert(fittedOwner >= math.min(math.floor(390 * 0.42), ownerWidth))
shortHistory.character = b
assert(Addon.CacheUI:HistoryValues(shortHistory).character:find(b.realm, 1, true))
local historyRow = Frame(historyRoot)
Addon.CacheUI:TableRow(historyRoot, historyRow, historyFields, historyValues, 1000, heights[1] - 2)
historyRow.itemButtons[1]:Fire('OnEnter'); assert(GameTooltip.link == 'item:100')
shortHistory.items, shortHistory.money = {}, 120000
historyValues = Addon.CacheUI:HistoryValues(shortHistory)
assert(historyValues.icon == nil and historyValues.content:find('金币', 1, true) and not historyValues.content:find('\n', 1, true))
Addon.CacheUI:TableRow(historyRoot, historyRow, historyFields, historyValues, 1000, heights[1] - 2)
print('PASS: history content wraps with adaptive heights; capped columns fit narrow/wide viewports; same-realm names; item tooltips and text-only gold')
assert(Addon.db.settings.inbox == nil and Addon.db.workspace == nil)
dofile("YiboMail/WorkspaceState.lua"); assert(Addon.WorkspaceState:Get().tab == "inbox" and Addon.WorkspaceState:Get().history.search == "")
local legacy = { state = "in-transit", recipient = "Legacy", observedAt = now }
sA.history[#sA.history + 1] = legacy
Addon:InitializeDatabase(); local legacyID = legacy.eventID; assert(legacyID)
table.remove(sA.history, 1); Addon:InitializeDatabase(); assert(legacy.eventID == legacyID)
assert(Addon.db.settings.previewColumns.alert == false and Addon.db.settings.previewColumns.cod == false)
-- Scan history is written once, and known duplicate ambiguity is not a new arrival.
local scanChar = { id = "Scan", name = "Scan", realm = "One" }
local function Commit(mails) Addon:CommitScan(scanChar, mails, { status = "known", observedAt = now, currentCount = #mails, totalCount = #mails }) end
Commit({ Mail("one", { Item(1, 2) }, now + 500) })
assert(#Addon.db.byCharacter.Scan.history == 1)
Commit({ Mail("one", { Item(1, 2) }, now + 500) }); assert(#Addon.db.byCharacter.Scan.history == 1)
Commit({ Mail("one", { Item(1, 2) }, now + 500), Mail("one", { Item(1, 2) }, now + 500) })
assert(#Addon.db.byCharacter.Scan.history == 1 and Addon.db.byCharacter.Scan.records[Addon.db.byCharacter.Scan.visibleKeys[1]].discoveryUncertain)
-- Use the real Core lookup too: string field IDs must honor definition defaults.
local coreDB = { settings = {} }
YiboCore.Database = { GetDB = function() return coreDB end }
YiboCore.CharacterSort = { NormalizeSettings = function(_, value) return value or {} end, NormalizeOrder = function(_, value) return value or {} end }
YiboCore.Events = { Register = function() end }
dofile("YiboCore/Runtime/Capabilities.lua")
YiboCore.Defaults = { Copy = function(_, value) return Addon.Copy(value) end }
dofile("YiboCore/UI/AccountView.lua")
YiboCore.AccountView._pages[definition.id] = definition
assert(YiboCore.AccountView:GetFieldVisible(definition.id, "backlog") == false)
assert(YiboCore.AccountView:GetFieldVisible(definition.id, "alert") == true)
assert(YiboCore.AccountView:GetFieldVisible(definition.id, "backlog", { backlog = true }) == true)
assert(#YiboCore.AccountView:GetVisibleFields(definition.id) == 21)
assert(#YiboCore.AccountView:GetVisibleFields(definition.id, definition.GetPreviewFields()) == 6)
-- Queued geometry refreshes must respect visibility without clearing offsets.
local callbacks = {}
C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end }
local scroll = YiboCore.UITheme:CreateScrollFrame(host); scroll:SetSize(100, 60)
local child = Frame(scroll); child:SetSize(100, 300); scroll:SetScrollChild(child)
scroll:SetContentHeight(300); scroll:SetVerticalScroll(80); scroll:Hide()
for _, callback in ipairs(callbacks) do callback() end
assert(not scroll.ScrollBar:IsShown() and scroll:GetVerticalScroll() == 80)
callbacks = {}; scroll:Show()
for _, callback in ipairs(callbacks) do callback() end
assert(scroll.ScrollBar:IsShown() and scroll:GetVerticalScroll() == 80)
C_Timer = nil
-- The real settings workbench must ignore stale native ranges from pooled controls.
dofile("YiboCore/_NonRelease/Tests/LoadSettingsPages.lua")
local workbench = Frame(UIParent)
local settingsPage = YiboCore.AccountView._pages.settings
settingsPage.Create(workbench); workbench.scroll:SetSize(1000, 800)
YiboCore.AccountView.settingsTargetPageID = definition.id
workbench.scroll.GetVerticalScrollRange = function() return 999 end
settingsPage.Refresh(workbench)
assert(workbench.scroll.contentHeight < 800 and not workbench.scroll.ScrollBar:IsShown())
workbench.scroll:SetHeight(300); settingsPage.Refresh(workbench)
assert(workbench.scroll.ScrollBar:IsShown() and workbench.scroll.scrollRange > 0)
workbench.scroll:SetHeight(800); settingsPage.Refresh(workbench)
assert(not workbench.scroll.ScrollBar:IsShown() and workbench.scroll:GetVerticalScroll() == 0)
print("PASS: workspace tabs, global scoped search, role navigation, runtime-only state, shared overview/hover, continuous scrolling, COD icon variants, factual history and Core grouped fields")

-- Exercise the actual Core shell's clamping, not a copy of its calculation.
for _, name in ipairs({ "SetMovable", "SetResizable", "SetResizeBounds", "SetClampedToScreen", "RegisterForDrag", "StopMovingOrSizing", "SetAttribute", "SetFrameRef" }) do
    methods[name] = function() end
end
function methods:SetClampRectInsets(...) self.clampInsets = { ... } end
function methods:StartMoving() self.moving = true end
function methods:GetEffectiveScale() return 2 end
function methods:GetLeft() return 100 end
function methods:GetTop() return 800 end
local cursorX, cursorY = 400, 1400
function GetCursorPosition() return cursorX, cursorY end
local combat = false
function InCombatLockdown() return combat end
function RegisterStateDriver() end
dofile("_NonRelease/CoreIdentityDomainsR1/LoadClient.lua")
local shell = YiboCore.AccountView:CreateFrame()
shell:Fire('OnSizeChanged', 960, 880)
assert(shell.clampInsets[4] == 880 - YiboCore.UITheme.Geometry.titleBar)
UIParent:SetSize(1600, 1000); shell:SetSize(960, 720); shell:Show()
shell:Fire('OnDragStart'); assert(shell.windowDrag and not shell.moving)
cursorX, cursorY = 480, 1320; shell:Fire('OnUpdate', 0.016)
assert(shell.points[1][3] == 'TOPLEFT' and shell.points[1][4] == 140 and shell.points[1][5] == -240,
    'Track both cursor axes using effective UI scale')
cursorX = 0; shell:Fire('OnUpdate', 0.016)
assert(shell.points[1][4] == 0, 'The left edge reaches the screen edge')
cursorX, cursorY = 3200, 1200; shell:Fire('OnUpdate', 0.016)
assert(shell.points[1][4] == 640 and shell.points[1][5] == -280, 'The right and bottom edges reach the screen edges')
shell:Fire('OnDragStop'); assert(not shell.windowDrag and not shell:GetScript('OnUpdate'))
assert(YiboCore.AccountView:GetSettings().x == 640 and YiboCore.AccountView:GetSettings().y == -280)
shell:Fire('OnDragStart')
cursorY = 1520; shell:Fire('OnUpdate', 0.016)
assert(shell.points[1][5] == -40, 'Dragging can pass through the default top margin')
cursorY = 1800; shell:Fire('OnUpdate', 0.016)
assert(shell.points[1][5] == 0, 'The title bar stops at the actual screen edge')
shell:Fire('OnDragStop')
assert(YiboCore.AccountView:GetSettings().y == 0, 'Save the top-edge position when the drag ends')
shell.preview = true; shell:Fire('OnSizeChanged', 960, 880)
assert(shell.clampInsets[4] == 0, 'Hover previews retain full-frame clamping')
combat = true; shell.preview = false; shell:Fire('OnSizeChanged', 960, 880)
assert(shell.clampInsets[4] == 0, 'Do not mutate protected clamp geometry in combat')
combat = false; shell:Fire('OnSizeChanged', 960, 720)
assert(shell.clampInsets[4] == 720 - YiboCore.UITheme.Geometry.titleBar)
print('PASS: tall Core shell can move vertically with reachable title; full preview clamp and combat guard')
shell:Fire('OnDragStart'); shell:Hide()
assert(not shell.windowDrag and not shell:GetScript('OnUpdate'), 'Hide releases cursor tracking')
print('PASS: scaled mouse tracking, saved final anchor, and drag cleanup')

-- The player's 3411-entry history must not trigger hidden-row formatting or
-- repeated Core character-directory snapshots during column/height layout.
local directoryCalls, valueCalls, measureCalls = 0, 0, 0
local savedDirectory, savedValues, savedMeasure = YiboCore.Characters.GetAllCached, Addon.CacheUI.HistoryValues, YiboCore.UITheme.MeasureText
YiboCore.Characters.GetAllCached = function(...) directoryCalls = directoryCalls + 1; return savedDirectory(...) end
Addon.CacheUI.HistoryValues = function(...) valueCalls = valueCalls + 1; return savedValues(...) end
YiboCore.UITheme.MeasureText = function(...) measureCalls = measureCalls + 1; return savedMeasure(...) end
local bulk = {}
for index = 1, 3411 do bulk[index] = index % 2 == 0 and longHistory or shortHistory end
local started = os.clock()
local bulkOffsets, bulkHeights, bulkTotal = Addon.CacheUI:HistoryLayout({}, Addon.Copy(historyFields), 1000, bulk)
local elapsed = os.clock() - started
assert(#bulkOffsets == 3411 and #bulkHeights == 3411 and bulkTotal > 3411 * 30)
assert(directoryCalls == 0 and valueCalls == 0, 'History layout only reads attachment data, never formats hidden character rows')
assert(measureCalls < 32, 'Repeated item names are measured once per layout, not once per record')
YiboCore.Characters.GetAllCached, Addon.CacheUI.HistoryValues, YiboCore.UITheme.MeasureText = savedDirectory, savedValues, savedMeasure
print(string.format('PASS: 3411 history rows laid out in %.4fs; %d text measurements, no hidden-row formatting or directory reads', elapsed, measureCalls))

-- Recreate the business page in English, as a language reload would do.
YiboCore.Locale.language = 'en'
dofile('YiboMail/HistoryModel.lua'); dofile('YiboMail/AccountPage.lua'); dofile('YiboMail/Common/AccountSettings.lua'); dofile('YiboMail/CacheUI.lua')
local englishHost = Frame(UIParent); englishHost:SetSize(1050, 650)
Addon.WorkspaceState:Get().tab = 'inbox'
Addon.AccountPage:Create(englishHost); Addon.AccountPage:Refresh(englishHost, context)
local englishRoot, theme = englishHost.mailWorkspace, YiboCore.UITheme
assert(englishRoot.tabs.buttons.overview.label:GetText() == 'Overview')
local widths = ... == "Forever" and { 640, 908, 1000, 1050, 1140, 1200 } or { 640, 1000, 1050 }
for _, viewportWidth in ipairs(widths) do
    englishHost:SetWidth(viewportWidth); Addon.AccountPage:Refresh(englishHost, context)
    if ... == "Forever" then
        assert(englishRoot.capacity >= (viewportWidth >= 1140 and 8 or viewportWidth >= 908 and 7 or 6),
            'Sort width must not cost a visible mail row')
    end
    local previousControl
    for _, control in ipairs({ englishRoot.source, englishRoot.kind, englishRoot.risk, englishRoot.sort, englishRoot.mail, englishRoot.items }) do
        local point = control.points[1]
        assert(point[2] + control:GetWidth() <= viewportWidth - 8)
        assert(control:GetWidth() >= theme:MeasureText(theme.Font.body, control.label:GetText()) + (control.menu and 38 or 20))
        if previousControl and point[3] == previousControl.points[1][3] then
            local gap = control == englishRoot.items and 0 or theme.Space.xxs
            assert(point[2] + 0.01 >= previousControl.points[1][2] + previousControl:GetWidth() + gap)
        end
        previousControl = control
    end
    local mailPoint, itemsPoint = englishRoot.mail.points[1], englishRoot.items.points[1]
    assert(mailPoint[3] == itemsPoint[3], 'Inbox display controls remain on the same row')
    assert(math.abs(itemsPoint[2] - mailPoint[2] - englishRoot.mail:GetWidth()) < 0.01,
        'Display controls remain adjacent')
    local sortPoint = englishRoot.sort.points[1]
    if mailPoint[3] == sortPoint[3] then
        assert(math.abs(mailPoint[2] - sortPoint[2] - englishRoot.sort:GetWidth() - (... == "Forever" and 8 or theme.Space.sm)) < 0.01,
            'Filters and the display group have extra separation')
    end
    assert(englishRoot.clear.points[1][3] == englishRoot.search.points[1][3], 'Search and clear stay together')
    assert(englishRoot.list:GetHeight() > 60, 'Wrapping leaves a usable results viewport')
    assert(englishRoot.tableHeader:GetWidth() == englishRoot.list:GetWidth()
        and englishRoot.listLayout.width == englishRoot.listContent:GetWidth(), 'Header and rows share the viewport width')
end
local englishFields = Addon.CacheUI:Columns(englishRoot, 'history', true)
Addon.CacheUI:HistoryLayout({}, englishFields, 960, bulk)
local attachmentWidth
for _, field in ipairs(englishFields) do if field.key == 'content' then attachmentWidth = field.fittedWidth end end
assert(attachmentWidth >= 160, 'Long status text must not squeeze history attachments into the former 100px column')
assert(Addon.HistoryModel:Content({ items = longHistory.items, state = 'unverified', money = 0, record = { cacheProjection = true } }, true) == '')
print('PASS: English filters fit or wrap without overlap; compact tabs; attachment budget and uncertainty details stay separate')

-- A late-sorted warehouse role must survive the real Core scope/admission
-- path in Mail, while existing pages retain their default 20-role limit.
local function RegisterMailPage()
    local savedRegister = YiboCore.AccountView.RegisterPage
    YiboCore.AccountView.RegisterPage = function(self, _, page) self._pages[page.id] = page; return page end
    assert(Addon.AccountPage:Register())
    YiboCore.AccountView.RegisterPage = savedRegister
    return YiboCore.AccountView._pages[Addon.AccountPage.ID]
end
local mailPage = RegisterMailPage()
local roster = {}
for index = 1, 24 do
    local character = { id = 'Preview' .. index, name = index == 24 and '天堂仓库一号' or ('Role' .. index),
        realm = index <= 18 and 'Two' or 'One', class = 'MAGE' }
    roster[index] = character
    Snapshot(character, { Mail('Preview', { Item(100, 1) }, now + 10 * 86400) })
end
YiboCore.AccountView.GetVisibleCharacters = function() return roster end
YiboCore.Characters.GetAllCached = function() return roster end
YiboCore.Characters.GetCurrentID = function() return roster[24].id end
YiboCore.CharacterSort.Sort = function(_, characters) return characters end
YiboCore.CharacterSort.BuildCustomOrder = function() return {} end
local view = YiboCore.AccountView
local function PreviewContext(scope)
    view:SetPageScope(mailPage.id, scope)
    return view:BuildContext(mailPage, { preview = true, fieldOverrides = mailPage.GetPreviewFields() })
end
local all = PreviewContext('all')
assert(#all.characters == 24 and all.characters[24].id == roster[24].id)
assert(#PreviewContext('realm:One').characters == 6 and #PreviewContext('realm:Two').characters == 18)
mailPage.previewCharacterLimit = nil
assert(#PreviewContext('all').characters == 20, 'Unchanged pages still default to 20')
assert(#view:BuildContext(mailPage, { preview = true, characterLimit = 7 }).characters == 7)
mailPage.previewCharacterLimit = false

-- Resolve the anchored scroll viewport from the real rendered header and
-- Core shell geometry, then exercise Theme's real overflow decision.
for _, language in ipairs({ 'zh', 'en' }) do
    YiboCore.Locale.language = language
    dofile('YiboMail/AccountPage.lua'); dofile('YiboMail/Common/AccountSettings.lua'); mailPage = RegisterMailPage()
    for _, rowCount in ipairs({ 1, 4, 18, 24 }) do
        local previewContext = PreviewContext('all')
        previewContext.characters = {}
        for index = 1, rowCount do previewContext.characters[index] = roster[index] end
        for _, hasAlert in ipairs({ false, true }) do
            roster[1].realm = 'Two'
            Addon.db.byCharacter[roster[1].id].records.Preview11.expiresAtEstimate = now + (hasAlert and 2 or 10) * 86400
            local measured = mailPage.GetHoverMetrics(previewContext)
            local shellHeight = theme.Geometry.titleBar + theme.Geometry.shellBorder * 2
            local preview = Frame(UIParent); preview:SetSize(measured.preferredWidth - 2, measured.preferredHeight - shellHeight)
            Addon.AccountPage:CreateSummary(preview)
            local function RenderAtHeight(height)
                preview:SetHeight(height)
                Addon.AccountPage:RefreshSummary(preview, previewContext)
                local header = preview.mailHeader
                local headerTop = -header.points[1][3]
                local viewport = height - headerTop - header:GetHeight() - 1 - 8
                preview.mailScroll:SetHeight(viewport); preview.mailScroll:UpdateScrollbar()
            end
            RenderAtHeight(preview:GetHeight())
            assert(not preview.mailScroll.ScrollBar:IsShown(), 'Natural height fits every row, including title bar, alert and header')
            assert(preview.mailRows[rowCount]:IsShown() and preview.mailRows[rowCount].cells[1]:GetText() == roster[rowCount].name)
            if rowCount > 4 then
                RenderAtHeight(preview:GetHeight() - 100)
                assert(preview.mailScroll.ScrollBar:IsShown(), 'Real screen constraints still allow reaching later rows')
            end
        end
    end
    local scoped = PreviewContext('realm:Two')
    local preview = Frame(UIParent); preview:SetSize(900, 700)
    Addon.AccountPage:CreateSummary(preview); Addon.AccountPage:RefreshSummary(preview, scoped)
    assert(preview.mailRows[1].realmLabels[1]:GetText() == '', 'A single other realm has the same compact name layout as the current realm')
end
print('PASS: real Core realm admission retains 24 Mail roles including late warehouse; legacy/default/explicit limits; zh/en 1/4/18/24 rows fit and constrained height scrolls')

-- The new optional Core contract is required before Mail initializes data.
local savedCore, savedInitialized = _G.YiboCore, Addon.initialized
local upgradeMessage
_G.YiboCore = {
    CheckAPIVersion = function() return true end, IsInitialized = function() return true end,
    HasCapability = function(_, capability) return capability ~= 'account-preview-characters' end,
    Locale = { Get = function() return 'Upgrade Core' end, Register = function() end },
    Contracts = { Register = function() end, NotifyChanged = function() end },
}
local savedPrint, savedInitializeDatabase = Addon.Print, Addon.InitializeDatabase
Addon.Print = function(_, message) upgradeMessage = message end
Addon.InitializeDatabase = function() error('Missing preview contract must stop before data initialization') end
Addon.Frame.RegisterEvent = function() end
SlashCmdList = {}
Addon.initialized = nil; dofile('YiboMail/Common/Lifecycle.lua'); Addon:Initialize()
assert(not Addon.initialized and upgradeMessage)
_G.YiboCore, Addon.initialized = savedCore, savedInitialized
Addon.Print, Addon.InitializeDatabase = savedPrint, savedInitializeDatabase
print('PASS: Core missing account-preview-characters:1 prompts upgrade and stops Mail initialization')
