local _, NS = ...
local Guide = NS.Guide
local STEP = 156
function Guide:StateColor(state)
    local colors = YiboCore.UITheme.Colors
    if state == "collected" then return colors.accent end
    if state == "uncollected" then return colors.warning end
    return state == "unknown" and colors.muted or colors.text
end

-- Journal IDs, not display IDs. Tune the full-body camera inside the existing viewport.
local distances = {
    [70] = 1.16, [71] = 1.16, [72] = 1.16, [73] = 1.16, [74] = 1.16,
    [76] = 1.18, [101] = 1.18, [102] = 1.18, [103] = 1.18,
    [3037] = 1.30, [3067] = 1.30, [3089] = 1.24, [3090] = 1.24,
    [3085] = 1.42, [3111] = 0.80, [3130] = 1.70,
}

local function frameModel(model, id)
    local distance = distances[id] or 1
    if model.SetPortraitZoom then pcall(model.SetPortraitZoom, model, 0) end
    if not (model.SetCamDistanceScale and pcall(model.SetCamDistanceScale, model, distance)) and model.SetModelScale then
        pcall(model.SetModelScale, model, 1 / distance)
    end
    if model.RefreshCamera then pcall(model.RefreshCamera, model) end
    if model.SetFacing then pcall(model.SetFacing, model, 0.65) end
end

local function clearModel(slot)
    slot.binding, slot.pending = nil, nil
    if slot.model then
        slot.model:Hide()
        pcall(slot.model.SetScript, slot.model, "OnModelLoaded", nil)
        pcall(slot.model.ClearModel, slot.model)
    end
end

local function release(slot)
    slot.row = nil
    clearModel(slot)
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
    local token, id = slot.binding, slot.row.id
    local applying, requested, notified = false, false, false
    local function ready()
        if slot.binding ~= token or applying or not requested then return end
        if model.IsLoaded then
            if not model:IsLoaded() then return end
        elseif not notified then return end
        if model.GetDisplayInfo and model:GetDisplayInfo() ~= display then return end
        if model.GetModelFileID then
            local file = model:GetModelFileID()
            if type(file) ~= "number" or not (file > 0) then return end
        end
        applying = true
        frameModel(model, id)
        applying = false
        model:SetAlpha(1)
        slot.icon:Hide()
        slot.placeholder:Hide()
        token.ready = true
    end
    model:SetAlpha(0)
    model:Show()
    pcall(model.SetScript, model, "OnModelLoaded", function()
        notified = true
        pcall(ready)
    end)
    if model:SetDisplayInfo(display) == false then clearModel(slot); return end
    requested = true
    pcall(ready)
    if not token.ready and C_Timer and C_Timer.After then
        C_Timer.After(0.5, function()
            if slot.binding == token and not token.ready then pcall(ready) end
        end)
    end
end

local function bindArt(slot, retry)
    local row = slot.row
    -- Forever 71619: these journal entries can return both a green texture and
    -- a loaded placeholder mesh. Recheck both native assets before enabling them.
    if row.id >= 3120 and row.id <= 3124 then
        slot.icon:Hide()
        slot.placeholder:Hide()
        if not slot.artName then
            local theme = YiboCore.UITheme
            slot.artName = theme:CreateText(slot, theme.Font.body, theme.Colors.text, "CENTER")
            slot.artName:SetPoint("TOPLEFT", 8, -3)
            slot.artName:SetPoint("BOTTOMRIGHT", -8, 43)
            slot.artName:SetWordWrap(true)
        end
        slot.artName:SetText(row.name)
        slot.artName:Show()
        return
    end
    if slot.artName then slot.artName:Hide() end
    local spell = row.spell
    if not spell then spell = select(2, NS.CollectionState:ReadGuideEntry(row.id, row.record.ids.spellIDs or {})) end
    local icon, display = NS.CollectionState:GuideArt(row.id, spell)
    local ok, accepted = pcall(slot.icon.SetTexture, slot.icon, icon)
    if not icon or not ok or accepted == false then slot.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
    slot.icon:ClearAllPoints()
    slot.icon:SetSize(58, 58)
    slot.icon:SetPoint("TOP", 0, -26)
    slot.placeholder:Show()
    slot.icon:Show()
    if not slot.models then return end
    local token = {}
    slot.pending = nil
    if display then
        slot.binding = token
        if not pcall(modelFor, slot, display) then clearModel(slot) end
    elseif not retry and C_Timer and C_Timer.After then
        slot.pending = token
        C_Timer.After(0.5, function()
            if slot.pending == token then bindArt(slot, true) end
        end)
    end
end

local function softenEdge(slot)
    if slot.state == "default" and not slot.actionHovered then
        slot:SetBackdropBorderColor(unpack(YiboCore.UITheme.Colors.lineSoft))
    end
end

local function layoutCaption(slot, width)
    local theme = YiboCore.UITheme
    local inner = width - 12
    local badge = theme:MeasureText(theme.Font.assist, slot.badge:GetText())
    local available = inner - badge - 4
    local inline = theme:MeasureText(theme.Font.body, slot.row.name) <= available
    slot.label:ClearAllPoints()
    slot.label:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 6, inline and 11 or 22)
    slot.label:SetSize(inline and available or inner, 20)
    slot.badge:ClearAllPoints()
    slot.badge:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -6, inline and 11 or 2)
    slot.badge:SetSize(math.min(inner, badge), 20)
end

local function createSlot(body)
    local theme = YiboCore.UITheme
    local slot = theme:CreateButton(body, 1, "", "secondary")
    slot.caption = slot:CreateTexture(nil, "BORDER")
    slot.caption:SetPoint("BOTTOMLEFT", 1, 1)
    slot.caption:SetPoint("BOTTOMRIGHT", -1, 1)
    slot.caption:SetHeight(41)
    slot.label:SetJustifyH("LEFT")
    slot.label:SetWordWrap(false)
    slot.badge = theme:CreateText(slot, theme.Font.assist, theme.Colors.text, "RIGHT")
    slot.badge:SetWordWrap(false)
    slot:HookScript("OnLeave", softenEdge)
    slot.icon = slot:CreateTexture(nil, "ARTWORK")
    -- A texture request can succeed yet resolve to no pixels. Keep a known asset underneath.
    slot.placeholder = slot:CreateTexture(nil, "BORDER")
    slot.placeholder:SetAllPoints(slot.icon)
    slot.placeholder:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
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
                slot:ClearAllPoints()
                slot:SetPoint("TOPLEFT", self.body, "TOPLEFT", col * self.cell, -line * STEP)
                slot:SetSize(self.cell - 6, STEP - 6)
                local rebound = slot.row ~= row or slot.models ~= models
                if rebound then
                    release(slot)
                    slot.row, slot.models = row, models
                    slot:SetText(row.name)
                    slot.badge:SetText(Guide:Label("states", row.state))
                    slot.badge:SetTextColor(unpack(self:StateColor(row.state)))
                    slot:Show()
                    bindArt(slot)
                end
                if rebound or slot.captionCell ~= self.cell then
                    layoutCaption(slot, self.cell - 6)
                    slot.captionCell = self.cell
                end
                local selected, colors = row.id == self.focus, YiboCore.UITheme.Colors
                slot:SetState(selected and "selected" or "default")
                softenEdge(slot)
                slot.caption:SetColorTexture(unpack(selected and colors.selected or colors.chrome))
                slot.label:SetTextColor(unpack(selected and colors.accent or colors.text))
            end
        end
    end
    for i = used + 1, #self.slots do if self.slots[i].row then release(self.slots[i]) end end
end

function Guide:GridHeight(width, widthFor)
    self.results = NS.CatalogStats:Filter(self.snapshot, self.filter)
    local theme, minimum = YiboCore.UITheme, 158
    for _, state in ipairs(self.options.states) do
        minimum = math.max(minimum, theme:MeasureText(theme.Font.assist, self:Label("states", state)) + 18)
    end
    local fullColumns = math.max(1, math.floor(width / minimum))
    width = widthFor(math.ceil(#self.results / fullColumns) * STEP)
    self.columns = math.max(1, math.floor(width / minimum))
    self.cell = math.floor(width / self.columns)
    if self.locate then
        for i, row in ipairs(self.results) do
            if row.id == self.locate then
                self.focus, self.offsets.book = row.id, math.floor((i - 1) / self.columns) * STEP
                break
            end
        end
        self.locate = nil
    end
    return math.max(1, math.ceil(#self.results / self.columns) * STEP), width
end
