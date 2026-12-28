local A = _G.YiboMail
local G, P, C = A.GoldRules, A.GoldPolicy, A.RuleSendController
local Send = {}; A.GoldSend = Send
local function T(key, ...) return A:T("GOLD." .. key, ...) end
local function Money(n) return T("coins", G:Coins(n)) end
local function Refresh() A.RuleSendUI:Refresh() end

-- Core owns the account roster. Never fall back to a contact or a learned faction.
local function MemberError(id, entry, excluded, now)
    if not id:match("^Player%-%d+%-%x%x%x%x%x%x%x%x$") then return "guidFormat" end
    if not entry then return excluded[id] or "noMember" end
    local c = entry.character
    local issue = P.CharacterError(c)
    if issue then return issue end
    local seen = c.lastSeenAt
    if type(seen) ~= "number" or not (seen > 0) then return "noTime" end
    if seen > now then return "future" end
    if now - seen > 86400 then return "tooOld" end
    if c.faction ~= "Alliance" and c.faction ~= "Horde" then return "noFaction" end
end
local function IdentityError(rule, byID, excluded)
    local from, to = byID[rule.senderID], byID[rule.recipientID]
    local ok, now = pcall(GetServerTime)
    if not ok or type(now) ~= "number" or not (now > 0 and now < math.huge) then return T("clock") end
    local issues = {}
    for _, side in ipairs({ "senderID", "recipientID" }) do
        local id = rule[side]
        local issue = MemberError(id, byID[id], excluded, now)
        if issue then issues[#issues + 1] = T("memberIssue", T(side), T(issue)) end
    end
    if #issues > 0 then return table.concat(issues, "\n") end
    if from == to then return T("sameMember") end
    local a, b = from.character, to.character
    if a.id:match("^Player%-(%d+)%-") ~= b.id:match("^Player%-(%d+)%-") then return T("region") end
    if a.id ~= UnitGUID("player") then return T("playerID") end
    local conflict = P.RealmConflict and P.RealmConflict(a, b)
    if conflict then return T("memberIssue", T(conflict), T("realmMetadata")) end
    local read, player = pcall(P.PlayerName)
    if not read or type(player) ~= "string" or player == "" then return T("noPlayerName") end
    if a.name ~= player then return T("playerName") end
    if a.faction ~= UnitFactionGroup("player") then return T("playerFaction") end
    if b.faction ~= a.faction then return T("differentFaction") end
    local found, _, _, _, _, _, name, realm = pcall(GetPlayerInfoByGUID, b.id)
    if not found then return T("lookupFailed") end
    if not name or name == "" then return T("lookupMiss") end
    if name ~= b.name then return T("guid") end
    if not P.ValidRealm(realm, b) then return T("lookupRealm") end
end

-- The template bounds input, not server acceptance.
local function InputLimit()
    local digits = SendMailMoneyGold:GetMaxLetters()
    if digits >= 1 and digits <= P.maxDigits and digits == math.floor(digits)
        and SendMailMoneySilver:GetMaxLetters() == 2 and SendMailMoneyCopper:GetMaxLetters() == 2
        and COPPER_PER_GOLD == 10000 and COPPER_PER_SILVER == 100 then
        return 10 ^ digits * COPPER_PER_GOLD - 1
    end
end
local function PureDraft(expected)
    -- Some Classic check buttons use nil for unchecked. Require the positive radio too.
    local money = GetSendMailMoney()
    if not P.MoneySelected() or GetSendMailCOD() ~= 0 then return "radio" end
    if money ~= 0 and (not expected or money ~= expected.amount) then return "nativeMoney" end
    if GetCursorInfo() ~= nil then return "cursor" end
    if ATTACHMENTS_MAX_SEND ~= 12 then return "items" end
    for i = 1, ATTACHMENTS_MAX_SEND do
        if not P.EmptySlot(i) then return "items" end
    end
    local d = A.Compose:ReadDraftFields()
    if not d.hasBody or d.body ~= "" or P.Body() ~= "" then return "body" end
    if not d.hasRecipient or SendMailNameEditBox:GetText() ~= d.recipient
        or d.recipient ~= (expected and expected.recipient or "") then return "recipientField" end
    if not d.hasSubject or SendMailSubjectEditBox:GetText() ~= d.subject
        or d.subject ~= (expected and expected.subject or "") then return "subjectField" end
    local amount = expected and expected.amount or 0
    if d.copper ~= amount or MoneyInputFrame_GetCopper(SendMailMoney) ~= amount then return "moneyField" end
end
local function Observe(rule, revision, expected, roster)
    if not A.initialized or not A.CLIENT_SUPPORTED or A.Target.id ~= P.target or not A.Compose.hooked
        or not P.Ready() or not C_Timer.After or not SendMailFrameLockSendMail
        or type(MoneyInputFrame_SetCopper) ~= "function" or type(MoneyInputFrame_ResetMoney) ~= "function"
        or type(SendMailFrame_Update) ~= "function" or type(SendMailFrame_CanSend) ~= "function" then return nil, "unavailable" end
    if not A.RuleSendUI.active or not SendMailFrame:IsVisible() or SendMailFrame.sendMode == "reply" then return nil, "pane" end
    local idle, reason = C:Guard(false, true)
    if not idle then return nil, "busy", reason end
    if C.owned or C.packet or C.sendTicket then return nil, "packet" end
    if C_Mail.IsCommandPending() ~= false then return nil, "command" end
    roster = roster or G:ReviewRoster()
    if roster.unavailable then return nil, "stale", T("noRoster") end
    local byID = roster.byID
    local issue = IdentityError(rule, byID, roster.excluded)
    if issue then return nil, "stale", issue end
    local field = PureDraft(expected)
    if field then return nil, "draft", T(field) end
    local facts = { balance = GetMoney(), postage = GetSendMailPrice(), limit = InputLimit() }
    if facts.postage == 0 then return nil, "postage" end
    local q, err, reason = G:Preview(rule, facts, byID)
    if not q then return nil, err, reason end
    q.id, q.revision, q.subject = rule.id, revision, A:T("UI.TEXT_0617")
    if not q.subject:match("%S") then return nil, "draft", T("subjectField") end
    q.from, q.to = byID[q.senderID].label, byID[q.recipientID].label
    -- Pin even optional directory metadata across review and submission.
    q.senderRealm = byID[q.senderID].character.realm or ""
    q.recipientRealm = byID[q.recipientID].character.realm or ""
    q.senderSeen, q.recipientSeen = byID[q.senderID].character.lastSeenAt, byID[q.recipientID].character.lastSeenAt
    return q
end
function Send:Quote(rule, revision, expected, roster)
    if A.db.goldAttempt ~= nil then return nil, self.inFlight and "sending" or "unknown" end
    local ok, q, why, detail = pcall(Observe, rule, revision, expected, roster)
    if not ok then return nil, "unavailable" end
    return q, why, detail
end
local changes = { balance = "cashChanged", postage = "feeChanged", limit = "limitChanged",
    senderSeen = "seen", recipientSeen = "seen", subject = "subjectField", revision = "store",
    mode = "store", copper = "store" }
local function Current(q, filled)
    local rules, _, revision = G:List()
    for _, rule in ipairs(rules) do
        if rule.id == q.id then
            if revision ~= q.revision then return false, T("store") end
            local fresh, why, detail = Send:Quote(rule, revision, filled and q)
            if not fresh then return false, detail or T(why) end
            -- Report the input that changed before comparing derived amounts.
            for k, key in pairs(changes) do if fresh[k] ~= q[k] then return false, T(key) end end
            for k, v in pairs(q) do if fresh[k] ~= v then return false, T("stale") end end
            return true
        end
    end
    return false, T("store")
end
-- Clear only fields filled by this ticket, never clear attachments, body or manual edits.
local function ReleaseDraft(ticket)
    local q = ticket.quote
    if ticket.wroteMoney and MoneyInputFrame_GetCopper(SendMailMoney) == ticket.wroteMoney then
        MoneyInputFrame_ResetMoney(SendMailMoney)
    end
    if MoneyInputFrame_GetCopper(SendMailMoney) ~= 0 then Send.residual = true end
    if SendMailNameEditBox:GetText() == q.recipient then SendMailNameEditBox:SetText("") end
    if ticket.wroteSubject and SendMailSubjectEditBox:GetText() == q.subject then SendMailSubjectEditBox:SetText("") end
end
local function Stop(ticket)
    if ticket.filled then
        ticket.filled = nil
        if not pcall(ReleaseDraft, ticket) then Send.residual = true end
    end
    if Send.pending == ticket then
        Send.pending = nil
        if ticket.handle then ticket.handle:Cancel() end
    end
    if Send.inFlight == ticket then
        Send.inFlight = nil
        if A.db.goldAttempt and ticket.mail and ticket.mail == A.Compose.pendingSend then
            -- A later generic success must not promote an uncertain attempt to in-transit.
            A.Compose.pendingSend = nil
            A:AddHistory(ticket.mail.characterID, ticket.mail)
        end
    end
    Refresh()
end
local function Submit(ticket)
    local q = ticket.quote
    local valid, reason = Current(q)
    if not valid then return false, reason end
    if Send.pending ~= ticket then return false, T("expired") end
    ticket.stage = "writeText"
    ticket.filled = true
    A.Compose:WriteDraftFields({ recipient = q.recipient })
    if Send.pending ~= ticket then return false, T("expired") end
    if SendMailSubjectEditBox:GetText() ~= "" then return false, T("subjectField") end
    ticket.wroteSubject = true
    A.Compose:WriteDraftFields({ subject = q.subject })
    if Send.pending ~= ticket then return false, T("expired") end
    if MoneyInputFrame_GetCopper(SendMailMoney) ~= 0 then return false, T("moneyField") end
    ticket.stage = "writeMoney"
    ticket.wroteMoney = q.amount
    local written = pcall(MoneyInputFrame_SetCopper, SendMailMoney, q.amount)
    local actual = MoneyInputFrame_GetCopper(SendMailMoney)
    if P.clearTruncated then ticket.wroteMoney = actual end
    if not written or actual ~= q.amount then return false, T("moneyField") end
    ticket.stage = "readback"
    valid, reason = Current(q, true)
    if not valid then return false, reason end
    if Send.pending ~= ticket then return false, T("expired") end
    ticket.stage = "button"
    if not P.ButtonCurrent() then return false, T("handler") end
    -- Like PrepareSendAction, refresh synchronously inside the player's acceptance.
    -- Update ends in CanSend, but can also edit the draft and run hooks.
    SendMailFrame_Update()
    if Send.pending ~= ticket then return false, T("expired") end
    valid, reason = Current(q, true)
    if not valid then return false, reason end
    if Send.pending ~= ticket then return false, T("expired") end
    if not P.ButtonCurrent() then return false, T("handler") end
    if not SendMailMailButton:IsEnabled() then return false, T("disabled") end
    -- Persist before the native call, even if the handler throws or the UI reloads.
    local attempt = A.Copy(q)
    attempt.senderRealm, attempt.recipientRealm = nil, nil
    A.db.goldAttempt = attempt
    A.db.goldAttempt.attemptedAt = GetServerTime()
    ticket.lock = A.db.goldAttempt
    Send.pending, Send.inFlight = nil, ticket
    C_Timer.After(60, function() if Send.inFlight == ticket then Stop(ticket) end end)
    P.Click(ticket)
    return ticket.mail ~= nil and not ticket.ambiguous
end
local function Accept(ticket)
    if Send.pending ~= ticket or ticket.used then return end
    ticket.used = true
    ticket.stage = "accept"
    local ok, submitted, reason = pcall(Submit, ticket)
    if not ok or not submitted then
        Stop(ticket)
        A:Print(A.db.goldAttempt and T("unknown") or T("failed", T(ticket.stage), ok and reason or T("unavailable")))
    end
    Refresh()
end
function Send:Begin(q)
    if self.reviewing or not q or self.pending or self.inFlight or A.db.goldAttempt ~= nil then return end
    self.reviewing = true
    local ok, valid, reason = pcall(Current, q)
    self.reviewing = nil
    if not ok or self.pending or self.inFlight or A.db.goldAttempt ~= nil then return end
    if not valid then A:Print(T("failed", T("before"), reason)); Refresh(); return end
    local ticket = { quote = q }; self.pending = ticket
    C_Timer.After(30, function() if Send.pending == ticket then Stop(ticket) end end)
    ticket.handle = A.Core.ItemConfirmation:Show({
        text = T("confirm", q.from, q.to, T(q.mode), Money(q.copper), Money(q.amount), Money(q.postage), Money(q.balance), Money(q.remaining)),
        IsCurrent = function() return Send.pending == ticket end,
        OnAccept = function() Accept(ticket) end,
        OnCancel = function() if Send.pending == ticket then Stop(ticket) end end,
    })
    if not ticket.handle then Stop(ticket) end
    Refresh()
end
function Send:OnEvent(event)
    if event == "MAIL_CLOSED" then self.residual = nil end
    local ticket = self.inFlight or self.pending
    if not ticket then return end
    if event == "MAIL_SEND_SUCCESS" then
        local m, q = ticket.mail, ticket.quote
        local ok, balance = pcall(GetMoney)
        if self.inFlight == ticket and not ticket.ambiguous and ticket.lock == A.db.goldAttempt
            and ok and balance == q.remaining and m and m == A.Compose.pendingSend and m.characterID == q.senderID
            and m.recipient == q.recipient and m.subject == q.subject and m.copper == q.amount
            and not m.cod and #m.attachments == 0 then
            A.db.goldAttempt = nil
        end
        Stop(ticket)
    elseif event == "UI_ERROR_MESSAGE" or event == "MAIL_CLOSED" or event == "MAIL_SHOW" or event == "MAIL_FAILED" or event == "ADDON_ACTION_BLOCKED"
        or event == "SECURE_TRANSFER_CANCEL" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEAVING_WORLD" then
        Stop(ticket)
    end
end
