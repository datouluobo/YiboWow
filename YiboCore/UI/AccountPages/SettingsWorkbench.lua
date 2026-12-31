-- Settings workbench host (settings-workbench:2).  AccountView owns the shell
-- and navigation; this file owns the right-hand pane.  Core pages are kit
-- renderers (SettingsGeneral / SettingsRoster / SettingsOrdering /
-- SettingsEntries / SettingsFields); business addons supply only their
-- 业务设置 / 数据与缓存 panels, hosted below through the same Form cursor.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local AddText = Helpers.AddText
local Kit = AccountView._settingsKit

local function CreateSettings(parent)
    parent.heading = AddText(parent, "GameFontNormalLarge", nil, COLORS.text); parent.heading:SetPoint("TOPLEFT", Theme.Geometry.mainInset, -Theme.Geometry.mainInset)
    parent.heading:SetHeight(Theme.Size.compact)
    parent.heading:SetPoint("TOPRIGHT", -Theme.Geometry.mainInset, -Theme.Geometry.mainInset)
    parent.scroll = Theme:CreateScrollFrame(parent)
    parent.scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", Theme.Geometry.mainInset, -(Theme.Geometry.mainInset + Theme.Size.standard + Theme.Space.xs))
    parent.scroll:SetPoint("BOTTOMRIGHT", -Theme.Geometry.mainInset, Theme.Geometry.mainInset)
    parent.content = CreateFrame("Frame", nil, parent.scroll); parent.content:SetWidth(620); parent.scroll:SetScrollChild(parent.content)
    parent.rows = {}
    parent.rowPools = {}
end

-- Settings supplied by a business addon live in this host.  Addons own their
-- data and validation, while Core owns the visual vocabulary so a legacy
-- settings frame can never leak a second theme, title bar, or scrollbar into
-- the workbench.
local function CreateHostedSettingsSection(parent, title, width, height)
    local section = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    section:SetSize(width, height)
    Theme:ApplyPixelBackdrop(section)
    section:SetBackdropColor(COLORS.panel[1], COLORS.panel[2], COLORS.panel[3], 0.92)
    section:SetBackdropBorderColor(COLORS.lineSoft[1], COLORS.lineSoft[2], COLORS.lineSoft[3], COLORS.controlEdge and COLORS.lineSoft[4] or 1)
    section.title = Theme:CreateText(section, Theme.Font.body, COLORS.text, "LEFT")
    section.title:SetPoint("TOPLEFT", 12, -10)
    section.title:SetPoint("TOPRIGHT", -12, -10)
    section.title:SetText(title or "")
    section.rule = section:CreateTexture(nil, "ARTWORK")
    if COLORS.controlEdge then
        Theme:ApplyPixelRule(section.rule, "horizontal", { color = COLORS.lineSoft })
    else
        section.rule:SetColorTexture(COLORS.lineSoft[1], COLORS.lineSoft[2], COLORS.lineSoft[3], 0.8)
        Theme:ApplyPixelRule(section.rule, "horizontal")
    end
    section.rule:SetPoint("TOPLEFT", 12, -30)
    section.rule:SetPoint("TOPRIGHT", -12, -30)
    return section
end

Kit:RegisterKind("addon-panel", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetWidth(600)
    return row
end)

-- The business target on screen: a hosted page's `settings` table or a
-- settings-only panel (`addon-settings:<id>`).
local function ResolveBusinessTarget(targetID)
    local settingsOnlyID = type(targetID) == "string" and targetID:match("^addon%-settings:(.+)$")
    if settingsOnlyID then
        local panel = Core.SettingsRegistry and Core.SettingsRegistry._panels[settingsOnlyID]
        if panel then return { owner = targetID, title = panel.title, details = panel, panel = panel } end
        return nil
    end
    local page = AccountView._pages[targetID]
    if page and not page.internal then
        return { owner = page.id, title = (page.settings and page.settings.title) or page.title, details = page.settings or {}, page = page }
    end
end

local function IsCurrentTarget(parent, row, target)
    if not (parent:IsShown() and row:IsShown() and AccountView.activePageID == "settings"
        and AccountView.settingsTargetPageID == target.owner and row.yiboHostedOwner == target.owner) then return false end
    if target.page then return AccountView._pages[target.page.id] == target.page end
    return Core.SettingsRegistry and Core.SettingsRegistry._panels[target.panel.id] == target.panel
end

local function HostAddonPanel(form, parent, target)
    local details = target.details
    local row = form:Take("addon-panel")
    row:SetWidth(form.width)
    form:At(row, 0, form.y, form.width)
    -- The host row is reused between business targets.  Hide the previous
    -- addon's frames and directly attached regions; addon descriptions can
    -- be FontStrings, which GetChildren() does not return.
    if row.yiboHostedOwner ~= target.owner then
        for _, child in ipairs({ row:GetChildren() }) do child:Hide() end
        if row.GetRegions then for _, region in ipairs({ row:GetRegions() }) do region:Hide() end end
        row.yiboHostedOwner = target.owner
    end
    row:Show()
    local top = form.y
    local function Failed(message, phaseKey)
        Core:Print(Core:Text("CORE.ADDON_408") .. tostring(target.title or Core:Text("CORE.UNKNOWN")) .. Core:Text(phaseKey) .. tostring(message))
    end
    local hostedContext
    hostedContext = {
        availableHeight = math.max(1, (parent.scroll:GetHeight() or 1) - top - 8),
        refreshPage = function() if IsCurrentTarget(parent, row, target) then AccountView:RefreshPage() end end,
        notifyPageChanged = function() if target.page then AccountView:NotifyPageChanged(target.page.id) end end,
        -- Lets a business panel repaint its own controls without rebuilding
        -- the whole workbench.
        refreshPanel = function()
            if not IsCurrentTarget(parent, row, target) then return end
            local ok, heightOrError = xpcall(function() return details.CreateSettingsPanel(row, hostedContext) end,
                function(message) return tostring(message) end)
            if not ok then Failed(heightOrError, "CORE.BUSINESS_SETTINGS_REFRESH_FAILED"); return end
            if not IsCurrentTarget(parent, row, target) then return end
            local previousHeight = row:GetHeight() or 1
            row:SetHeight(math.max(1, tonumber(heightOrError) or previousHeight))
            parent.settingsContentHeight = math.max(0, (parent.settingsContentHeight or 0) + row:GetHeight() - previousHeight)
            parent.content:SetHeight(math.max(parent.settingsContentHeight, parent.scroll:GetHeight() or 1))
            parent.scroll:SetContentHeight(parent.settingsContentHeight)
        end,
        createSection = CreateHostedSettingsSection,
        createText = function(owner, size, color, justify) return Theme:CreateText(owner, size, color, justify) end,
        createButton = function(owner, width, label, kind) return Theme:CreateButton(owner, width, label, kind) end,
        createCheckbox = function(owner, label) return Theme:CreateCheckbox(owner, label) end,
        bindTooltip = function(control, title, lines) Theme:BindTooltip(control, title, lines) end,
        selectSettingsTarget = function(targetID) AccountView:SelectSettingsTarget(targetID) end,
    }
    local ok, heightOrError = xpcall(function() return details.CreateSettingsPanel(row, hostedContext) end,
        function(message) return tostring(message) end)
    if not ok then
        -- Placeholder instead of a blank pane; the rest of the workbench
        -- (navigation, other targets) keeps working.
        Failed(heightOrError, "CORE.EMBEDDED_SETTINGS_CREATION_FAILED")
        if not row.errorLabel then
            row.errorLabel = AddText(row, "GameFontNormalSmall", nil, COLORS.danger)
            row.errorLabel:SetPoint("TOPLEFT", 2, 0); row.errorLabel:SetPoint("RIGHT", -2, 0)
            row.errorLabel:SetWordWrap(true)
        end
        row.errorLabel:SetText(Core:Text("CORE.BUSINESS_SETTINGS_COULD_NOT_LOAD") .. tostring(heightOrError))
        row.errorLabel:Show()
        row.hostError = tostring(heightOrError)
        row:SetHeight(40)
        form:Advance(40, 10)
        return row
    end
    row.hostError = nil
    if row.errorLabel then row.errorLabel:Hide() end
    row:SetHeight(math.max(1, tonumber(heightOrError) or row:GetHeight() or 1))
    form:Advance(row:GetHeight(), 0)
    return row
end

local function RenderBusiness(form, parent, target)
    local details = target.details
    if details.description then form:Note(details.description) end
    if type(details.CreateSettingsPanel) == "function" then
        HostAddonPanel(form, parent, target)
    else
        form:Note(Core:Text("CORE.NO_ADDON_SPECIFIC_SETTINGS"))
    end
end

local function RefreshSettings(parent, context)
    if parent.cancelFieldDrag then parent.cancelFieldDrag(); parent.cancelFieldDrag = nil end
    -- The settings host follows the available right pane.  Individual controls
    -- may stay compact, but hosted plugin sections can use the spare width
    -- instead of leaving a narrow legacy panel stranded on the left.
    local availableWidth = context and context.surfaceAvailableWidth or parent:GetWidth()
    parent.content:SetWidth(math.max(1, availableWidth - Theme.Geometry.mainInset * 2 - Theme.Geometry.scrollbarGutter - Theme.Space.xxs))
    local targetID = AccountView:NormalizeSettingsTarget(AccountView.settingsTargetPageID or "general")
    local kitPage = Kit.pages[targetID]
    local business = not kitPage and ResolveBusinessTarget(targetID)
    if not (kitPage or business) then
        -- Unknown or unregistered target (e.g. an addon was disabled while
        -- its settings were open): land on 常规 instead of a blank host.
        targetID, kitPage = "general", Kit.pages.general
    end
    AccountView.settingsTargetPageID = targetID
    if parent.visibleSettingsTarget ~= targetID then
        parent.scroll:SetVerticalScroll(0)
        parent.visibleSettingsTarget = targetID
    end
    local form = Kit:Begin(parent, targetID)
    if kitPage then
        parent.heading:SetText(Core:Text(kitPage.titleKey))
        kitPage.Render(form, parent)
    else
        local title = (business.page and business.page.title) or business.title or Core:Text("CORE.ADDON_388")
        parent.heading:SetText(title .. Core:Text("CORE.SETTINGS_389"))
        RenderBusiness(form, parent, business)
    end
    Kit:Finish(form)
    local section = AccountView.settingsSection
    if section and form.root.anchors[section] then parent.scroll:SetVerticalScroll(form.root.anchors[section]) end
    AccountView.settingsSection = nil
end

AccountView._pages.settings = Core.Locale:Bind(function() return {
    id = "settings", title = Core:Text("CORE.SETTINGS"), order = 999, internal = true,
    Create = CreateSettings, Refresh = RefreshSettings,
} end)

-- Addon-specific settings blocks appear/disappear with their provider.
Core.Events:Register("ADDON_AVAILABILITY_CHANGED", AccountView._pages, function()
    AccountView:NotifyPageChanged("settings")
end)
-- The 项目操作 block also follows `display.readings` providers (the pin
-- operation, business-item-actions:5), which are not a declared feature.
for _, eventName in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED" }) do
    Core.Events:Register(eventName, AccountView._pages, function(_, descriptor)
        if type(descriptor) == "table" and descriptor.name == "display.readings" then AccountView:NotifyPageChanged("settings") end
    end)
end
-- Pages, entries and fields registered or removed while settings are open
-- (business addon late load / disable) repaint 页面与入口 and 字段与悬停.
for _, eventName in ipairs({ "ACCOUNT_VIEW_PAGE_REGISTERED", "ACCOUNT_VIEW_PAGE_UNREGISTERED" }) do
    Core.Events:Register(eventName, Kit, function()
        AccountView:NotifyPageChanged("settings")
    end)
end

Core.Capabilities:Register("account-preview-field-groups", 1)
Core.Capabilities:Register("settings-workbench", 2)

-- 悬浮显示 follows 信息条 in the Core group as two pages (2026-12-18):
-- 悬浮框 · 内容 (SettingsFloating.lua: frames and items) and 悬浮框 · 外观
-- (SettingsFloatingAppearance.lua: appearance and display conditions).
if Kit.pages.floating and not AccountView:IsCoreSettingsTarget("floating") then
    local pages = AccountView.CORE_SETTINGS_PAGES
    local at = #pages + 1
    for index, item in ipairs(pages) do if item.id == "bar" then at = index + 1 end end
    table.insert(pages, at, { id = "floating", titleKey = "SETTINGS.NAV_FLOATING_CONTENT" })
    if Kit.pages.floatingAppearance then
        table.insert(pages, at + 1, { id = "floatingAppearance", titleKey = "SETTINGS.NAV_FLOATING_APPEARANCE" })
    end
end
