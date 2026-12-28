local A = _G.YiboMail
local G, S = A.GoldRules, A.SendRulesSettings
local UI = {}; A.GoldSettings = UI
local function T(key, ...) return A:T("GOLD." .. key, ...) end
local function Money(value) return T("coins", G:Coins(value)) end
local function Place(c, x, y, w, h)
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -y); c:SetWidth(w); c:SetHeight(h)
end
local function Line(c, text, y, w, x)
    Place(c, x or 12, y, w, 0); c:SetWordWrap(true); c:SetText(text)
    local height = math.max(22, c:GetStringHeight()); c:SetHeight(height)
    return y + height + 6
end
local function Name(byID, id)
    return byID[id] and byID[id].label or (id and T("missing", A.Recipients:Escape(id)) or T("choose"))
end
local function Summary(rule, byID)
    return T("summary", rule.id, Name(byID, rule.senderID), Name(byID, rule.recipientID), T(rule.mode), Money(rule.copper))
end
local function Find(id)
    local rules, _, revision = G:List()
    for _, r in ipairs(rules) do if r.id == id then return r, revision end end
    return nil, revision
end
function UI:Load(id, notice)
    local rule, revision = Find(id)
    self.deleted = nil
    self.draft = rule or { mode = "fixed" }
    self.revision, self.notice, self.changed = revision, notice, nil
    self.parts = rule and { G:Coins(rule.copper) } or { "", "", "" }
end
function UI:Select(id)
    local function Load() UI:Load(id); S:Refresh() end
    if not self.changed then return Load() end
    A.Core.ItemConfirmation:Show({ text = T("discard"), OnAccept = Load })
end
local function Change(key, value)
    UI.draft[key], UI.changed, UI.notice = value, true, nil
    if key == "senderID" and value == UI.draft.recipientID then UI.draft.recipientID = nil end
    S:Refresh()
end
local units = { "gold", "silver", "copper" }
local function Review(d, byID)
    local _, why, reason, balance = G:ReadPreview(d, byID)
    local valid = why ~= "identity" and why ~= "amount" and why ~= "store"
    local lines = { T("routeLabel", Name(byID, d.senderID), Name(byID, d.recipientID)) }
    if valid then lines[#lines + 1] = T(d.mode .. "Plan", Money(d.copper)) end
    if balance then
        lines[#lines + 1] = T("cash", Money(balance))
        if valid and balance < d.copper then lines[#lines + 1] = T("short")
        elseif valid and d.mode == "reserve" then lines[#lines + 1] = T("beforeFee", Money(balance - d.copper)) end
    end
    if why and why ~= "postage" then lines[#lines + 1] = reason or T(why) end
    return table.concat(lines, "\n"), valid
end
function UI:MailboxRows(current)
    local rows, roster = {}
    if not current or not A.db.goldRules or current.id ~= A.Core.Characters:GetCurrentID() then return rows end
    local rules, err, revision = G:List()
    if err then return { { text = T(err) } } end
    for _, rule in ipairs(rules) do
        if rule.senderID == current.id then
            roster = roster or G:ReviewRoster()
            local q, why, detail = nil, "lock"
            if A.GoldSend then
                if A.GoldSend.pending then
                    why = "waiting"
                else
                    -- Show the same directory checks as Begin, including after a failed review.
                    q, why, detail = A.GoldSend:Quote(rule, revision, nil, roster)
                end
            end
            local status = q and T("ready", Money(q.amount), Money(q.postage)) or detail or T(why)
            if why == "draft" and detail then status = detail .. " " .. T("draft") end
            if why == "route" and detail then status = detail .. " " .. T("route") end
            local target = roster.byID[rule.recipientID]
            local text = rule.id .. " · " .. T("row", target and target.label or T("recipientID"), T(rule.mode), Money(rule.copper))
            rows[#rows + 1] = { id = rule.id, text = text .. "\n" .. status, status = status,
                quote = q, recheck = why == "stale" or why == "draft" }
        end
    end
    return rows
end
local function RefreshMailbox()
    if A.RuleSendUI and A.RuleSendUI.active then A.RuleSendUI:Refresh() end
end
local function Create(parent)
    local t, p = A.Core.UITheme, CreateFrame("Frame", nil, parent)
    parent.goldPanel = p
    for _, key in ipairs({ "savedRules", "senderID", "recipientID", "mode", "amount", "gold", "silver", "copper", "preview", "status", "lock" }) do
        p[key .. "Label"] = t:CreateText(p, t.Font.body, key == "lock" and t.Colors.warning or t.Colors.text, "LEFT")
    end
    for _, key in ipairs({ "savedRules", "senderID", "recipientID", "mode" }) do
        local field = key
        p[key] = t:CreateDropdown(p, 240, {}); p[key]:SetMenuPageSize(7)
        p[key]:SetOnValueChanged(function(v)
            if field == "savedRules" then UI:Select(v) else Change(field, v) end
        end)
    end
    for index, key in ipairs(units) do
        local part = index
        -- Validate the full paste, not a numeric edit box's truncated prefix.
        p[key] = t:CreateInput(p, { placeholder = "0", OnChanged = function(text)
            if UI.parts[part] == text then return end
            UI.parts[part] = text
            Change("copper", G:ParseCoins(unpack(UI.parts)))
        end })
    end
    p:RegisterEvent("PLAYER_MONEY")
    p:SetScript("OnEvent", function() if p:IsVisible() then S:Refresh() end end)
    p.new = t:CreateButton(p, 130, T("new")); p.new:SetScript("OnClick", function() UI:Select() end)
    p.save = t:CreateButton(p, 130, T("save"), "primary")
    p.copy = t:CreateButton(p, 148, T("copy"))
    local function Save(copy)
        local draft = A.Copy(UI.draft)
        if copy then
            if not draft.id then return end
            draft.id = nil
        end
        local id, err = G:Save(draft, UI.revision)
        if id then UI:Load(id, draft.id and "updated" or "saved"); RefreshMailbox() else UI.notice = err end
        S:Refresh()
    end
    p.save:SetScript("OnClick", function() Save(false) end)
    p.copy:SetScript("OnClick", function() Save(true) end)
    return p
end
function UI:Render(parent, width)
    local p = parent.goldPanel or Create(parent)
    if not self.draft then self:Load() end
    local d, w, y = self.draft, width - 24, 8
    local rules, err, revision = G:List()
    local roster, byID = G:Roster()
    local options = { savedRules = { { label = T("new"), disabled = true } }, senderID = {}, recipientID = {},
        mode = { { value = "fixed", label = T("fixed") }, { value = "reserve", label = T("reserve") } } }
    for _, rule in ipairs(rules) do
        table.insert(options.savedRules, { value = rule.id, label = rule.id .. " · " .. Name(byID, rule.recipientID) .. " · " .. T(rule.mode) })
    end
    for _, key in ipairs({ "senderID", "recipientID" }) do
        if not byID[d[key]] then table.insert(options[key], { label = Name(byID, d[key]), value = d[key], disabled = true }) end
        for _, c in ipairs(roster) do
            if key == "senderID" or c.id ~= d.senderID then table.insert(options[key], { value = c.id, label = c.label }) end
        end
    end
    local wide = w >= 740
    local editor = math.min(w, wide and 404 or 460)
    local indent = editor >= 366 and 106 or 0
    for _, key in ipairs({ "savedRules", "senderID", "recipientID", "mode", "amount" }) do
        local label = p[key .. "Label"]; label:SetText(T(key == "amount" and "amountLabel" or key))
        Place(label, 12, y, indent > 0 and indent - 6 or editor, 24)
        if indent == 0 then y = y + 24 end
        local x, space = 12 + indent, editor - indent
        if options[key] then
            local c = p[key]
            Place(c, x, y, key == "mode" and math.min(space, 180) or space, 28)
            c:SetOptions(options[key]); c:SetValue(key == "savedRules" and d.id or d[key])
        else
            for index, unit in ipairs(units) do
                local input, suffix = p[unit], p[unit .. "Label"]
                local size = index == 1 and math.min(134, space - 146) or 40
                Place(input, x, y, size, 28); input:SetValue(self.parts[index])
                Place(suffix, x + size + 3, y, 18, 28); suffix:SetText(T(unit))
                x = x + size + 22
            end
        end
        y = y + 34
    end
    local preview, valid = Review(d, byID)
    local stale = err or self.revision ~= revision
    p.save:SetEnabled(valid and not stale)
    p.save:SetText(T(d.id and "update" or "save"))
    p.copy:SetShown(d.id ~= nil); p.copy:SetEnabled(d.id ~= nil and valid and not stale)
    Place(p.new, 12, y, 84, 28); Place(p.save, 104, y, 128, 28)
    if d.id then
        if editor < 376 then y = y + 34 end
        Place(p.copy, editor < 376 and 12 or 240, y, 148, 28)
    end
    y = y + 38
    local x = wide and editor + 40 or 12
    local right = math.min(460, w - x + 12)
    local guide = A.Recipients.hasRealms and "guide" or "doubleGuide"
    local top = Line(p.lockLabel, T(A.GoldSend and (A.db.goldAttempt and "unknown" or guide) or "lock"), wide and 8 or y, right, x)
    top = Line(p.previewLabel, preview, top + 4, right, x)
    local status = stale and "store" or self.notice
    local result = status and T(status, d.id) or ""
    if d.id and not status then result = T("editing", d.id) end
    top = Line(p.statusLabel, result, top, right, x)
    y = math.max(y, top)
    Place(p, 0, S.contentTop, width, y); p:Show(); return y
end
function UI:RenderDelete(cache, width)
    local rule, revision = Find(self.draft and self.draft.id)
    local t, y = A.Core.UITheme, cache:GetHeight()
    if not cache.goldDelete then
        cache.goldTarget = t:CreateText(cache, t.Font.body, t.Colors.warning, "LEFT")
        cache.goldDelete = t:CreateButton(cache, 210, T("delete"), "danger")
    end
    local _, byID = G:Roster()
    local summary = rule and Summary(rule, byID)
    y = Line(cache.goldTarget, summary or T(self.deleted and "deleted" or "selectDelete"), y, width - 24)
    Place(cache.goldDelete, 12, y, 210, 30); cache.goldDelete:SetEnabled(rule ~= nil); cache:SetHeight(y + 42)
    cache.goldDelete:SetScript("OnClick", function()
        if not rule then return end
        local function Current()
            local saved, rev = Find(UI.draft.id)
            local _, roster = G:Roster()
            return S.tab == "cache" and rev == revision and saved and saved.id == rule.id and Summary(saved, roster) == summary
        end
        A.Core.ItemConfirmation:Show({ text = T("confirmDelete", summary), IsCurrent = Current, OnAccept = function()
            if Current() and G:Delete(rule.id, revision) then UI:Load(); UI.deleted = true; RefreshMailbox(); S:Refresh() end
        end })
    end)
end
