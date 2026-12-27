local _, Addon = ...

-- Business settings (saved in the target's own db.settings) and their panel
-- in Core's settings workbench (settings-workbench:2, page definition
-- `settings.CreateSettingsPanel`). Every switch defaults to on: a key is off
-- only when it is saved as false. No WoW API is called here; the panel uses
-- the controls handed in by the workbench context.
local Settings = {}
Addon.Settings = Settings

Settings.KEYS = { "tooltip", "sellHint", "merchantBadge", "questSummary" }
Settings.LABEL_KEY = {
    tooltip = "SETTINGS.TOOLTIP",
    sellHint = "SETTINGS.SELL_HINT",
    merchantBadge = "SETTINGS.MERCHANT_BADGE",
    questSummary = "SETTINGS.QUEST_SUMMARY",
}

local KNOWN = {}
for _, key in ipairs(Settings.KEYS) do KNOWN[key] = true end

local function Saved()
    local db = Addon.Store and Addon.Store.db
    return db and type(db.settings) == "table" and db.settings or nil
end

local limits = { 8, 10, 12, 16, 20, 0, 1, 2, 4, 6 }

function Settings:SourceLimit()
    local saved = Saved()
    local value = saved and saved.sourceLimit
    for index, limit in ipairs(limits) do
        if limit == value then return limit, index end
    end
    return limits[1], 1
end

local function LimitLabel()
    local limit = Settings:SourceLimit()
    return limit == 0 and Addon:T("SETTINGS.PROGRESS_ONLY") or Addon:T("SETTINGS.SOURCE_LIMIT", limit)
end

local corners = { "BOTTOMRIGHT", "TOPRIGHT", "TOPLEFT", "BOTTOMLEFT" }

function Settings:BadgeCorner()
    local saved = Saved()
    for index, point in ipairs(corners) do
        if saved and saved.badgeCorner == point then return point, index end
    end
    return corners[1], 1
end

local function CornerLabel()
    local point = Settings:BadgeCorner()
    return Addon:T("SETTINGS.CORNER_" .. point)
end

function Settings:IsEnabled(key)
    if not KNOWN[key] then return false end
    local saved = Saved()
    return not saved or saved[key] ~= false
end

-- Saves an explicit boolean; returns true when the stored value changed.
function Settings:Set(key, enabled)
    local saved = Saved()
    if not KNOWN[key] or not saved then return false end
    local value = enabled and true or false
    local previous = saved[key] ~= false
    saved[key] = value
    if previous == value then return false end
    if Addon.Hints then Addon.Hints:OnSettingsChanged(key) end
    if key == "merchantBadge" and Addon.ItemHooks then
        Addon.ItemHooks:RefreshOpen()
        if Addon.Pages then Addon.Pages:Notify() end
    end
    return true
end

-- Workbench panel: one section, one checkbox per switch. Returns the height.
function Settings:CreatePanel(parent, context)
    local theme = Addon.Core.UITheme
    local rowHeight = theme.Size.standard
    local height = 80 + (2 + #self.KEYS) * rowHeight + theme.Space.sm
    local panel = parent.yiboTransmogSettings
    if not panel then
        local section = context.createSection(parent, Addon:T("SETTINGS.SECTION"), parent:GetWidth(), height)
        section:ClearAllPoints()
        section:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        local note = context.createText(section, theme.Font.assist, theme.Colors.muted, "LEFT")
        note:SetPoint("TOPLEFT", 12, -40)
        note:SetPoint("TOPRIGHT", -12, -40)
        note:SetText(Addon:T("SETTINGS.NOTE"))
        panel = { section = section, checks = {} }
        for index, key in ipairs(self.KEYS) do
            local check = context.createCheckbox(section, Addon:T(self.LABEL_KEY[key]))
            check:SetPoint("TOPLEFT", 12, -64 - (index - 1) * rowHeight)
            check:SetPoint("RIGHT", section, "RIGHT", -12, 0)
            check:SetScript("OnClick", function(control)
                Settings:Set(key, not Settings:IsEnabled(key))
                control:SetChecked(Settings:IsEnabled(key))
            end)
            panel.checks[key] = check
        end
        panel.corner = context.createButton(section, 200, CornerLabel())
        panel.corner:SetPoint("TOPLEFT", 12, -66 - #self.KEYS * rowHeight)
        panel.corner:SetScript("OnClick", function(button)
            local saved = Saved()
            if not saved then return end
            local _, index = Settings:BadgeCorner()
            saved.badgeCorner = corners[index % #corners + 1]
            button:SetText(CornerLabel())
            Addon.ItemHooks:RefreshOpen()
            if Addon.Pages then Addon.Pages:Notify() end
        end)
        panel.limit = context.createButton(section, 240, LimitLabel())
        panel.limit:SetPoint("TOPLEFT", 12, -66 - (#self.KEYS + 1) * rowHeight)
        panel.limit:SetScript("OnClick", function(button)
            local saved = Saved()
            if not saved then return end
            local _, index = Settings:SourceLimit()
            saved.sourceLimit = limits[index % #limits + 1]
            button:SetText(LimitLabel())
        end)
        parent.yiboTransmogSettings = panel
    end
    panel.limit:SetText(LimitLabel())
    panel.corner:SetText(CornerLabel())
    panel.section:SetWidth(parent:GetWidth())
    panel.section:Show()
    for key, check in pairs(panel.checks) do check:SetChecked(self:IsEnabled(key)) end
    return height
end
