local _, Addon = ...
-- "已保存" tab: list saved plans with load, rename (Core basic input; a plan
-- name is the only text the player types) and delete (confirmation). Rows
-- referencing deleted characters say so instead of dropping them.
local W = Addon.Widgets
local Saved = {}
Addon.SavedList = Saved

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local ROW_H = 44

local function CreateRow(parent)
    local theme = Theme()
    local row = W.Panel(parent, W.Colors().row, W.Colors().soft)
    row:SetHeight(ROW_H)
    row.name = W.Text(row, theme.Font.body)
    row.name:SetPoint("TOPLEFT", 12, -5)
    row.meta = W.Text(row, theme.Font.meta, theme.Colors.muted)
    row.meta:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
    row.tag = W.Badge(row)
    row.load = W.Button(row, T("load"), "primary")
    row.rename = W.Button(row, T("rename"))
    row.delete = W.Button(row, T("delete"), "danger")
    row.apply = W.Button(row, T("renameApply"), "primary")
    row.input = theme:CreateInput(row, { width = 220, height = theme.Size.standard, maxLetters = 40 })
    for _, button in ipairs({ row.load, row.rename, row.delete, row.apply }) do button:SetHeight(theme.Size.standard) end
    return row
end

function Saved.Create(parent)
    local theme = Theme()
    local view = CreateFrame("Frame", nil, parent)
    view.scroll = theme:CreateScrollFrame(view)
    view.list = CreateFrame("Frame", nil, view.scroll)
    view.scroll:SetScrollChild(view.list)
    view.rows = W.Pool(view.list, CreateRow)
    view.empty = W.Text(view, theme.Font.body, theme.Colors.muted)
    view.empty:SetWordWrap(true)
    return view
end

local function Missing(plan)
    local count = 0
    for _, char in ipairs(type(plan) == "table" and type(plan.characters) == "table" and plan.characters or {}) do
        if char.existing and (char.missing or not Addon.core.Characters:Get(char.key, { identityOnly = true })) then
            count = count + 1
        end
    end
    return count
end

local function Stamp(value)
    value = tonumber(value)
    if not value or not date then return "" end
    return date("%Y-%m-%d %H:%M", value)
end

function Saved.Render(view, width, height)
    local theme, S = Theme(), Addon.Session
    view:SetSize(width, height)
    view.scroll:ClearAllPoints()
    view.scroll:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    view.scroll:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -16, 0)
    local listWidth = width - 20
    view.list:SetWidth(listWidth)
    local list = Addon.Data.ListPlans(Addon.db)
    view.empty:SetShown(#list == 0)
    view.rows:Begin()
    if #list == 0 then
        view.empty:SetText(T("savedEmpty"))
        view.empty:ClearAllPoints(); view.empty:SetPoint("TOPLEFT", view, "TOPLEFT", 12, -12); view.empty:SetSize(width - 24, 40)
        view.scroll:SetContentHeight(0)
        return
    end
    local busy = S.IsSolving()
    local y = 0
    for _, item in ipairs(list) do
        local id, entry = item.id, item.entry
        local row = view.rows:Take()
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", view.list, "TOPLEFT", 0, -y); row:SetWidth(listWidth)
        local renaming = Saved.renaming == id
        local right = listWidth - 10
        local function PlaceButton(button, label)
            local w = W.FitButton(button, label)
            button:ClearAllPoints(); button:SetPoint("RIGHT", row, "RIGHT", -(listWidth - right), 0)
            right = right - w - 6
            button:Show()
        end
        row.load:Hide(); row.rename:Hide(); row.delete:Hide(); row.apply:Hide(); row.input:Hide()
        if renaming then
            PlaceButton(row.apply, T("renameApply"))
            row.apply:SetScript("OnClick", function()
                if S.Rename(id, row.input:GetText()) then Saved.renaming = nil end
                Addon.Notify()
            end)
        else
            PlaceButton(row.delete, T("delete"))
            row.delete:SetScript("OnClick", function()
                W.Confirm("YIBO_ROSTER_DELETE_PLAN", T("confirmDelete", entry.name or id), function() S.Delete(id) end)
            end)
            PlaceButton(row.rename, T("rename"))
            row.rename:SetScript("OnClick", function()
                Saved.renaming = id
                row.input:SetValue(entry.name or "")
                Addon.Notify()
            end)
            PlaceButton(row.load, T("load"))
            W.SetEnabled(row.load, not busy)
            row.load:SetScript("OnClick", function()
                if S.Load(id) and Addon.Page then Addon.Page.SelectTab("plan") end
            end)
        end
        local plan = entry.plan
        local count = type(plan) == "table" and type(plan.characters) == "table" and #plan.characters or 0
        local meta = T("savedMeta", count, Stamp(entry.updatedAt))
        local missing = Missing(plan)
        if missing > 0 then meta = meta .. " · " .. T("missingInPlan", missing) end
        row.meta:SetText(meta); row.meta:SetWidth(math.max(40, right - 12))
        if renaming then
            row.name:Hide()
            row.input:ClearAllPoints(); row.input:SetPoint("LEFT", row, "LEFT", 10, 0)
            row.input:SetWidth(math.max(80, math.min(320, right - 16)))
            row.input:Show()
            row.meta:Hide()
        else
            row.name:Show(); row.meta:Show()
            row.name:SetText(entry.name or T("savedUnreadable"))
            local nameWidth = W.Measure(theme.Font.body, row.name:GetText())
            local tagWidth = 0
            row.tag:Hide()
            if S.state.planID == id then
                tagWidth = row.tag:Set(T("currentTag"), "new") + 8
                row.tag:ClearAllPoints(); row.tag:SetPoint("LEFT", row.name, "RIGHT", 8, 0); row.tag:Show()
            end
            row.name:SetWidth(math.max(20, math.min(nameWidth, right - 16 - tagWidth)))
        end
        y = y + ROW_H + 6
    end
    view.list:SetHeight(y)
    view.scroll:SetContentHeight(y)
end
