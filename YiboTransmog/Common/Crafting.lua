local _, Addon = ...
local Hooks = Addon.ItemHooks
local Craft = { rows = setmetatable({}, { __mode = "k" }) }
Addon.Crafting = Craft

-- A crafter need not be able to wear the product. Keep the character-specific
-- tooltip state intact and use the underlying account result on both surfaces.
local function AccountState(item)
    if not item then return end
    local ok, result = pcall(Addon.Hints.Describe, Addon.Hints, item)
    if ok and type(result) == "table" then return result.accountState end
end

function Craft:Missing(item)
    local state = AccountState(item)
    return state == Addon.Model.STATE.UNCOLLECTED
        or (self.filterMode == "source" and state == Addon.Model.STATE.SAME_APPEARANCE)
end

function Craft:Icon(item)
    if not item or not Addon.Hints:IsActive("merchantBadge") then return end
    local state = AccountState(item)
    if state == Addon.Model.STATE.UNCOLLECTED then return Hooks.BADGE_ICON end
    if state == Addon.Model.STATE.SAME_APPEARANCE then return Hooks.OTHER_SOURCE_ICON end
    if state == Addon.Model.STATE.SOURCE_OWNED then return Hooks.OWNED_ICON end
end

-- Coalesce late skin layout, scroll callbacks and collection invalidation.
function Craft:Queue(rebuild)
    if not self.page or not self.page:IsVisible() then return end
    self.dirty = self.dirty or rebuild
    if self.pending then return end
    self.pending = true
    Addon.Collection:After(0, function()
        local dirty = self.dirty
        self.pending, self.dirty = nil, nil
        if self.page:IsVisible() and Addon.initialized then self:Refresh(dirty) end
    end)
end

function Craft:Attach(page, dropdown, output)
    self.page, self.output = page, output
    Hooks.crafting[output] = "output"
    output:HookScript("OnSizeChanged", function() self:Queue() end)
    page:HookScript("OnShow", function() self:Queue(true) end)
    page:HookScript("OnHide", function()
        self.filterMode = nil
        Hooks.PaintOutput(output, nil)
        for row in pairs(self.rows) do self:Clear(row) end
    end)
    if Menu and Menu.ModifyMenu and dropdown then
        Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", function(owner, root)
            if owner ~= dropdown then return end
            local function AddFilter(mode, label)
                root:CreateCheckbox(label, function() return self.filterMode == mode end, function()
                    if self.filterMode == mode then self.filterMode = nil else self.filterMode = mode end
                    self:Queue(true)
                end)
            end
            AddFilter("appearance", Addon:T("CRAFT.UNCOLLECTED"))
            AddFilter("source", Addon:T("CRAFT.SOURCE_UNCOLLECTED"))
        end)
    end
    self:Queue(true)
end

function Craft:Clear(row)
    local state = self.rows[row]
    if not state then return end
    if state.mark then state.mark:Hide() end
    if state.applied and state.label:GetWidth() == state.applied then state.label:SetWidth(state.width) end
    state.applied, state.item = nil, nil
    if state.tooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    state.tooltip = nil
end

local function Enter(row)
    local state = Craft.rows[row]
    local tip = GameTooltip
    if not state or not state.item or not tip or not Addon.Hints:IsActive("tooltip") then return end
    local ok, description = pcall(Addon.Hints.Describe, Addon.Hints, state.item)
    if not ok or not description or description.state == Addon.Model.STATE.NO_APPEARANCE then return end
    -- Keep native truncated-name or recipe lines. Never append to a different item.
    if tip:IsShown() then
        if not tip:IsOwned(row) and not tip:IsOwned(state.label) then return end
        if tip:GetItem() then return end
    else
        tip:SetOwner(row, "ANCHOR_RIGHT")
        tip:AddLine(state.name, 1, 1, 1, true)
        state.tooltip = true
    end
    Hooks:Watch(tip)
    Addon.Hints:ApplyTooltip(tip, state.item)
    tip:Show()
end

Craft.Enter = Enter

-- Measure the actual right-side regions, including unnamed percentage strings
-- supplied by skins. Never reposition the native icon, count, lock or skill-up.
local function Layout(row, state, count, rightControl)
    local label = state.label
    local left, right = label:GetLeft(), row:GetRight()
    if not left or not right then return end
    local edge = right - 4
    local function Reserve(region)
        if not region or region == label or region == count or region == state.mark or not region:IsShown() then return end
        if region ~= rightControl and region.GetText and (region:GetText() or "") == "" then return end
        local x = region:GetLeft()
        if x and x > left then
            local gap = region == rightControl and state.controlGap or 3
            edge = math.min(edge, x - gap)
        end
    end
    Reserve(rightControl)
    for _, region in ipairs({ row:GetRegions() }) do Reserve(region) end
    local size = math.min(16, math.floor(row:GetHeight()) - 2)
    local countWidth = count and count:IsShown() and (count:GetStringWidth() + 6) or 0
    local room = math.floor(edge - left - size - 4 - countWidth)
    if room < 20 or size < 9 then return end
    state.width = label:GetWidth()
    if state.width > room or state.width == 0 then
        label:SetWidth(room)
        state.applied = label:GetWidth()
    end
    local mark = state.mark or Hooks.CreateMark(row)
    state.mark = mark
    mark:ClearAllPoints()
    mark:SetPoint("RIGHT", row, "RIGHT", edge - right, 0)
    mark:SetSize(size, size)
    Hooks.ShowMark(mark, state.icon)
end

function Craft:Bind(row, label, count, rightControl, name, item, controlGap)
    local state = self.rows[row]
    if not state then
        Hooks.PaintOutput(row, nil)
        Hooks.crafting[row] = "row"
        state = { label = label }
        self.rows[row] = state
        if not self.enterEvent then row:HookScript("OnEnter", Enter) end
        row:HookScript("OnLeave", function()
            if state.tooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
            state.tooltip = nil
        end)
        row:HookScript("OnHide", function() self:Clear(row) end)
        row:HookScript("OnSizeChanged", function() self:Queue() end)
        if row.SetCraftableCount then hooksecurefunc(row, "SetCraftableCount", function() self:Queue() end) end
    end
    local keep = state.item == item and state.name == name and state.tooltip
    if keep then state.tooltip = nil end
    self:Clear(row)
    state.tooltip = keep
    state.controlGap = controlGap
    state.item, state.name, state.icon = item, name, self:Icon(item)
    if state.icon then Layout(row, state, count, rightControl) end
end
