-- Hub settings (redo plan §5.1, §8.3): three account-level switches,
-- shown in the 关注 tab and registered with Core's settings workbench
-- (Core:RegisterSettingsPanel) so they also appear beside other addons.
--   chatDefault  chat line for priority 1 opportunities whose interest has
--                no explicit notify mode (default on)
--   sound        play a sound with a chat notification (default off)
--   autoExpand   expand the collapsed hub on a new priority 1 (default off)
-- plus 中枢外观 (2026-12-18): the hub frame's collapsed state and collapsed
-- icon (icon, size, badge, flash).  These are not TaskHub settings: they are
-- the hub feed frame's Core appearance, edited through Core's shared editor
-- (Core.FloatingSettings:BuildAppearanceEditor) or, on an older Core, the
-- size slider through Core.FloatingFrames:SetAppearance, so this section and
-- Core's 悬浮框 · 外观 always show the same values.
local Addon = _G.YiboTaskHub
local Settings = {}
Addon.Settings = Settings

Settings.DEFINITIONS = {
    { id = "chatDefault", default = true },
    { id = "sound", default = false },
    { id = "autoExpand", default = false },
}

function Settings:ApplyDefaults(settings)
    for _, definition in ipairs(self.DEFINITIONS) do
        if type(settings[definition.id]) ~= "boolean" then settings[definition.id] = definition.default end
    end
end

function Settings:Get(id) return Addon.db.settings[id] == true end

function Settings:Set(id, value)
    for _, definition in ipairs(self.DEFINITIONS) do
        if definition.id == id then
            Addon.db.settings[id] = value == true
            return true
        end
    end
    return nil, "unknown-setting"
end

---------------------------------------------------------------------------
-- Hub icon size (Core appearance of the hub feed frame)
---------------------------------------------------------------------------
Settings.ICON_SIZE_MIN, Settings.ICON_SIZE_MAX, Settings.ICON_SIZE_DEFAULT = 16, 64, 24

local function Frames()
    local core = Addon.Core or _G.YiboCore
    local frames = core and core.FloatingFrames
    if frames and type(frames.GetAppearance) == "function" and type(frames.SetAppearance) == "function" then return frames end
end

local function HubFrameID()
    return Addon.HubFeed and Addon.HubFeed.GetFrameID and Addon.HubFeed:GetFrameID() or nil
end

-- Size range from Core when it publishes one.
function Settings:GetIconSizeRange()
    local frames = Frames()
    local range = frames and frames.COLLAPSE_SIZE_RANGE
    if type(range) == "table" and type(range[1]) == "number" and type(range[2]) == "number" then return range[1], range[2] end
    return self.ICON_SIZE_MIN, self.ICON_SIZE_MAX
end

-- GetHubIconSize() -> size, available.  available is false until Core has
-- the hub feed frame and the appearance API.
function Settings:GetHubIconSize()
    local frames, frameID = Frames(), HubFrameID()
    if not (frames and frameID) then return self.ICON_SIZE_DEFAULT, false end
    local size = frames:GetAppearance(frameID, "collapseSize")
    return type(size) == "number" and size or self.ICON_SIZE_DEFAULT, true
end

-- SetHubIconSize(size) -> saved size, or nil, code.
function Settings:SetHubIconSize(size)
    local frames, frameID = Frames(), HubFrameID()
    if not frames then return nil, "core-unavailable" end
    if not frameID then return nil, "no-hub-frame" end
    return frames:SetAppearance(frameID, "collapseSize", size)
end

function Settings:List()
    local result = {}
    for _, definition in ipairs(self.DEFINITIONS) do
        result[#result + 1] = { id = definition.id, label = Addon:T("SETTINGS." .. definition.id), value = self:Get(definition.id) }
    end
    return result
end

-- Hub collapsed state: Core's persisted frame.collapsed of the hub frame
-- (the state the hub starts in after a reload).
function Settings:IsHubCollapsed()
    local frames, frameID = Frames(), HubFrameID()
    if not (frames and frameID and frames.IsCollapsed) then return false, false end
    return frames:IsCollapsed(frameID) == true, true
end

function Settings:SetHubCollapsed(collapsed)
    local frames, frameID = Frames(), HubFrameID()
    if not (frames and frameID) then return nil, "no-hub-frame" end
    if collapsed then return frames:Collapse(frameID) end
    return frames:Expand(frameID)
end

-- Core's shared appearance editor (Core.FloatingSettings, floating-settings:1)
-- when the running Core provides it.
local function Editor()
    local core = Addon.Core or _G.YiboCore
    local settings = core and core.FloatingSettings
    if settings and type(settings.BuildAppearanceEditor) == "function" then return settings end
end

-- Deep link to Core's 悬浮框 · 外观 with the hub frame selected.
function Settings:OpenHubAppearance()
    local frames, frameID = Frames(), HubFrameID()
    if not (frames and frameID and frames.OpenAppearanceSettings) then return false end
    return frames:OpenAppearanceSettings(frameID)
end

local function Checkbox(parent, controls, key, host, Theme, label)
    local box = controls[key]
    if not box then
        box = (host and host.createCheckbox or function(owner, text) return Theme:CreateCheckbox(owner, text) end)(parent, label)
        controls[key] = box
    end
    box.label:SetText(label)
    box:SetWidth(360)
    box:Show()
    return box
end

local function Place(control, parent, x, y)
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

-- Embedded workbench panel: 提醒 switches, then 中枢外观 (2026-12-18):
-- auto expand, collapsed state, and the hub frame's collapsed icon (icon
-- picker, size, badge) through Core's appearance editor, so these values
-- are Core's settings (single source) and match 悬浮框 · 外观.  A button
-- opens that page with the hub selected for everything else.
function Settings:CreatePanel(parent, host)
    local Theme = Addon.Core.UITheme
    parent.yiboTaskHub = parent.yiboTaskHub or {}
    local controls = parent.yiboTaskHub
    local rowHeight = Theme.Size.standard + Theme.Space.xxs
    local width = math.max(320, (parent.GetWidth and parent:GetWidth()) or 0)
    local y = 0
    local list = self:List()
    local function Switch(index, setting)
        local box = Checkbox(parent, controls, index, host, Theme, setting.label)
        Place(box, parent, 0, y)
        box:SetChecked(setting.value)
        box.settingID = setting.id
        box:SetScript("OnClick", function(control)
            control:SetChecked(not control:GetChecked())
            Settings:Set(control.settingID, control:GetChecked())
        end)
        y = y + rowHeight
    end
    -- 提醒: chatDefault, sound.
    for index, setting in ipairs(list) do
        if setting.id ~= "autoExpand" then Switch(index, setting) end
    end
    -- 中枢外观
    if not controls.appearanceHeading then
        controls.appearanceHeading = Theme:CreateText(parent, Theme.Font.body, Theme.Colors.accent, "LEFT")
        controls.appearanceNote = Theme:CreateText(parent, Theme.Font.assist, Theme.Colors.muted, "LEFT")
        controls.appearanceNote:SetWordWrap(true)
    end
    y = y + Theme.Space.xs
    Place(controls.appearanceHeading, parent, 0, y)
    controls.appearanceHeading:SetSize(width, Theme.Size.compact)
    controls.appearanceHeading:SetText(Addon:T("SETTINGS.HUB_APPEARANCE"))
    controls.appearanceHeading:Show()
    y = y + Theme.Size.compact + Theme.Space.xxs
    for index, setting in ipairs(list) do
        if setting.id == "autoExpand" then Switch(index, setting) end
    end
    local collapsed, available = self:IsHubCollapsed()
    local collapse = Checkbox(parent, controls, "collapsed", host, Theme, Addon:T("SETTINGS.HUB_COLLAPSED"))
    Place(collapse, parent, 0, y)
    collapse:SetChecked(collapsed)
    collapse:SetEnabled(available)
    collapse:SetAlpha(available and 1 or 0.55)
    collapse:SetScript("OnClick", function(control)
        if not available then return end
        control:SetChecked(not control:GetChecked())
        Settings:SetHubCollapsed(control:GetChecked())
    end)
    y = y + rowHeight
    -- Icon, size, badge: Core's shared editor for the hub frame.
    local frameID = HubFrameID()
    local editorAPI = Editor()
    local editor, editorHeight
    if editorAPI and frameID then
        editor, editorHeight = editorAPI:BuildAppearanceEditor(parent, frameID,
            { sections = { "collapse" }, noHeadings = true, width = width })
    end
    if controls.iconSize then controls.iconSize:Hide(); controls.iconSizeLabel:Hide() end
    if editor then
        Place(editor, parent, 0, y)
        controls.editor = editor
        y = y + editorHeight + Theme.Space.xs
        controls.appearanceNote:Hide()
    else
        if parent.yiboAppearanceEditor then parent.yiboAppearanceEditor:Hide() end
        controls.editor = nil
        y = self:LegacyIconSize(parent, controls, Theme, y, rowHeight)
        controls.appearanceNote:SetText(Addon:T(frameID and "SETTINGS.HUB_APPEARANCE_CORE_OLD" or "SETTINGS.HUB_APPEARANCE_NO_FRAME"))
        Place(controls.appearanceNote, parent, 0, y)
        controls.appearanceNote:SetWidth(width)
        controls.appearanceNote:Show()
        y = y + math.max(20, (controls.appearanceNote:GetStringHeight() or 0) + 4)
    end
    -- Deep link to Core's 悬浮框 · 外观, then the hub panel.
    local linkLabel = Addon:T("SETTINGS.HUB_APPEARANCE_LINK")
    if not controls.appearanceLink then
        controls.appearanceLink = Theme:CreateButton(parent, 240, linkLabel, "secondary")
        controls.appearanceLink:SetScript("OnClick", function(control)
            if control.state == "disabled" then return end
            Settings:OpenHubAppearance()
        end)
    end
    local frames = Frames()
    local linkable = (frames and frameID and frames.OpenAppearanceSettings) and true or false
    controls.appearanceLink:SetText(linkLabel)
    controls.appearanceLink:SetWidth(math.max(160, Theme:MeasureText(Theme.Font.body, linkLabel) + 28))
    controls.appearanceLink:SetEnabled(linkable)
    if controls.appearanceLink.SetState then controls.appearanceLink:SetState(linkable and "default" or "disabled") end
    Place(controls.appearanceLink, parent, 0, y)
    controls.appearanceLink:Show()
    y = y + Theme.Size.standard + Theme.Space.xs
    if not controls.open then
        controls.open = Theme:CreateButton(parent, 160, Addon:T("SETTINGS.OPEN_PANEL"), "secondary")
        controls.open:SetScript("OnClick", function() if Addon.HubPanel then Addon.HubPanel:Open("interests") end end)
    end
    Place(controls.open, parent, 0, y)
    controls.open:Show()
    return y + Theme.Size.standard
end

-- Core without the shared editor: the 中枢图标大小 slider alone, written
-- through FloatingFrames:SetAppearance.
function Settings:LegacyIconSize(parent, controls, Theme, y, rowHeight)
    local size, available = self:GetHubIconSize()
    local low, high = self:GetIconSizeRange()
    if not controls.iconSize and Theme.CreateValueSlider then
        controls.iconSizeLabel = Theme:CreateText(parent, Theme.Font.assist, Theme.Colors.muted, "LEFT")
        controls.iconSize = Theme:CreateValueSlider(parent, 240, {})
    end
    if not controls.iconSize then return y end
    Place(controls.iconSizeLabel, parent, 0, y)
    controls.iconSizeLabel:SetHeight(Theme.Size.standard)
    controls.iconSizeLabel:SetText(Addon:T("SETTINGS.HUB_ICON_SIZE"))
    controls.iconSizeLabel:Show()
    local slider = controls.iconSize
    local function Apply(value) Settings:SetHubIconSize(value) end
    slider:Configure({ min = low, max = high, step = 1, value = size, onChange = Apply, onCommit = Apply,
        format = function(value) return Addon:T("SETTINGS.HUB_ICON_SIZE_VALUE", value) end })
    Place(slider, parent, 160, y)
    slider:SetAlpha(available and 1 or 0.5)
    if slider.bar.EnableMouse then slider.bar:EnableMouse(available) end
    slider.available = available
    slider:Show()
    return y + rowHeight
end

function Settings:Register()
    if self.panel then return true end
    local core = Addon.Core
    if not (core and type(core.RegisterSettingsPanel) == "function") then return false end
    local panel = core:RegisterSettingsPanel(Addon.NAME, {
        id = Addon.NAME, title = Addon:T("HUB.TITLE"),
        icon = "Interface\\AddOns\\YiboTaskHub\\Media\\YiboTaskHubIcon-32",
        CreateSettingsPanel = function(parent, host) return Settings:CreatePanel(parent, host) end,
    })
    self.panel = panel
    return panel ~= nil
end
