local _, Addon = ...
local Craft = Addon.Crafting

-- The classic list uses absolute skill indices, not recipe spell IDs. Keep
-- native click, modified click and crafting actions bound to those indices.
local function Product(index)
    if not index or index < 1 then return end
    local name, kind, count, _, _, ups = GetTradeSkillInfo(index)
    if not name or kind == "header" or kind == "subheader" then return end
    local ok, link = pcall(GetTradeSkillItemLink, index)
    if ok and type(link) == "string" and link:find("item:%d+") then return link, name, kind, count, ups end
end

local function Matches()
    local indices = {}
    for index = 1, GetNumTradeSkills() do
        if Craft:Missing(Product(index)) then indices[#indices + 1] = index end
    end
    return indices
end

local function ShowRecipe(row, index, name, kind, count, ups)
    row:SetID(index)
    row:ClearNormalTexture()
    local highlight = row:GetHighlightTexture()
    if highlight then highlight:SetTexture("") end
    row.SubSkillRankBar:Hide()
    row.SubSkillRankBar.currentRank = nil
    local color = TradeSkillTypeColor[kind]
    if color then
        row:SetNormalFontObject(color.font)
        row.r, row.g, row.b = color.r, color.g, color.b
        row.count:SetVertexColor(color.r, color.g, color.b)
    end
    row:SetText(" " .. name)
    row.count:SetText(count and count > 0 and ("[" .. count .. "]") or "")
    row.skillup:SetShown(kind == "optimal" and (ups or 0) > 1)
    row.skillup.countText:SetText(ups or "")
    row.isHighlighted = index == GetTradeSkillSelectionIndex()
    if row.isHighlighted then
        row:LockHighlight()
        TradeSkillHighlightFrame:SetPoint("TOPLEFT", row, "TOPLEFT")
        TradeSkillHighlightFrame:Show()
    else row:UnlockHighlight() end
    row:Show()
end

function Craft:Refresh(dirty)
    local scroll, limit = TradeSkillListScrollFrame, TRADE_SKILLS_DISPLAYED
    if dirty and not self.filterMode and self.indices then
        self.indices = nil
        TradeSkillFrame_Update(self.page)
    end
    if self.filterMode then
        if dirty or not self.indices then
            self.indices = Matches()
            local selected = GetTradeSkillSelectionIndex()
            local found = false
            for _, index in ipairs(self.indices) do if index == selected then found = true; break end end
            if not found and self.indices[1] then TradeSkillFrame_SetSelection(self.indices[1]) end
        end
        FauxScrollFrame_Update(scroll, #self.indices, limit, TRADE_SKILL_HEIGHT)
        TradeSkillHighlightFrame:Hide()
    end
    local offset = FauxScrollFrame_GetOffset(scroll)
    if self.filterMode then offset = math.min(offset, math.max(0, #self.indices - limit)) end
    for i = 1, limit do
        local key = "TradeSkillSkill" .. i
        local row, label = _G[key], _G[key .. "Text"]
        self:Clear(row)
        local index = self.filterMode and self.indices[i + offset] or nil
        if not self.filterMode and row:IsShown() then index = row:GetID() end
        local item, name, kind, count, ups = Product(index)
        if self.filterMode then
            if item then
                ShowRecipe(row, index, name, kind, count, ups)
                label:SetWidth(math.min(label:GetStringWidth(), row:GetWidth() - 64))
            else row:Hide() end
        end
        if item then self:Bind(row, label, row.count, row.skillup, name, item) end
    end
    local item = Product(self.page.selectedSkill)
    if self.filterMode and #self.indices == 0 then
        item = nil
        self.empty = true
        TradeSkillDetailScrollFrame:Hide()
        TradeSkillCreateButton:Disable()
        TradeSkillCreateAllButton:Disable()
    elseif self.empty then
        self.empty = nil
        TradeSkillDetailScrollFrame:Show()
        if item then TradeSkillFrame_SetSelection(self.page.selectedSkill) end
    end
    Addon.ItemHooks.PaintOutput(self.output, item)
end

function Craft:Install()
    if self.page or not TradeSkillFrame or not TradeSkillSkillIcon or not TradeSkillListScrollFrame then return end
    self:Attach(TradeSkillFrame, TradeSkillFrame.FilterDropdown, TradeSkillSkillIcon)
    hooksecurefunc("TradeSkillFrame_Update", function()
        if self.page:IsVisible() then self:Refresh(false) end
    end)
    hooksecurefunc("TradeSkillFrame_SetSelection", function() self:Queue() end)
    TradeSkillFrame:HookScript("OnEvent", function(_, event)
        if event == "TRADE_SKILL_UPDATE" or event == "TRADE_SKILL_SHOW" then self:Queue(true) end
    end)
end
