local _, NS = ...
local Guide = NS.Guide
local STEP = 156
local colors = { collected = "61e6b1", uncollected = "ffc474", unknown = "c4cbd5" }

local function release(slot)
    slot.binding, slot.row = nil, nil
    if slot.model then
        slot.model:Hide()
        pcall(slot.model.SetScript, slot.model, "OnModelLoaded", nil)
        pcall(slot.model.ClearModel, slot.model)
    end
    if GameTooltip and GameTooltip:IsOwned(slot) then GameTooltip:Hide() end
    slot:Hide()
end

function Guide:Release()
    for _, slot in ipairs(self.slots or {}) do if slot.row then release(slot) end end
end

local function modelFor(slot, display)
    local model = slot.model
    if slot.unsupported then return end
    if not model then
        slot.unsupported = true
        model = CreateFrame("PlayerModel", nil, slot)
        model:Hide()
        if not (model.ClearModel and model.SetDisplayInfo) then return end
        model:EnableMouse(false)
        model:SetPoint("TOPLEFT", slot, "TOPLEFT", 3, -3)
        model:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -3, 43)
        slot.model, slot.unsupported = model, nil
    end
    local token = {}
    slot.binding = token
    local function ready()
        if slot.binding ~= token or model.IsLoaded and not model:IsLoaded() then return end
        if model.GetDisplayInfo and model:GetDisplayInfo() ~= display then return end
        slot.icon:Hide()
        model:SetAlpha(1)
    end
    model:SetAlpha(0)
    model:SetScript("OnModelLoaded", function() pcall(ready) end)
    model:Show()
    model:SetDisplayInfo(display)
    if model.SetFacing then model:SetFacing(0.65) end
    if model.IsLoaded then ready() end
end

local function createSlot(body)
    local theme = YiboCore.UITheme
    local slot = theme:CreateButton(body, 1, "", "secondary")
    slot.label:ClearAllPoints()
    slot.label:SetPoint("BOTTOMLEFT", 4, 22)
    slot.label:SetPoint("BOTTOMRIGHT", -4, 22)
    slot.label:SetHeight(20)
    slot.label:SetWordWrap(false)
    slot.badge = theme:CreateText(slot, theme.Font.assist, theme.Colors.text, "CENTER")
    slot.badge:SetPoint("BOTTOM", 0, 5)
    slot.icon = slot:CreateTexture(nil, "ARTWORK")
    slot.icon:SetSize(58, 58)
    slot.icon:SetPoint("TOP", 0, -26)
    slot:HookScript("OnEnter", function(self)
        if not self.row or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.row.name .. "  #" .. self.row.id)
        for _, line in ipairs(self.row.tip) do GameTooltip:AddLine(line, 1, 1, 1, true) end
        local standing = Guide:Standing(self.row)
        if standing then GameTooltip:AddLine(standing, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    slot:HookScript("OnLeave", function(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    slot:SetScript("OnClick", function(self)
        Guide.focus, Guide.detail = self.row.id, self.row.id
        Guide.offsets.detail = 0
        Guide:Draw()
    end)
    return slot
end

function Guide:BindGrid()
    if not self.visible or self.mode ~= "book" or self.drawing then return end
    local scroll = self.scroll
    local offset, height = scroll:GetVerticalScroll(), scroll:GetHeight()
    local first = math.floor(offset / STEP)
    local last = math.ceil((offset + height) / STEP) - 1
    local used = 0
    local models = NS:GetSettings().collectionStatus.showModels
    for line = first, last do
        for col = 0, self.columns - 1 do
            local row = self.results[line * self.columns + col + 1]
            if row and line * STEP + STEP - 6 > offset then
                used = used + 1
                local slot = self.slots[used] or createSlot(self.body)
                self.slots[used] = slot
                if slot.row ~= row or slot.models ~= models then
                    release(slot)
                    slot.row, slot.models = row, models
                    slot:SetText(row.name)
                    slot.badge:SetText("|cff" .. colors[row.state] .. Guide:Label("states", row.state) .. "|r")
                    local icon, display = NS.CollectionState:GuideArt(row.id, row.spell)
                    slot.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                    slot.icon:Show()
                    slot:Show()
                    if models and display and not pcall(modelFor, slot, display) then
                        slot.binding = nil
                        if slot.model then
                            slot.model:Hide()
                            pcall(slot.model.SetScript, slot.model, "OnModelLoaded", nil)
                            pcall(slot.model.ClearModel, slot.model)
                        end
                        slot.icon:Show()
                    end
                end
                slot:SetState(row.id == self.focus and "selected" or "default")
                slot:ClearAllPoints()
                slot:SetPoint("TOPLEFT", self.body, "TOPLEFT", col * self.cell, -line * STEP)
                slot:SetSize(self.cell - 6, STEP - 6)
            end
        end
    end
    for i = used + 1, #self.slots do if self.slots[i].row then release(self.slots[i]) end end
end

function Guide:GridHeight(width)
    self.columns = math.max(1, math.floor(width / 158))
    self.cell = math.floor(width / self.columns)
    self.results = NS.CatalogStats:Filter(self.snapshot, self.filter)
    if self.locate then
        for i, row in ipairs(self.results) do
            if row.id == self.locate then
                self.focus, self.offsets.book = row.id, math.floor((i - 1) / self.columns) * STEP
                break
            end
        end
        self.locate = nil
    end
    return math.max(1, math.ceil(#self.results / self.columns) * STEP)
end
