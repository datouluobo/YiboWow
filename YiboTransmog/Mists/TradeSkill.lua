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

-- alaTradeSkill 505r.261224: the row index addresses the filtered spell
-- list, not the Blizzard skill list. Unlearned recipes have no skill index.
local function AlaProduct(frame, sid)
    if type(sid) ~= "number" then return end
    local index = frame.hash and frame.hash[sid]
    if type(index) == "number" then return Product(index) end
    local prof = __ala_meta__ and __ala_meta__.prof
    local agent = prof and prof.DT and prof.DT.DataAgent
    if agent and type(agent.get_cid_by_sid) == "function" then
        local ok, id = pcall(agent.get_cid_by_sid, sid)
        if ok and type(id) == "number" and id > 0 then return id end
    end
end

local function PaintAlaRow(row, selected, outputItem)
    local frame = row.Frame
    local sid = frame.list[row:GetDataIndex()]
    -- prev_sid is set after ala finishes writing the title, count and ranks.
    if row:IsVisible() and sid and sid == row.prev_sid then
        local item = outputItem
        if sid ~= selected then item = AlaProduct(frame, sid) end
        if item then
            local ranks = (row.Note:GetText() or "") ~= "" and row.Note or nil
            Craft:Bind(row, row.Title, row.Num, ranks, row.Title:GetText(), item, 10)
            return
        end
    end
    Craft:Clear(row)
end

local function GetLine(row) return row end

local function RefreshAla(page)
    local frame = page.Frame
    local scroll = frame and frame.HookedFrame == page and frame.ScrollFrame
    if not scroll or type(scroll.HandleLineByRawIndex) ~= "function"
        or type(scroll.UpdateLines) ~= "function" or type(frame.list) ~= "table" then return end
    if Craft.alaScroll ~= scroll then
        Craft.alaScroll = scroll
        -- A pending collection refresh may precede ala's deferred row writes.
        -- Schedule after the last batch, including a first draw already queued.
        local batch = 0
        local function AfterLines()
            batch = batch + 1
            local current = batch
            Addon.Collection:After(0, function()
                if current == batch and scroll:IsVisible() and Addon.initialized then RefreshAla(page) end
            end)
        end
        scroll:HookScript("OnShow", AfterLines)
        hooksecurefunc(scroll, "UpdateLines", AfterLines)
        AfterLines()
    end
    if not scroll:IsVisible() then return end
    -- ALA reuses TradeSkillSkillIcon, but its selection is a spell ID, not
    -- page.selectedSkill. Resolve even when the selected row is off screen.
    local selected = frame.selected_sid
    local outputItem = AlaProduct(frame, selected)
    -- Only learned recipes can populate the native production button.
    local learned = frame.hash and type(frame.hash[selected]) == "number"
    Addon.ItemHooks.PaintOutput(Craft.output, learned and outputItem or nil)
    local i = 1
    while true do
        local row = scroll:HandleLineByRawIndex(i, GetLine)
        if not row then break end
        if row.Frame == frame and row.Title and row.Num and row.Note and row.GetDataIndex then
            PaintAlaRow(row, selected, outputItem)
        end
        i = i + 1
    end
    return true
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
    if RefreshAla(self.page) then return end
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
