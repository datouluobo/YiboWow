local Addon, Core = _G.YiboReputation, _G.YiboCore
local Theme = Core.UITheme
local PAGE_SIZE = 8

function Addon:CreateSettingsPanel(parent, context, hasFriendship)
    local panel = parent.yrpSettings
    if not panel then
        panel = CreateFrame("Frame", nil, parent)
        panel:SetPoint("TOPLEFT", parent, "TOPLEFT")
        panel:SetPoint("TOPRIGHT", parent, "TOPRIGHT")
        panel.rows = {}
        parent.yrpSettings = panel
    end
    local settings = self:GetSettings()
    local order = self:GetMonitoredFactions()
    local height = Theme.Size.standard
    local gap = Theme.Space.xs
    local y = 0

    panel.defaultFilter = panel.defaultFilter or Theme:CreateCheckbox(panel, self:T("SETTINGS.DEFAULT_WATCHED"))
    panel.defaultFilter:SetPoint("TOPLEFT", panel, "TOPLEFT")
    panel.defaultFilter:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
    panel.defaultFilter:SetChecked(settings.defaultMatrixFilter == "monitored")
    panel.defaultFilter:SetScript("OnClick", function(control)
        control:SetChecked(not control:GetChecked())
        settings.defaultMatrixFilter = control:GetChecked() and "monitored" or "all"
        settings.matrixFilter = nil
        context.notifyPageChanged()
    end)
    y = y + height + gap
    if hasFriendship then
        panel.friendship = panel.friendship or Theme:CreateCheckbox(panel, self:T("SETTINGS.FRIENDSHIP_TOTAL"))
        panel.friendship:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
        panel.friendship:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -y)
        panel.friendship:SetChecked(settings.showFriendshipTotal)
        panel.friendship:SetScript("OnClick", function(control)
            control:SetChecked(not control:GetChecked())
            settings.showFriendshipTotal = control:GetChecked()
            context.notifyPageChanged()
        end)
        y = y + height + gap
    end

    panel.heading = panel.heading or Theme:CreateText(panel, Theme.Font.body, Theme.Colors.accent, "LEFT")
    panel.heading:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
    panel.heading:SetText(self:T("SETTINGS.MONITORED_COUNT", #order))
    y = y + height

    local pages = math.max(1, math.ceil(#order / PAGE_SIZE))
    local page = math.min(panel.page or 1, pages)
    panel.page = page
    local function Refresh()
        if context.refreshPanel then context.refreshPanel()
        else self:CreateSettingsPanel(parent, context, hasFriendship) end
    end
    local function Move(index, destination)
        order[index], order[destination] = order[destination], order[index]
        panel.page = math.ceil(destination / PAGE_SIZE)
        context.notifyPageChanged()
        Refresh()
    end
    local first = (page - 1) * PAGE_SIZE + 1
    local count = math.min(PAGE_SIZE, #order - first + 1)
    for slot = 1, count do
        local index = first + slot - 1
        local id = order[index]
        local row = panel.rows[slot]
        if not row then
            row = CreateFrame("Frame", nil, panel)
            row:SetHeight(height)
            row.label = Theme:CreateText(row, Theme.Font.body, Theme.Colors.text, "LEFT")
            row.label:SetWordWrap(false)
            row.label:SetPoint("LEFT")
            local removeLabel = self:T("SETTINGS.REMOVE_WATCHED")
            row.remove = Theme:CreateButton(row, Theme:MeasureText(Theme.Font.body, removeLabel) + 16, removeLabel, "secondary")
            row.remove:SetPoint("RIGHT")
            row.down = Theme:CreateButton(row, 28, "↓", "secondary")
            row.down:SetPoint("RIGHT", row.remove, "LEFT", -gap, 0)
            row.up = Theme:CreateButton(row, 28, "↑", "secondary")
            row.up:SetPoint("RIGHT", row.down, "LEFT", -gap, 0)
            row.label:SetPoint("RIGHT", row.up, "LEFT", -gap, 0)
            panel.rows[slot] = row
        end
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -y)
        row.label:SetText(self:GetFactionName(id))
        row.remove:SetScript("OnClick", function() self:ToggleMonitored(id); Refresh() end)
        row.up:SetState(index > 1 and "default" or "disabled")
        row.up:SetScript("OnClick", function() if index > 1 then Move(index, index - 1) end end)
        row.down:SetState(index < #order and "default" or "disabled")
        row.down:SetScript("OnClick", function() if index < #order then Move(index, index + 1) end end)
        row:Show()
        y = y + height + gap
    end
    for slot = count + 1, #panel.rows do panel.rows[slot]:Hide() end

    if pages > 1 then
        local pager = panel.pager
        if not pager then
            pager = CreateFrame("Frame", nil, panel)
            pager:SetSize(122, height)
            pager.previous = Theme:CreateButton(pager, 28, "‹", "secondary")
            pager.previous:SetPoint("LEFT")
            pager.next = Theme:CreateButton(pager, 28, "›", "secondary")
            pager.next:SetPoint("RIGHT")
            pager.label = Theme:CreateText(pager, Theme.Font.body, Theme.Colors.muted, "CENTER")
            pager.label:SetPoint("CENTER")
            panel.pager = pager
        end
        pager:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
        pager.label:SetText(string.format("%d / %d", page, pages))
        pager.previous:SetState(page > 1 and "default" or "disabled")
        pager.previous:SetScript("OnClick", function() if page > 1 then panel.page = page - 1; Refresh() end end)
        pager.next:SetState(page < pages and "default" or "disabled")
        pager.next:SetScript("OnClick", function() if page < pages then panel.page = page + 1; Refresh() end end)
        pager:Show()
        y = y + height
    elseif panel.pager then
        panel.pager:Hide()
    end
    panel:SetHeight(y)
    panel:Show()
    return y
end
