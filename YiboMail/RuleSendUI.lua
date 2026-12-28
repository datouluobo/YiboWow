local Addon = _G.YiboMail
local U = {}; Addon.RuleSendUI = U
local function Run(method, ...)
    local ok, err = method(Addon.RuleSendController, ...)
    if not ok then Addon.RuleSendController.notice = err end
    U:Refresh()
end
function U:OpenSettings(id, recipient)
    local settings = Addon.SendRulesSettings
    settings.requestedTab, settings.requestedRule, settings.requestedRecipient = "rules", id, recipient
    Addon.Core.AccountView:ShowSettings("mail-inbox")
end
function U:PickRecipient(control)
    Addon.RecipientUI:Open(control, nil, function(address) Run(Addon.RuleSendController.ChooseRecipient, address) end)
end
function U:Install()
    if self.root or not Addon.NativeUI.send then return end
    local theme, native = Addon.Core.UITheme, Addon.NativeUI
    -- Keep addon tabs out of Blizzard's tab registry and secure panel fields.
    -- PanelTemplates_SetNumTabs/SetTab write MailFrame.numTabs/selectedTab.
    native:InstallMailboxTabs()
    native.send.modeTabs = theme:CreateBusinessTabs(native.send, {
        { id = "rules", title = Addon:T("MAILBOX.RULES") },
        { id = "manual", title = Addon:T("MAILBOX.MANUAL") },
    }, function(mode) U:SelectMode(mode == "rules") end)
    self.tab = native.send.modeTabs.buttons.rules
    local root = CreateFrame("Frame", nil, native.send, "BackdropTemplate"); self.root = root
    root:SetPoint("TOPLEFT", MailFrame, "TOPLEFT", 8, -6)
    -- The rule list occupies the body region above the shared send controls.
    if SendMailAttachment1 then root:SetPoint("BOTTOMRIGHT", SendMailAttachment1, "TOPLEFT", MailFrame:GetWidth() - 48, 10)
    else root:SetPoint("BOTTOMRIGHT", MailFrame, "TOPRIGHT", -16, -245) end
    root:SetFrameLevel(native.send:GetFrameLevel() + 6)
    root:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    root:SetBackdropColor(unpack(theme.Colors.bg))
    root.manage = theme:CreateButton(native.send, 88, Addon:T("UI.TEXT_0480"))
    root.manage:SetHeight(theme.Size.compact); root.manage:SetScript("OnClick", function() U:OpenSettings() end)
    root.scroll = theme:CreateScrollFrame(root); root.scroll:SetPoint("TOPLEFT", 6, -6); root.scroll:SetPoint("BOTTOMRIGHT", -6, 6)
    root.content = CreateFrame("Frame", nil, root.scroll); root.content:SetSize(1, 1); root.scroll:SetScrollChild(root.content)
    root.rows, root.goldRows = {}, {}
    root:RegisterEvent("PLAYER_MONEY")
    root:SetScript("OnEvent", function()
        if U.active and Addon.db.goldRules then U:Refresh() end
    end)
    root.scroll:HookScript("OnSizeChanged", function() U:Refresh() end)
    self.action = theme:CreateButton(native.send, 112, Addon:T("UI.TEXT_0182"), "primary")
    self.action:SetPoint("RIGHT", SendMailCancelButton, "LEFT", -6, 0)
    self.action:SetScript("OnClick", function()
        if U.active then Run(Addon.RuleSendController.Primary); return end
        local ok, err = Addon.RuleSendController:Guard()
        if ok then native:SendCurrentDraft(true) else U:ShowNotice(err) end
    end)
    self.nativeSend = _G.SendMailMailButton or _G.SendMailSendButton
    if self.nativeSend then
        self.nativeSend:HookScript("OnEnable", function() U:RefreshManualAction() end)
        self.nativeSend:HookScript("OnDisable", function() U:RefreshManualAction() end)
    end
    self.undo = theme:CreateButton(native.send, 64, Addon:T("UI.TEXT_0329"), "secondary")
    self.undo:SetScript("OnClick", function() Run(Addon.RuleSendController.Undo) end)
    self.status = theme:CreateText(native.send, theme.Font.assist, theme.Colors.muted, "LEFT")
    self.status:SetPoint("BOTTOMLEFT", MailFrame, "BOTTOMLEFT", 8, 42)
    self.status:SetPoint("BOTTOMRIGHT", MailFrame, "BOTTOMRIGHT", -8, 42); self.status:SetHeight(20); self.status:SetWordWrap(false)
    self.recipient = CreateFrame("Button", nil, native.send.recipientField)
    self.recipient.value = theme:CreateText(self.recipient, theme.Font.body, theme.Colors.text, "LEFT")
    self.recipient.value:SetAllPoints(); self.recipient.value:SetWordWrap(false)
    self:Layout(); self:SetActive(false)
end
function U:RefreshManualAction()
    if self.active or not self.action then return end
    local enabled = self.nativeSend and self.nativeSend:IsEnabled() or false
    self.action:SetText(Addon:T("UI.TEXT_0182"))
    self.action:SetEnabled(enabled)
    self.action:SetState(enabled and "default" or "disabled")
    self.status:SetText(Addon.NativeUI.send.notice or "")
end
function U:ShowNotice(message)
    if self.active then
        Addon.RuleSendController.notice = message
        self:Refresh()
    else
        Addon.NativeUI.send.notice = message
        self:RefreshManualAction()
    end
end
function U:DraftConflict(allowManualDraft)
    local controller = Addon.RuleSendController
    local ok, err = controller:Guard()
    if not ok then return err end
    controller:ReconcileDraft()
    if controller.owned then return Addon:T("RULE.FINISH_LOADED_DRAFT") end
    if not allowManualDraft and not controller:DraftEmpty() then return Addon:T("RULE.FINISH_MANUAL_DRAFT") end
end
function U:SelectMode(rules)
    if self.active == rules then return end
    local err = self:DraftConflict(not rules)
    if err then self:ShowNotice(err); return end
    Addon.db.settings.inbox.composeMode = rules and "rules" or "manual"
    self:SetActive(rules)
end
function U:LayoutFooter()
    if not self.recipient then return end
    local native, theme = Addon.NativeUI, Addon.Core.UITheme
    local layout, field = native:SendRegionLayout(), native.send.recipientField
    local inset = native.send.inputInset or 74
    self.recipient:ClearAllPoints(); self.recipient:SetPoint("LEFT", field, "LEFT", inset, 0)
    self.recipient:SetSize(math.max(1, field:GetWidth() - inset - 6), theme.Size.standard)
    self.recipient:SetFrameLevel(field:GetFrameLevel() + 2)
    local width = math.max(1, MailFrame:GetWidth() - 16)
    local usedColumns = layout.count % layout.columns
    local spareWidth = usedColumns > 0 and width - usedColumns * (layout.size + layout.gap) or 0
    self.root.manage:ClearAllPoints(); self.root.manage:SetWidth(88)
    if spareWidth >= 158 then
        self.root.manage:SetPoint("BOTTOMRIGHT", MailFrame, "BOTTOMRIGHT", -8, layout.attachmentBottom + (layout.size - theme.Size.compact) / 2)
    else
        self.root.manage:SetPoint("BOTTOMRIGHT", MailFrame, "BOTTOMRIGHT", -8, layout.controlsBottom)
        width = math.max(1, width - 164)
    end
    self.undo:ClearAllPoints(); self.undo:SetPoint("RIGHT", self.root.manage, "LEFT", -6, 0)
    self.root.manage:SetFrameLevel(native.send:GetFrameLevel() + 6)
    self.status:ClearAllPoints(); self.status:SetPoint("BOTTOMLEFT", MailFrame, "BOTTOMLEFT", 8, layout.controlsBottom + 3)
    self.status:SetSize(self.active and width or MailFrame:GetWidth() - 16, 20)
end
function U:Layout()
    if not self.root then return end
    local native, theme = Addon.NativeUI, Addon.Core.UITheme
    local tabs = native.send.modeTabs
    local width = (MailFrame:GetWidth() - 16) / 2
    tabs:ClearAllPoints(); tabs:SetPoint("TOPLEFT", native.send.subjectField, "BOTTOMLEFT", 0, -4)
    tabs:SetSize(width * 2, theme.Size.compact)
    for index, mode in ipairs({ "rules", "manual" }) do
        local button = tabs.buttons[mode]
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", tabs, "TOPLEFT", (index - 1) * width, 0)
        button:SetSize(width, theme.Size.compact)
    end
    self.root:ClearAllPoints(); self.root:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 0, -6)
    self.root:SetPoint("BOTTOMRIGHT", MailFrame, "BOTTOMRIGHT", -8, native:SendRegionLayout().controlsBottom + theme.Size.compact + 6)
    self.action:SetHeight(theme.Size.compact); self.undo:SetHeight(theme.Size.compact)
    self:LayoutFooter()
    native.send.close:SetFrameLevel(self.root:GetFrameLevel() + 2)
    native.send.contacts:SetFrameLevel(self.root:GetFrameLevel() + 2)
    native.send.favoriteToggle:SetFrameLevel(self.root:GetFrameLevel() + 2)
end
function U:Open()
    if not self.root then return end
    Addon.NativeUI:SelectMailboxTab("send")
    self:SelectMode(true)
end
function U:SetActive(active)
    local changed = self.active ~= active
    self.active = active
    if not self.root then return end
    if changed then Addon.NativeUI.send.notice = nil end
    if changed and Addon.RecipientUI.anchor == Addon.NativeUI.send.contacts then Addon.RecipientUI:Hide() end
    Addon.NativeUI.send.modeTabs:SetActive(active and "rules" or "manual")
    self.root:SetShown(active); self.root.manage:SetShown(active); self.undo:SetShown(active); self.recipient:SetShown(active)
    self.action:Show()
    if self.nativeSend then self.nativeSend:Hide() end
    local controls = {}
    local body = Addon.Compose:GetBodyEditBox()
    if body then controls[#controls + 1] = body end
    for _, name in ipairs({ "SendMailNameEditBox", "MailEditBox", "MailEditBoxScrollBar", "SendMailScrollFrame", "SendMailScrollFrameScrollBar", "SendMailMoneyButton", "SendMailMoney", "SendMailMoneyText", "SendMailSendMoneyButton", "SendMailSendMoneyButtonText", "SendMailCODButton", "SendMailCODButtonText" }) do
        local control = _G[name]
        if control then controls[#controls + 1] = control end
    end
    if SendMailScrollFrame and SendMailScrollFrame.ScrollBar then controls[#controls + 1] = SendMailScrollFrame.ScrollBar end
    if active then
        self.hidden = self.hidden or {}
        for _, control in ipairs(controls) do
            if self.hidden[control] == nil then self.hidden[control] = control:IsShown() end
        end
        for _, control in ipairs(controls) do control:Hide() end
    else
        for _, control in ipairs(controls) do if self.hidden and self.hidden[control] then control:Show() end end
    end
    if not active then self.hidden = nil end
    Addon.NativeUI.send.recipientField:Show()
    Addon.NativeUI:LayoutBasicSend()
    if active then
        local controller = Addon.RuleSendController
        controller:ReconcileDraft()
        if changed then controller:Scan() end
        self:Refresh()
    else self:RefreshManualAction() end
    if Addon.NativeUI.readySend then Addon.NativeUI:RefreshFavoriteButtons() end
end
function U:ReleaseRows(first)
    local root = self.root; if not root then return end
    if not first then
        for _, row in ipairs(root.goldRows) do row:Hide(); row.review:SetScript("OnClick", nil) end
    end
    local function Release(control)
        if not control then return end
        control:SetScript("OnClick", nil)
        Addon.Core.UITheme:ClearTooltip(control)
    end
    for index = first or 1, #root.rows do
        local row = root.rows[index]
        row:Hide(); row.entry = nil; Release(row.main); Release(row.skip)
        if row.items then
            Release(row.items)
            for _, button in ipairs(row.items.itemButtons or {}) do
                button:Hide(); Release(button); button.icon:SetTexture(nil); button.name:SetText(""); button.count:SetText("")
            end
        end
    end
end
local function RecheckGold(id)
    -- Use the exact live quotes rendered by this refresh, never the recycled row.
    for _, entry in ipairs(U:Refresh() or {}) do
        if entry.id == id then
            Addon:Print(entry.quote and Addon:T("GOLD.checked", id) or Addon:T("GOLD.recheckFailed", id, entry.status))
            return
        end
    end
    Addon:Print(Addon:T("GOLD.recheckFailed", id, Addon:T("GOLD.store")))
end
function U:Refresh()
    local c, root = Addon.RuleSendController, self.root
    if not root or not self.active or self.refreshing then return end
    self.refreshing = true
    local current = Addon.Recipients:Current()
    local match = c.match or { byRule = {}, conflicts = {}, items = {} }
    local forever = Addon.Target and Addon.Target.id == "Forever"
    local entries, groups = {}, {}
    for _, rule in ipairs(Addon.SendRules:List()) do
        local staged = false
        for _, item in ipairs(c.owned and c.packet or {}) do if item.ruleID == rule.id then staged = true; break end end
        if Addon.Recipients:CanRuleSend(rule.recipient, current) ~= false and (match.byRule[rule.id] or staged or c.skipped[rule.id]) then
            local key = Addon.Recipients:Key(rule.recipient)
            local group = groups[key]
            if not group then
                group = { key = key, recipient = rule.recipient, ruleIDs = {}, rules = {}, skipped = true, quantity = 0, stacks = 0, items = {}, byItem = {} }
                groups[key] = group; entries[#entries + 1] = group
            end
            group.ruleIDs[#group.ruleIDs + 1] = rule.id; group.rules[#group.rules + 1] = rule
            group.skipped = group.skipped and c.skipped[rule.id] == true
            group.staged = group.staged or staged
        end
    end
    for _, source in ipairs({ match.items or {}, c.owned and c.packet or {} }) do
        for _, item in ipairs(source) do
            local group = groups[Addon.Recipients:Key(item.recipient)]
            if group then
                group.quantity, group.stacks = group.quantity + item.quantity, group.stacks + 1
                local key = item.itemLink or tostring(item.itemID)
                if not group.byItem[key] then
                    local info = Addon.SendRules:GetItem(item.itemID) or {}
                    local copy = { itemID = item.itemID, name = info.name, texture = info.icon, itemLink = item.itemLink, quantity = 0 }
                    group.byItem[key] = copy; group.items[#group.items + 1] = copy
                end
                group.byItem[key].quantity = group.byItem[key].quantity + item.quantity
            end
        end
    end
    for _, conflict in ipairs(match.conflicts) do entries[#entries + 1] = { conflict = conflict } end
    for _, issue in ipairs(match.factionIssues or {}) do entries[#entries + 1] = { factionIssue = issue } end
    if match.pending and match.pending > 0 then entries[#entries + 1] = { message = match.unavailable or (Addon:T("UI.TEXT_0293") .. match.pending .. Addon:T("UI.TEXT_0046")) } end
    local gold = Addon.GoldSettings and Addon.GoldSettings:MailboxRows(current) or {}
    if #entries == 0 and #gold == 0 then entries[1] = { message = match.blockedSender and Addon:T("UI.TEXT_0280") or Addon:T("UI.TEXT_0383") } end
    local width = math.max(1, root.scroll:GetWidth())
    root.content:SetWidth(width)
    local top = 0
    for index, entry in ipairs(entries) do
        local row = root.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, root.content); root.rows[index] = row
            row.main = Addon.Core.UITheme:CreateButton(row, width, "")
            row.main:SetPoint("TOPLEFT", 0, 0)
            row.skip = Addon.Core.UITheme:CreateButton(row.main, 58, Addon:T("UI.TEXT_0570"))
            row.skip:SetPoint("TOPRIGHT", -6, -3); row.skip:SetHeight(22)
        end
        row:Show(); row:SetSize(width, 48); row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -top)
        if row.items then row.items:Hide(); for _, button in ipairs(row.items.itemButtons or {}) do button:Hide() end end
        row.entry = entry
        row.main.label:SetWordWrap(true); row.main.label:SetJustifyH("LEFT")
        row.main:SetWidth(width); row.main:SetHeight(32)
        local conflict = entry.conflict
        if entry.recipient then
            local label = "→ " .. Addon.ViewModel:CounterpartLabel(entry.recipient, current)
            label = label .. " · " .. (entry.skipped and Addon:T("UI.TEXT_0406") or (entry.quantity .. Addon:T("UI.TEXT_0094") .. entry.stacks .. Addon:T("UI.TEXT_0486") .. (entry.staged and Addon:T("UI.TEXT_0007") or "")))
            row.main:SetText(label); row.main:SetEnabled(not entry.skipped and c.state ~= "sending" and c.state ~= "filling")
            row.main:SetScript("OnClick", function() Run(c.Select, { kind = "recipient", value = entry.key }) end)
            row.skip:Show(); row.skip:SetText(entry.skipped and Addon:T("UI.TEXT_0302") or Addon:T("UI.TEXT_0570"))
            row.skip:SetEnabled(c.state ~= "sending" and c.state ~= "filling")
            row.skip:SetScript("OnClick", function() Run(c.Skip, entry.ruleIDs, entry.skipped) end)
            local lines = { entry.quantity .. Addon:T("UI.TEXT_0022") .. entry.stacks .. Addon:T("UI.TEXT_0046"), Addon:T("UI.TEXT_0473") }
            for _, rule in ipairs(entry.rules) do lines[#lines + 1] = Addon.SendRules:Label(rule) .. (c.skipped[rule.id] and Addon:T("UI.TEXT_0008") or "") end
            Addon.Core.UITheme:BindTooltip(row.main, entry.recipient, lines)
            Addon.Core.UITheme:BindTooltip(row.skip, entry.skipped and Addon:T("UI.TEXT_0303") or Addon:T("UI.TEXT_0571"), { entry.recipient, Addon:T("UI.TEXT_0408") })
            if not row.items then
                row.items = CreateFrame("Button", nil, row.main)
                row.items.cell = Addon.Core.UITheme:CreateText(row.items, Addon.Core.UITheme.Font.body, Addon.Core.UITheme.Colors.text, "LEFT")
            end
            row.skip:SetFrameLevel(row.items:GetFrameLevel() + 2)
            local height = 28
            if #entry.items > 0 then
                local values = { itemList = entry.items, items = entry.recipient }
                local _; _, height = Addon.CacheUI:ItemLayout(values, width)
                row.items:ClearAllPoints(); row.items:SetPoint("TOPLEFT", 0, -24); row.items:SetSize(width, height)
                row.items:SetScript("OnClick", function() if row.main:IsEnabled() then row.main:GetScript("OnClick")() end end)
                Addon.CacheUI:ItemCell(row.items, row.items.cell, values, 0, width, height)
                row.items:Show()
            end
            row.main:SetHeight(height + 30); row:SetHeight(height + 30)
            row.main.label:ClearAllPoints(); row.main.label:SetPoint("TOPLEFT", 8, -4); row.main.label:SetPoint("TOPRIGHT", -72, -4)
            row.main.label:SetHeight(20); row.main.label:SetWordWrap(false)
        elseif entry.factionIssue then
            local issue = entry.factionIssue
            local recipient = forever and Addon.ViewModel:Escape(Addon.Compose:NativeRecipient(issue.rule.recipient)) or issue.rule.recipient
            row.main:SetText(recipient .. "\n" .. issue.reason .. Addon:T("UI.TEXT_0017"))
            row.main:SetEnabled(true); row.skip:Hide()
            row.main:SetScript("OnClick", function() U:OpenSettings(issue.rule.id) end)
        elseif conflict then
            row.main:SetText("! " .. conflict.label .. Addon:T("UI.TEXT_0074"))
            row.main:SetEnabled(true); row.skip:Hide()
            row.main:SetScript("OnClick", function() U:OpenSettings(conflict.ruleIDs[1]) end)
            local lines = {}
            for _, id in ipairs(conflict.ruleIDs) do
                local r = Addon.db.sendRules[id]; lines[#lines + 1] = r and (Addon.SendRules:Label(r) .. " → " .. r.recipient) or id
            end
            Addon.Core.UITheme:BindTooltip(row.main, conflict.label, lines)
        else
            row.main:SetWidth(width); row.main:SetHeight(32); row.main.label:SetWordWrap(true)
            row.main:SetText(entry.message); row.main:SetEnabled(false); row.skip:Hide()
            Addon.Core.UITheme:BindTooltip(row.main, entry.message, {})
        end
        if not entry.recipient then
            row.main.label:ClearAllPoints(); row.main.label:SetPoint("TOPLEFT", 8, -4); row.main.label:SetPoint("TOPRIGHT", -8, -4); row.main.label:SetHeight(0)
            local height = math.max(32, row.main.label:GetStringHeight() + 8)
            row.main.label:SetHeight(height - 8); row.main:SetHeight(height); row:SetHeight(height + 2)
        end
        top = top + row:GetHeight() + 2
    end
    self:ReleaseRows(#entries + 1)
    -- Separate pool: never inherit item selection or skip handlers.
    local theme = Addon.Core.UITheme
    for i, entry in ipairs(gold) do
        local row = root.goldRows[i]
        if not row then
            row = theme:CreateButton(root.content, width, "")
            root.goldRows[i] = row
            row:EnableMouse(false)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
            row.icon:SetSize(16, 16); row.icon:SetPoint("TOPLEFT", 6, -6)
            row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 26, -5)
            row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(true); row.label:SetNonSpaceWrap(true)
            row.review = theme:CreateButton(row, 76, Addon:T("GOLD.review"))
            row.review:SetPoint("TOPRIGHT", -6, -4); row.review:SetHeight(24)
        end
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -top); row:SetWidth(width); row:Show()
        row.label:SetWidth(math.max(1, width - 114)); row.label:SetHeight(0); row:SetText(entry.text)
        local h = math.max(24, row.label:GetStringHeight())
        row.label:SetHeight(h); row:SetHeight(h + 10)
        local quote = entry.quote
        local recheck = entry.recheck
        row.review:SetText(Addon:T(recheck and "GOLD.recheck" or "GOLD.review"))
        row.review:SetEnabled(quote ~= nil or recheck == true)
        row.review:SetState((quote or recheck) and "default" or "disabled")
        row.review:SetScript("OnClick", quote and function() Addon.GoldSend:Begin(quote) end
            or recheck and function() RecheckGold(entry.id) end or nil)
        top = top + row:GetHeight() + 2
    end
    for i = #gold + 1, #root.goldRows do
        root.goldRows[i]:Hide(); root.goldRows[i].review:SetScript("OnClick", nil)
    end
    root.content:SetHeight(top); root.scroll:SetContentHeight(top)
    local label, enabled = c:ButtonState()
    local onlyGold = #gold > 0 and #entries == 0 and not c.owned and #Addon.Compose:GetAttachments() == 0
    if onlyGold or Addon.GoldSend and (Addon.GoldSend.pending or Addon.GoldSend.inFlight) then enabled = false end
    self.action:SetShown(not onlyGold); self.undo:SetShown(not onlyGold)
    local awaitingFaction
    if forever and label == Addon:T("UI.TEXT_0248") then
        local selected = c.scope and c.scope.address and c.scope.value
        for _, issue in ipairs(match.factionIssues or {}) do
            if not selected or Addon.Recipients:Key(issue.rule.recipient) == selected then awaitingFaction = true; break end
        end
    end
    if awaitingFaction then label = Addon:T("RULE.FACTION_PENDING") end
    self.action:SetText(label == Addon:T("UI.TEXT_0614") and Addon:T("RULE.MATCH") or label); self.action:SetEnabled(enabled)
    self.action:SetState(enabled and "default" or "disabled")
    self.undo:SetEnabled((c.owned ~= nil or #Addon.Compose:GetAttachments() > 0) and c.state ~= "sending" and c.state ~= "filling")
    self.undo:SetState(self.undo:IsEnabled() and "default" or "disabled")
    local recipient = SendMailNameEditBox and SendMailNameEditBox:GetText() or ""
    if recipient == "" and c.scope and c.scope.address then recipient = Addon.Compose:NativeRecipient(c.scope.address) end
    self.recipient.value:SetText(recipient ~= "" and Addon.ViewModel:CounterpartLabel(recipient, current) or Addon:T("UI.TEXT_0292"))
    self:Layout()
    local scopedItems = c:ScopeItems()
    local remaining, packets, last, stacks = c.scope and c.scope.address and #scopedItems or #match.items, 0, nil, 0
    for _, item in ipairs(scopedItems) do
        if item.recipient ~= last or stacks >= (ATTACHMENTS_MAX_SEND or 12) then packets = packets + 1; last, stacks = item.recipient, 0 end
        stacks = stacks + 1
    end
    local summary = Addon:T("RULE.STATUS", #Addon.Compose:GetAttachments(), remaining, packets)
    if onlyGold then
        self.status:SetText("")
        Addon.Core.UITheme:ClearTooltip(self.recipient); Addon.Core.UITheme:ClearTooltip(self.action)
    else
        self.status:SetText(awaitingFaction and Addon:T("RULE.FACTION_NEXT") or c.notice or summary)
        Addon.Core.UITheme:BindTooltip(self.recipient, Addon:T("UI.TEXT_0402"), { recipient ~= "" and Addon.ViewModel:Escape(recipient) or Addon:T("UI.TEXT_0292"), c.notice or summary })
        Addon.Core.UITheme:BindTooltip(self.action, label, { summary, recipient ~= "" and (Addon:T("UI.TEXT_0340") .. recipient) or Addon:T("UI.TEXT_0582") })
    end
    Addon.NativeUI:RefreshFavoriteButtons()
    self.refreshing = nil
    if math.abs(width - root.scroll:GetWidth()) > 0.1 then return self:Refresh() end
    return gold
end
function U:DropRule(contact)
    local kind, itemID = GetCursorInfo()
    if kind ~= "item" or not contact then return end
    local address = contact.address
    if ClearCursor then ClearCursor() end
    local allowed, reason = Addon.Recipients:CheckRuleAddress(address)
    if not allowed then
        U:ShowNotice(reason); return
    end
    local item = Addon.SendRules:GetItem(itemID)
    if not item or not item.ready then Addon:Print(Addon:T("UI.TEXT_0458")); return end
    local existing
    for _, rule in ipairs(Addon.SendRules:List()) do
        if rule.kind == "item" and Addon.SendRules:HasItem(rule, item.itemID)
            and Addon.SendRules:RecipientsOverlap(rule.recipient, address) and not next(rule.characters or {}) then
            existing = rule
            if Addon.Recipients:Key(rule.recipient) == Addon.Recipients:Key(address) then break end
        end
    end
    if existing and Addon.Recipients:Key(existing.recipient) == Addon.Recipients:Key(address) then
        local message = Addon:T("UI.TEXT_0517") .. item.name .. " → " .. Addon.Recipients:Label(contact) .. Addon:T("UI.TEXT_0079")
        U:ShowNotice(message); return
    end
    local text = Addon:T("UI.TEXT_0241") .. item.name .. Addon:T("UI.TEXT_0081") .. address .. Addon:T("UI.TEXT_0082")
    if existing then text = text .. Addon:T("UI.TEXT_0072") .. Addon.SendRules:Label(existing) .. Addon:T("UI.TEXT_0651") .. existing.recipient end
    local revision = Addon.db.sendRuleRevision
    Addon.Core.ItemConfirmation:Show({ text = text,
        IsCurrent = function() return Addon.db.sendRuleRevision == revision
            and Addon.Recipients:CheckRuleAddress(address) == true end,
        OnAccept = function()
            local allowed, reason = Addon.Recipients:CheckRuleAddress(address)
            if not allowed then
                U:ShowNotice(reason); return
            end
            local draft = existing and Addon.Copy(existing) or { kind = "item", itemID = item.itemID, enabled = true }
            draft.recipient = address
            local ok, err = Addon.SendRules:Save(draft, existing and existing.id)
            if not ok then Addon:Print(err) end
            Addon.RuleSendController:Scan(); U:Refresh()
        end })
end
function U:Drop(contact)
    if not contact or GetCursorInfo() ~= "item" then return end
    local address = contact.address
    local controller = Addon.RuleSendController
    if controller.owned then self:ShowNotice(Addon:T("RULE.FINISH_LOADED_DRAFT")); return end
    local ok, err = controller:Guard(true)
    if not ok or not controller:DraftEmpty() then self:ShowNotice(err or Addon:T("RULE.FINISH_MANUAL_DRAFT")); return end
    if not ClickSendMailItemButton then Addon:Print(Addon:T("UI.TEXT_0229")); return end
    -- Stage only the exact cursor stack before attempting one player-triggered send.
    local success = pcall(ClickSendMailItemButton, 1)
    if not success or (CursorHasItem and CursorHasItem()) or #Addon.Compose:GetAttachments() ~= 1 then
        Addon:Print(Addon:T("UI.TEXT_0226")); return
    end
    if not Addon.NativeUI:SetMailRecipient(address) then return end
    if Addon.Compose.EnsureSubject then Addon.Compose:EnsureSubject() end
    local button = _G.SendMailMailButton or _G.SendMailSendButton
    if SendMailFrame_Update then SendMailFrame_Update() end
    local click = button and button:GetScript("OnClick")
    if click and button:IsEnabled() then
        Addon.Compose.nextSource = "shortcut-drop"
        local sent = pcall(click, button, "LeftButton")
        Addon.Compose.nextSource = nil
        if Addon.Compose.pendingSend then return end -- Await the result; never issue a second call.
        if sent and #Addon.Compose:GetAttachments() == 0 then return end
    end
    Addon:Print(Addon:T("UI.TEXT_0224"))
end
