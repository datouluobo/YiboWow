-- Settings page in the Core settings workbench (Docs/06). Uses only the
-- widgets the workbench host hands over plus Core.UITheme.
local Addon = _G.YiboUI
local Settings = {}
Addon.Settings = Settings

local CLEAR_POPUP = "YIBOUI_CLEAR_DATA"
local INSET, GAP = 12, 4
local ROW_HEIGHT, TOUCH_HEIGHT = 30, 18

local function Name(adapter) return Addon:T(adapter.nameKey) end

local function Reload()
    if C_UI and C_UI.Reload then C_UI.Reload() elseif ReloadUI then ReloadUI() end
end

-- outcomes = { { id, op, result, extra }, ... } -> one chat line per kind.
function Settings:ReportOutcomes(outcomes)
    local groups = { applied = {}, reverted = {}, reload = {}, queued = {} }
    local lines = {}
    for _, outcome in ipairs(outcomes) do
        local name = Name(Addon.Registry:Get(outcome.id))
        local result, extra = outcome[1], outcome[2]
        if result == nil then
            lines[#lines + 1] = Addon:T("RESULT.FAILED", name, tostring(extra))
        elseif result == "queued" then
            groups.queued[#groups.queued + 1] = name
        elseif result ~= "skipped" then
            local list = (outcome.op == "apply" or outcome.op == "reapply") and groups.applied or groups.reverted
            list[#list + 1] = name
            if result == "reload" then groups.reload[#groups.reload + 1] = name end
            if type(extra) == "number" and extra > 0 then lines[#lines + 1] = Addon:T("RESULT.KEPT", name, extra) end
        end
    end
    local separator = Addon:T("SETTINGS.LIST_SEPARATOR")
    local summary = {}
    if #groups.applied > 0 then summary[#summary + 1] = Addon:T("RESULT.APPLIED", table.concat(groups.applied, separator)) end
    if #groups.reverted > 0 then summary[#summary + 1] = Addon:T("RESULT.REVERTED", table.concat(groups.reverted, separator)) end
    if #groups.reload > 0 then summary[#summary + 1] = Addon:T("RESULT.RELOAD", table.concat(groups.reload, separator)) end
    if #groups.queued > 0 then summary[#summary + 1] = Addon:T("RESULT.QUEUED", table.concat(groups.queued, separator)) end
    if #summary > 0 then Addon:Print(table.concat(summary, " ")) end
    for _, line in ipairs(lines) do Addon:Print(line) end
    if #summary == 0 and #lines == 0 then Addon:Print(Addon:T("RESULT.NOTHING")) end
    self:Repaint()
end

-- ids = list of adapter ids, op = "apply" | "revert".
function Settings:Run(ids, op)
    local outcomes = {}
    for _, id in ipairs(ids) do
        local result, extra = Addon.Registry:Request(id, op)
        outcomes[#outcomes + 1] = { id = id, op = op, result, extra }
    end
    self:ReportOutcomes(outcomes)
end

function Settings:Select(wanted)
    local ids = {}
    for _, adapter in ipairs(Addon.Registry:List()) do
        if Addon.Registry:GetStatus(adapter.id) == wanted then ids[#ids + 1] = adapter.id end
    end
    return ids
end

function Settings:ClearData()
    local ids = {}
    for _, adapter in ipairs(Addon.Registry:List()) do
        if Addon.db.applied[adapter.id] then ids[#ids + 1] = adapter.id end
    end
    for _, id in ipairs(ids) do
        if not Addon.Registry:Run(id, "revert") then
            Addon:Print(Addon:T("RESULT.CLEAR_BLOCKED", Name(Addon.Registry:Get(id))))
            self:Repaint()
            return
        end
    end
    local db = Addon.db
    for key in pairs(db) do if key ~= "schema" and key ~= "target" then db[key] = nil end end
    db.applied, db.backup, db.written = {}, {}, {}
    Addon.Registry.queue, Addon.Registry.reload = {}, {}
    self.pendingBarColor = nil
    Addon.Style:SetJadeLevel(nil)
    Addon:Print(Addon:T("RESULT.CLEARED"))
    self:Repaint()
end

function Settings:SetPanelPreset(id)
    Addon.db.panelPreset = Addon.Style:SetPanelPreset(id).id
    local outcomes, err = Addon.Registry:Reapply()
    if not outcomes then
        Addon:Print(Addon:T("RESULT.PANEL_COMBAT"))
    else
        Addon:Print(Addon:T("RESULT.PANEL", Addon:T("PANEL." .. Addon.db.panelPreset)))
        for _, outcome in ipairs(outcomes) do
            if outcome[1] == nil then Addon:Print(Addon:T("RESULT.FAILED", Name(Addon.Registry:Get(outcome.id)), tostring(outcome[2]))) end
        end
    end
    self:Repaint()
end

function Settings:SetJadeLevel(level)
    if InCombatLockdown and InCombatLockdown() then
        Addon:Print(Addon:T("RESULT.JADE_COMBAT"))
        return
    end
    Addon.db.jadeLevel = Addon.Style:SetJadeLevel(level)
    Addon:Print(Addon:T("RESULT.JADE", Addon:T("JADE." .. Addon.db.jadeLevel)))
    for _, outcome in ipairs(Addon.Registry:UpgradeApplied(true)) do
        local name = Name(Addon.Registry:Get(outcome.id))
        if not outcome[1] then Addon:Print(Addon:T("RESULT.FAILED", name, tostring(outcome[2])))
        elseif outcome[1] == "reload" then Addon:Print(Addon:T("RESULT.RELOAD", name)) end
    end
    self:Repaint()
end

function Settings:RefreshBarColor()
    self.pendingBarColor = nil
    local reg = Addon.Registry
    local adapter = reg:Get("details")
    if not Addon.db.applied.details then
        Addon:Print(Addon:T("RESULT.BARCOLOR_OFF"))
    elseif InCombatLockdown and InCombatLockdown() then
        -- Separate flag: never replace a pending apply/revert for Details.
        self.pendingBarColor = true
        reg:EnsureCombatFrame()
        reg.combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        Addon:Print(Addon:T("RESULT.BARCOLOR_COMBAT"))
    elseif reg:Detect(adapter) ~= "ok" then
        Addon:Print(Addon:T("RESULT.BARCOLOR_UNAVAILABLE"))
    else
        local ok, count = pcall(adapter.RefreshBarColor, adapter, Addon.Style)
        if not ok then Addon:Print(Addon:T("RESULT.FAILED", Name(adapter), tostring(count)))
        elseif count == 0 then Addon:Print(Addon:T("RESULT.BARCOLOR_EMPTY"))
        else Addon:Print(Addon:T("RESULT.BARCOLOR", Addon:T("BARCOLOR." .. Addon.db.barColorMode), count)) end
    end
end

function Settings:SetBarColorMode(mode)
    Addon.db.barColorMode = Addon.Style:SetBarColorMode(mode)
    self:RefreshBarColor()
    self:Repaint()
end

function Settings:Repaint()
    local panel = self.panel
    if panel and panel.host and panel.host.refreshPanel then panel.host.refreshPanel() end
end

local function EnsurePopup()
    if not StaticPopupDialogs or StaticPopupDialogs[CLEAR_POPUP] then return end
    StaticPopupDialogs[CLEAR_POPUP] = {
        text = Addon:T("SETTINGS.CLEAR_CONFIRM"), button1 = Addon:T("ACTION.CONFIRM"), button2 = Addon:T("ACTION.CANCEL"),
        timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function() Settings:ClearData() end,
    }
end

local function Text(parent, size, color)
    local text = Addon.Core.UITheme:CreateText(parent, size, color, "LEFT")
    if text.SetNonSpaceWrap then text:SetNonSpaceWrap(true) end
    return text
end

local function BuildRow(panel, host, adapter)
    local theme, colors = Addon.Core.UITheme, Addon.Core.UITheme.Colors
    local row = CreateFrame("Frame", nil, panel)
    row:SetHeight(ROW_HEIGHT)
    row.name = Text(row, theme.Font.body, colors.text)
    row.status = Text(row, theme.Font.body, colors.muted)
    row.status:SetWordWrap(true)
    row.method = Text(row, theme.Font.body, colors.muted)
    row.button = host.createButton(row, 80, "", "secondary")
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetPoint("TOPLEFT")
    row.background:SetPoint("TOPRIGHT")
    row.touches = Text(row, theme.Font.meta, colors.muted)
    row.touches:SetWordWrap(true)
    row.touches:SetPoint("TOPLEFT", row, "BOTTOMLEFT", INSET + 8, 0)
    row.touches:SetPoint("TOPRIGHT", row, "BOTTOMRIGHT", -INSET, 0)
    row.adapter = adapter
    return row
end

local function PaintRow(row, host)
    local adapter, colors = row.adapter, Addon.Core.UITheme.Colors
    local status = Addon.Registry:GetStatus(adapter.id)
    row.name:SetText(Name(adapter))
    row.status:SetText(Addon:T("STATUS." .. status))
    row.status:SetTextColor(unpack(status == "applied" and colors.accent
        or ((status == "outdated" or status == "elsewhere" or status == "updated") and colors.warning) or colors.muted))
    row.method:SetText(status == "absent" and "—" or Addon:T("METHOD." .. adapter.method))
    local action, op = nil, nil
    if status == "ready" then action, op = "ACTION.APPLY", "apply"
    elseif status == "applied" or status == "elsewhere" or status == "inactive" then action, op = "ACTION.REVERT", "revert"
    elseif status == "updated" then action, op = "ACTION.REAPPLY", "reapply"
    elseif status == "reload" then action = "ACTION.RELOAD" end
    row.button:SetShown(action ~= nil or status == "outdated" or status == "queued")
    row.button:SetText(Addon:T(action or "ACTION.APPLY"))
    row.button:SetState((action and status ~= "queued") and "default" or "disabled")
    row.button:SetScript("OnClick", function()
        if status == "reload" then Reload() elseif op then Settings:Run({ adapter.id }, op) end
    end)
    if status == "outdated" then
        host.bindTooltip(row.button, Name(adapter), { Addon:T("STATUS.OUTDATED_TIP", adapter.verified) })
    elseif status == "elsewhere" then
        host.bindTooltip(row.button, Name(adapter), { Addon:T("STATUS.ELSEWHERE_TIP") })
    elseif status == "updated" then
        host.bindTooltip(row.button, Name(adapter), { Addon:T("STATUS.UPDATED_TIP",
            tostring(Addon.db.hostVersion and Addon.db.hostVersion[adapter.id]), tostring(Addon.GetAddOnVersion(adapter.addon))) })
    elseif row.button.tooltipTitle then
        Addon.Core.UITheme:ClearTooltip(row.button)
    end
    local touches = {}
    for _, key in ipairs(adapter:Touches()) do touches[#touches + 1] = Addon:T(key) end
    local showTouches = status ~= "absent"
    row.touches:SetShown(showTouches)
    row.touches:SetText(showTouches and Addon:T("SETTINGS.TOUCHES", table.concat(touches, Addon:T("SETTINGS.LIST_SEPARATOR"))) or "")
    local height = math.max(ROW_HEIGHT, math.max(row.name:GetStringHeight(), row.status:GetStringHeight(), row.method:GetStringHeight()) + GAP)
    row:SetHeight(height)
    local detail = showTouches and math.max(TOUCH_HEIGHT, row.touches:GetStringHeight() or 0) or 0
    row.background:SetHeight(height + detail + GAP)
    return height + detail + GAP
end

function Settings:CreatePanel(parent, host)
    if not Addon.initialized then return 1 end
    if not Addon.Core:HasCapability("adaptive-choice", 1) or not Addon.Core.UITheme.CreateAdaptiveChoice then
        Addon:PrintStartupMessage("CORE_REQUIRED")
        return 1
    end
    EnsurePopup()
    local theme, colors = Addon.Core.UITheme, Addon.Core.UITheme.Colors
    local panel = parent.yiboUIPanel
    if not panel then
        panel = CreateFrame("Frame", nil, parent)
        parent.yiboUIPanel = panel
        panel:SetPoint("TOPLEFT"); panel:SetPoint("TOPRIGHT")
        panel.header = Text(panel, theme.Font.section, colors.text)
        panel.header:SetWordWrap(true)
        panel.applyAll = host.createButton(panel, 110, Addon:T("SETTINGS.APPLY_ALL"), "primary")
        panel.applyAll:SetScript("OnClick", function() Settings:Run(Settings:Select("ready"), "apply") end)
        panel.revertAll = host.createButton(panel, 110, Addon:T("SETTINGS.REVERT_ALL"), "secondary")
        panel.revertAll:SetScript("OnClick", function()
            local ids = Settings:Select("applied")
            for _, id in ipairs(Settings:Select("inactive")) do ids[#ids + 1] = id end
            for _, id in ipairs(Settings:Select("elsewhere")) do ids[#ids + 1] = id end
            for _, id in ipairs(Settings:Select("updated")) do ids[#ids + 1] = id end
            Settings:Run(ids, "revert")
        end)
        panel.columns = {}
        for _, key in ipairs({ "addon", "status", "method", "action" }) do
            local label = Text(panel, theme.Font.meta, colors.muted)
            label:SetText(Addon:T("SETTINGS.COL_" .. key:upper()))
            panel.columns[key] = label
        end
        panel.choices = {}
        local function AddChoice(key, values, field, setter)
            local options = {}
            for _, item in ipairs(values) do
                local value = type(item) == "table" and item.id or item
                options[#options + 1] = { value = value, label = Addon:T(key .. "." .. value) }
            end
            local label = Text(panel, theme.Font.body, colors.text)
            label:SetWordWrap(true)
            label:SetText(Addon:T("SETTINGS." .. key))
            local note = Text(panel, theme.Font.meta, colors.muted)
            note:SetWordWrap(true)
            note:SetText(Addon:T("SETTINGS." .. key .. "_NOTE"))
            local choice = theme:CreateAdaptiveChoice(panel, { options = options })
            choice:SetOnValueChanged(function(value)
                setter(Settings, value)
                -- Combat can reject a change after the control has selected it.
                choice:SetValue(Addon.Style[field])
            end)
            panel.choices[#panel.choices + 1] = { label = label, control = choice, note = note, field = field }
        end
        AddChoice("PANEL", Addon.Style.panelPresets, "panelPreset", Settings.SetPanelPreset)
        AddChoice("JADE", Addon.Style.jadeLevels, "jadeLevel", Settings.SetJadeLevel)
        AddChoice("BARCOLOR", Addon.Style.barColorModes, "barColorMode", Settings.SetBarColorMode)
        panel.rows = {}
        for index, adapter in ipairs(Addon.Registry:List()) do
            local row = BuildRow(panel, host, adapter)
            row.background:SetColorTexture(unpack(theme:GetDataRowColor(index)))
            panel.rows[index] = row
        end
        panel.media = Text(panel, theme.Font.meta, colors.muted)
        panel.media:SetWordWrap(true)
        panel.clearNote = Text(panel, theme.Font.meta, colors.muted)
        panel.clear = host.createButton(panel, 150, Addon:T("SETTINGS.CLEAR"), "danger")
        panel.clear:SetScript("OnClick", function() if StaticPopup_Show then StaticPopup_Show(CLEAR_POPUP) end end)
    end
    panel.host = host
    self.panel = panel
    panel:Show()

    local width = math.max(1, parent:GetWidth() - INSET * 2)
    local y = -6
    local function Place(control, x, top, w)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", INSET + x, top)
        control:SetWidth(w)
    end
    local function Measure(text)
        return math.ceil(theme:MeasureText(theme.Font.body, text))
    end
    panel.header:SetText(Addon:T("SETTINGS.HEADER"))
    Place(panel.header, 0, y, width)
    y = y - math.max(22, panel.header:GetStringHeight()) - 8
    local bulkWidth = math.min(width, math.max(110, Measure(Addon:T("SETTINGS.APPLY_ALL")) + 20,
        Measure(Addon:T("SETTINGS.REVERT_ALL")) + 20))
    Place(panel.applyAll, 0, y, bulkWidth)
    local inline = bulkWidth * 2 + GAP <= width
    if not inline then y = y - ROW_HEIGHT - GAP end
    Place(panel.revertAll, inline and bulkWidth + GAP or 0, y, bulkWidth)
    panel.applyAll:SetState(#self:Select("ready") > 0 and "default" or "disabled")
    panel.revertAll:SetState((#self:Select("applied") + #self:Select("inactive") + #self:Select("elsewhere") + #self:Select("updated")) > 0
        and "default" or "disabled")
    y = y - ROW_HEIGHT - INSET

    local labelWidth = 0
    for _, group in ipairs(panel.choices) do
        labelWidth = math.max(labelWidth, Measure(group.label:GetText()))
    end
    for _, group in ipairs(panel.choices) do
        local choice = group.control
        choice:SetValue(Addon.Style[group.field])
        local start = labelWidth + 8
        if start + choice:GetTabsWidth() > width then
            Place(group.label, 0, y, width)
            y = y - group.label:GetStringHeight() - GAP
            start = 0
        else
            Place(group.label, 0, y - 6, labelWidth)
        end
        choice:ClearAllPoints()
        choice:SetPoint("TOPLEFT", panel, "TOPLEFT", INSET + start, y)
        local _, _, height = choice:Layout(width - start)
        y = y - height - GAP
        Place(group.note, start, y, width - start)
        y = y - math.max(18, group.note:GetStringHeight()) - 8
    end
    y = y - GAP

    -- Keep action and method columns stable when an adapter changes status.
    local action = 80
    for _, key in ipairs({ "APPLY", "REVERT", "REAPPLY", "RELOAD" }) do
        action = math.max(action, Measure(Addon:T("ACTION." .. key)) + 20)
    end
    local method = Measure(Addon:T("SETTINGS.COL_METHOD"))
    for _, row in ipairs(panel.rows) do
        method = math.max(method, Measure(Addon:T("METHOD." .. row.adapter.method)))
    end
    local columnGap = width < action + 6 * theme.Font.body + 24 and GAP or 8
    local left = width < action + 3 * theme.Font.body + columnGap * 3 and GAP - INSET or 0
    local room = math.max(3, width - left - action - columnGap * 3)
    method = math.min(method, math.floor(room / 3))
    local name = math.floor((room - method) * (columnGap == GAP and 0.5 or 0.55))
    local widths = { addon = name, status = room - method - name, method = method, action = action }
    local x, headerHeight = left, 16
    for _, key in ipairs({ "addon", "status", "method", "action" }) do
        local label = panel.columns[key]
        label:SetWordWrap(true)
        Place(label, x, y, widths[key])
        headerHeight = math.max(headerHeight, label:GetStringHeight())
        for _, row in ipairs(panel.rows) do
            local cell = key == "addon" and row.name or key == "action" and row.button or row[key]
            cell:ClearAllPoints()
            cell:SetPoint("LEFT", INSET + x, 0)
            cell:SetWidth(widths[key])
            if cell ~= row.button then cell:SetWordWrap(true) end
        end
        x = x + widths[key] + columnGap
    end
    y = y - headerHeight - GAP
    for _, row in ipairs(panel.rows) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, y); row:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
        y = y - PaintRow(row, host)
    end
    y = y - 8
    panel.media:ClearAllPoints()
    panel.media:SetPoint("TOPLEFT", 12, y); panel.media:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
    panel.media:SetText(Addon:T("SETTINGS.MEDIA_NOTE"))
    y = y - math.max(18, panel.media:GetStringHeight() or 18) - 20
    panel.clearNote:ClearAllPoints(); panel.clearNote:SetPoint("TOPLEFT", 12, y)
    panel.clearNote:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
    panel.clearNote:SetWordWrap(true)
    panel.clearNote:SetText(Addon:T("SETTINGS.CLEAR_NOTE") .. " " .. Addon:T("SETTINGS.UNINSTALL_NOTE"))
    y = y - math.max(18, panel.clearNote:GetStringHeight() or 0) - 4
    panel.clear:ClearAllPoints(); panel.clear:SetPoint("TOPLEFT", 12, y)
    y = y - 40
    panel:SetHeight(-y)
    return -y
end
