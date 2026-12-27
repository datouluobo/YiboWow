local A = _G.YiboMail
local G, S = A.GoldRules, A.SendRulesSettings
local UI = {}; A.GoldSettings = UI
local function T(key, ...) return A:T("GOLD." .. key, ...) end
local function Money(value) return A.ViewModel:Money(value) end
local function Place(c, x, y, w, h)
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -y); c:SetWidth(w); c:SetHeight(h)
end
local function Line(c, text, y, w)
    Place(c, 12, y, w, 0); c:SetWordWrap(true); c:SetText(text)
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
    self.text = rule and string.format("%.0f", rule.copper) or ""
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
local function Create(parent)
    local t, p = A.Core.UITheme, CreateFrame("Frame", nil, parent)
    parent.goldPanel = p
    for _, key in ipairs({ "savedRules", "senderID", "recipientID", "mode", "amountLabel", "preview", "status", "lock", "help" }) do
        p[key .. "Label"] = t:CreateText(p, t.Font.body, key == "lock" and t.Colors.warning or t.Colors.text, "LEFT")
    end
    for _, key in ipairs({ "savedRules", "senderID", "recipientID", "mode" }) do
        local field = key
        p[key] = t:CreateDropdown(p, 240, {}); p[key]:SetMenuPageSize(7)
        p[key]:SetOnValueChanged(function(v)
            if field == "savedRules" then UI:Select(v) else Change(field, v) end
        end)
    end
    p.amount = t:CreateInput(p, { placeholder = T("example"), OnChanged = function(text)
        if UI.text == text then return end
        UI.text = text; Change("copper", G:Parse(text))
    end })
    p.new = t:CreateButton(p, 130, T("new")); p.new:SetScript("OnClick", function() UI:Select() end)
    p.refresh = t:CreateButton(p, 130, T("refresh")); p.refresh:SetScript("OnClick", function() S:Refresh() end)
    p.save = t:CreateButton(p, 130, T("save"), "primary")
    p.save:SetScript("OnClick", function()
        local id, err = G:Save(UI.draft, UI.revision)
        if id then UI:Load(id, "saved") else UI.notice = err end
        S:Refresh()
    end)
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
        table.insert(options.savedRules, { value = rule.id, label = Summary(rule, byID) })
    end
    for _, key in ipairs({ "senderID", "recipientID" }) do
        if not byID[d[key]] then table.insert(options[key], { label = Name(byID, d[key]), value = d[key], disabled = true }) end
        for _, c in ipairs(roster) do
            if key == "senderID" or c.id ~= d.senderID then table.insert(options[key], { value = c.id, label = c.label }) end
        end
    end
    y = Line(p.lockLabel, T("lock"), y, w)
    for _, key in ipairs({ "savedRules", "senderID", "recipientID", "mode", "amountLabel" }) do
        local c = key == "amountLabel" and p.amount or p[key]
        local label = p[key .. "Label"]; label:SetText(T(key))
        local x = w >= 480 and 156 or 0
        Place(label, 12, y, x > 0 and x - 6 or w, 26)
        if x == 0 then y = y + 26 end
        Place(c, 12 + x, y, w - x, 28); y = y + 36
        if options[key] then
            c:SetOptions(options[key]); c:SetValue(key == "savedRules" and d.id or d[key])
        elseif c:GetText() ~= self.text then c:SetValue(self.text) end
    end
    local quote, why, reason, balance = G:ReadPreview(d)
    local stale = err or self.revision ~= revision
    local valid = not stale and why ~= "amount" and why ~= "identity"
    local preview = T("routeLabel", Name(byID, d.senderID), Name(byID, d.recipientID))
    if balance ~= nil then preview = preview .. "\n" .. T("cash", Money(balance)) end
    if valid then preview = preview .. "\n" .. T(d.mode .. "Plan", Money(d.copper)) end
    if quote then preview = preview .. "\n" .. T("quote", Money(quote.amount), Money(quote.postage), Money(quote.remaining)) end
    y = Line(p.previewLabel, preview, y, w)
    local status = stale and T("store") or reason or (why and T(why)) or ""
    if self.notice then status = T(self.notice) .. "  " .. status end
    y = Line(p.statusLabel, status, y, w)
    p.save:SetEnabled(valid)
    local size = math.floor((w - 16) / 3)
    for i, c in ipairs({ p.new, p.refresh, p.save }) do Place(c, 12 + (i - 1) * (size + 8), y, size, 30) end
    y = Line(p.helpLabel, T("help"), y + 40, w)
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
            if Current() and G:Delete(rule.id, revision) then UI:Load(); UI.deleted = true; S:Refresh() end
        end })
    end)
end
