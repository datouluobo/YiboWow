local _, Addon = ...
-- Settings workbench section. Only "数据与缓存" is offered in this version;
-- per-talent-direction solo overrides ("业务设置") are a recorded follow-up,
-- so no empty business section is shown.
local W = Addon.Widgets
local Settings = {}
Addon.Settings = Settings

local function T(key, ...) return Addon:T(key, ...) end

function Settings.CreatePanel(parent, host)
    local theme = Addon.core.UITheme
    local width = math.max(320, parent:GetWidth() or 600)
    local section = parent.rosterData
    if not section then
        section = host.createSection(parent, T("dataTitle"), width, 150)
        section.desc = theme:CreateText(section, theme.Font.assist, theme.Colors.muted)
        section.desc:SetWordWrap(true)
        section.desc:SetPoint("TOPLEFT", 12, -40); section.desc:SetPoint("TOPRIGHT", -12, -40)
        section.count = theme:CreateText(section, theme.Font.body, theme.Colors.text)
        section.clear = theme:CreateButton(section, 200, T("clearAll"), "danger")
        parent.rosterData = section
    end
    section:ClearAllPoints(); section:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    section:SetWidth(width)
    section.desc:SetText(T("dataDesc"))
    local lines = math.max(1, math.ceil(W.Measure(theme.Font.assist, T("dataDesc")) / math.max(1, width - 24)))
    section.desc:SetHeight(lines * 18)
    local top = 40 + lines * 18 + 10
    local count = Addon.Data.CountPlans(Addon.db)
    section.count:SetText(T("savedCount", count))
    section.count:ClearAllPoints(); section.count:SetPoint("TOPLEFT", 12, -top)
    section.count:SetWidth(width - 24)
    -- Destructive action last in the section, behind a confirmation.
    W.FitButton(section.clear, T("clearAll"))
    section.clear:ClearAllPoints(); section.clear:SetPoint("TOPLEFT", 12, -(top + 30))
    W.SetEnabled(section.clear, count > 0)
    section.clear:SetScript("OnClick", function()
        W.Confirm("YIBO_ROSTER_CLEAR_ALL", T("confirmClearAll", count), function()
            Addon.Session.ClearAll()
            if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(T("cleared")) end
            if host.refreshPanel then host.refreshPanel() end
        end)
    end)
    local height = top + 30 + theme.Size.standard + 14
    section:SetHeight(height)
    section:Show()
    return height
end
