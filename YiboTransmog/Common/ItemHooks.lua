local _, Addon = ...

-- Frame hooks that feed Common/Hints.lua. This is adapter code shared by
-- every target (like NativeCollection.lua): which mechanism runs is declared
-- by the target in Target.itemHooks =
--   { dataProcessor = bool, scriptHooks = bool }
-- dataProcessor: TooltipDataProcessor.AddTooltipPostCall(Item) covers every
--   tooltip frame that renders item data (bags, bank, merchant, loot, AH,
--   quest, mail, trade, chat links, journals, paper doll, comparison and
--   most bag addons, which call the same SetBagItem / SetHyperlink).
-- scriptHooks: the old architecture's OnTooltipSetItem on the named
--   tooltip frames below.
-- Both may run on one client; Hints marks each tooltip render so every line
-- is added once. Every global is checked before use and each install step
-- runs once (Install can be called again to pick up late frames).
local Hooks = { installed = {}, watched = setmetatable({}, { __mode = "k" }) }
Addon.ItemHooks = Hooks

Hooks.SCRIPT_TOOLTIPS = {
    "GameTooltip", "ItemRefTooltip",
    "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3",
    "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "ItemRefShoppingTooltip3",
    "WorldMapTooltip", "WorldMapCompareTooltip1", "WorldMapCompareTooltip2", "WorldMapCompareTooltip3",
}
Hooks.BADGE_ICON = "Interface\\AddOns\\YiboTransmog\\Media\\YiboTransmogIcon-16"

local function Secret(value) return type(issecretvalue) == "function" and issecretvalue(value) == true end

local function Usable(tooltip)
    if type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" then return false end
    if type(tooltip.IsForbidden) == "function" then
        local ok, forbidden = pcall(tooltip.IsForbidden, tooltip)
        if not ok or forbidden then return false end
    end
    return true
end

local function HookScript(frame, script, handler)
    if type(frame) ~= "table" or type(frame.HookScript) ~= "function" then return false end
    if type(frame.HasScript) == "function" then
        local ok, has = pcall(frame.HasScript, frame, script)
        if not ok or not has then return false end
    end
    return (pcall(frame.HookScript, frame, script, handler))
end

-- Render marks reset when the tooltip clears or hides.
function Hooks:Watch(tooltip)
    if self.watched[tooltip] then return end
    self.watched[tooltip] = true
    local function Clear(owner) Addon.Hints:ClearMark(owner) end
    HookScript(tooltip, "OnTooltipCleared", Clear)
    HookScript(tooltip, "OnHide", Clear)
end

-- Adds the hint lines for whatever item the tooltip shows.
function Hooks:Apply(tooltip, data, context)
    if not Usable(tooltip) then return 0 end
    self:Watch(tooltip)
    local item = Addon.Collection:ReadTooltipItem(tooltip, data)
    if not item then return 0 end
    local ok, added = pcall(Addon.Hints.ApplyTooltip, Addon.Hints, tooltip, item, context)
    return ok and added or 0
end

-- After a Set* call has returned the tooltip is already laid out: resize.
local function Relayout(tooltip, added)
    if added > 0 and type(tooltip.Show) == "function" and type(tooltip.IsShown) == "function" and tooltip:IsShown() then
        tooltip:Show()
    end
end

function Hooks:InstallDataProcessor()
    if self.installed.dataProcessor then return true end
    local types = type(Enum) == "table" and Enum.TooltipDataType or nil
    local processor = type(TooltipDataProcessor) == "table" and TooltipDataProcessor or nil
    if type(types) ~= "table" or types.Item == nil or not processor or type(processor.AddTooltipPostCall) ~= "function" then
        return false
    end
    local ok = pcall(processor.AddTooltipPostCall, types.Item, function(tooltip, data) Hooks:Apply(tooltip, data) end)
    self.installed.dataProcessor = ok or nil
    return ok
end

function Hooks:InstallScriptHooks()
    local count = 0
    self.installed.scripts = self.installed.scripts or {}
    for _, name in ipairs(self.SCRIPT_TOOLTIPS) do
        local tooltip = _G[name]
        if self.installed.scripts[name] then
            count = count + 1
        elseif type(tooltip) == "table" and HookScript(tooltip, "OnTooltipSetItem", function(owner) Hooks:Apply(owner) end) then
            self.installed.scripts[name] = true
            self:Watch(tooltip)
            count = count + 1
        end
    end
    return count
end

-- Carried bag slots get the sell line: the slot is known only from the
-- SetBagItem call (default bags and bag addons both use it).
function Hooks:InstallBagHook()
    if self.installed.bag or type(hooksecurefunc) ~= "function" then return self.installed.bag == true end
    local tooltip = _G.GameTooltip
    if type(tooltip) ~= "table" or type(tooltip.SetBagItem) ~= "function" then return false end
    hooksecurefunc(tooltip, "SetBagItem", function(owner, bagID)
        if Secret(bagID) then return end
        Relayout(owner, Hooks:Apply(owner, nil, { bag = bagID }))
    end)
    self.installed.bag = true
    return true
end

-- Merchant badges -------------------------------------------------------------

Hooks.badges = setmetatable({}, { __mode = "k" })

local function Badge(button, shown)
    local badge = Hooks.badges[button]
    if not shown then
        if badge then badge:Hide() end
        return
    end
    if not badge then
        badge = button:CreateTexture(nil, "OVERLAY")
        badge:SetSize(16, 16)
        badge:SetPoint("TOPLEFT", button, "TOPLEFT", -3, 3)
        badge:SetTexture(Hooks.BADGE_ICON)
        Hooks.badges[button] = badge
    end
    badge:Show()
end

function Hooks:IsMerchantShown()
    local frame = _G.MerchantFrame
    return type(frame) == "table" and type(frame.IsShown) == "function" and frame:IsShown() == true
end

-- Re-reads every visible merchant button (sale tab and buyback tab).
function Hooks:RefreshMerchant()
    if not self:IsMerchantShown() then return 0 end
    local enabled = Addon.Hints:IsActive("merchantBadge")
    local frame = _G.MerchantFrame
    local buyback = frame.selectedTab == 2
    local perPage = tonumber(MERCHANT_ITEMS_PER_PAGE) or 10
    local slots = math.max(perPage, tonumber(BUYBACK_ITEMS_PER_PAGE) or 12)
    local shown = 0
    for slot = 1, slots do
        local button = _G["MerchantItem" .. slot .. "ItemButton"]
        if type(button) == "table" then
            local link
            if enabled and type(button.IsShown) == "function" and button:IsShown() then
                if buyback then link = Addon.Collection:GetMerchantLink(slot, true)
                elseif slot <= perPage then
                    local index = type(button.GetID) == "function" and button:GetID() or nil
                    link = index and index > 0 and Addon.Collection:GetMerchantLink(index, false) or nil
                end
            end
            local new = link and Addon.Hints:IsNewAppearance(Addon.Hints:Describe(link)) or false
            Badge(button, new)
            if new then shown = shown + 1 end
        end
    end
    self.lastBadges = shown
    return shown
end

function Hooks:ClearMerchant()
    for _, badge in pairs(self.badges) do badge:Hide() end
end

function Hooks:InstallMerchant()
    if self.installed.merchant or type(hooksecurefunc) ~= "function" then return self.installed.merchant == true end
    local hooked = false
    for _, name in ipairs({ "MerchantFrame_UpdateMerchantInfo", "MerchantFrame_UpdateBuybackInfo" }) do
        if type(_G[name]) == "function" then
            hooksecurefunc(name, function() Hooks:RefreshMerchant() end)
            hooked = true
        end
    end
    if not hooked then return false end
    HookScript(_G.MerchantFrame, "OnHide", function() Hooks:ClearMerchant() end)
    self.installed.merchant = true
    return true
end

-- Quest reward summary ---------------------------------------------------------

Hooks.QUEST_WIDTH = 240

function Hooks:CreateQuestPanel(parent)
    local theme = Addon.Core.UITheme
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    theme:ApplyPixelBackdrop(panel)
    panel:SetBackdropColor(theme.Colors.panel[1], theme.Colors.panel[2], theme.Colors.panel[3], 0.95)
    panel:SetBackdropBorderColor(theme.Colors.lineSoft[1], theme.Colors.lineSoft[2], theme.Colors.lineSoft[3], 1)
    panel:SetPoint("TOPLEFT", parent, "TOPRIGHT", 4, -24)
    panel:SetWidth(self.QUEST_WIDTH)
    panel.lines = {}
    panel:Hide()
    return panel
end

-- Draws the summary for the open quest frame; hides when nothing to say.
function Hooks:RefreshQuest()
    local parent = _G.QuestFrame
    if type(parent) ~= "table" or not Addon.Hints:IsActive("questSummary")
        or not (type(parent.IsShown) == "function" and parent:IsShown()) then
        if self.questPanel then self.questPanel:Hide() end
        return nil
    end
    local summary = Addon.Hints:SummarizeQuest(Addon.Collection:GetQuestRewardSlots())
    local lines = Addon.Hints:QuestLines(summary)
    if #lines == 0 then
        if self.questPanel then self.questPanel:Hide() end
        return summary
    end
    local theme = Addon.Core.UITheme
    self.questPanel = self.questPanel or self:CreateQuestPanel(parent)
    local panel, top = self.questPanel, 10
    for index, line in ipairs(lines) do
        local text = panel.lines[index]
        if not text then
            text = theme:CreateText(panel, theme.Font.assist, theme.Colors.text, "LEFT")
            text:SetWordWrap(true)
            panel.lines[index] = text
        end
        local size = line.kind == "title" and theme.Font.body or theme.Font.assist
        local color = line.kind == "title" and theme.Colors.accent or line.kind == "item" and theme.Colors.text or theme.Colors.muted
        text:SetFont(STANDARD_TEXT_FONT, size)
        text:SetTextColor(color[1], color[2], color[3], 1)
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -top)
        text:SetWidth(self.QUEST_WIDTH - 20)
        text:SetText(line.text)
        text:Show()
        local height = math.max(size + 4, (text.GetStringHeight and text:GetStringHeight()) or 0)
        top = top + height + 4
    end
    for index = #lines + 1, #panel.lines do panel.lines[index]:Hide() end
    panel:SetHeight(top + 6)
    panel:Show()
    self.questLines = lines
    return summary
end

-- Events ------------------------------------------------------------------------

Hooks.EVENTS = { "MERCHANT_SHOW", "MERCHANT_UPDATE", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "QUEST_FINISHED", "ADDON_LOADED" }

function Hooks:OnEvent(event)
    if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        self:InstallMerchant()
        self:RefreshMerchant()
    elseif event == "QUEST_FINISHED" then
        if self.questPanel then self.questPanel:Hide() end
    elseif event == "ADDON_LOADED" then
        self:Install()
    else
        -- QuestFrame shows itself from the same event; draw on the next frame.
        if not Addon.Collection:After(0, function() Hooks:RefreshQuest() end) then self:RefreshQuest() end
    end
end

-- Data changed (new appearance, item data loaded): redraw open hint UI.
function Hooks:RefreshOpen()
    if self:IsMerchantShown() then self:RefreshMerchant() end
    if self.questPanel and self.questPanel:IsShown() then self:RefreshQuest() end
end

-- Idempotent; returns a summary of what is installed (for /ytm status and specs).
function Hooks:Install()
    local config = Addon.Target.itemHooks or {}
    if config.dataProcessor then self:InstallDataProcessor() end
    if config.scriptHooks then self:InstallScriptHooks() end
    self:InstallBagHook()
    self:InstallMerchant()
    if not self.frame and type(CreateFrame) == "function" then
        self.frame = CreateFrame("Frame")
        for _, event in ipairs(self.EVENTS) do pcall(self.frame.RegisterEvent, self.frame, event) end
        self.frame:SetScript("OnEvent", function(_, event) Hooks:OnEvent(event) end)
        Addon.Messages:Register(Addon.MESSAGE.DATA_CHANGED, Hooks, function() Hooks:RefreshOpen() end)
        Addon.Messages:Register(Addon.MESSAGE.ITEM_DATA_LOADED, Hooks, function() Hooks:RefreshOpen() end)
    end
    return self:GetStatus()
end

function Hooks:GetStatus()
    local scripts = 0
    for _ in pairs(self.installed.scripts or {}) do scripts = scripts + 1 end
    return { dataProcessor = self.installed.dataProcessor == true, scripts = scripts,
        bag = self.installed.bag == true, merchant = self.installed.merchant == true }
end
