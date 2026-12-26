local _, Addon = ...
local Craft = Addon.Crafting

-- Forever and Retail share the Blizzard Professions tree and schematic form.
local function Product(info)
    if not info then return end
    local recipe = Professions.GetHighestLearnedRecipe(info) or info
    local id = recipe.recipeID
    if (issecretvalue and issecretvalue(id)) or not id then return end
    local ok, output = pcall(C_TradeSkillUI.GetRecipeOutputItemData, id)
    if ok and output then
        local link = output.hyperlink
        if issecretvalue and issecretvalue(link) then return end
        if type(link) == "string" and link:find("item:%d+") then return link end
    end
    local valid, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, id, false)
    if valid and schematic then
        local item = schematic.outputItemID
        if issecretvalue and issecretvalue(item) then return end
        if type(item) == "number" and item > 0 then return item end
    end
end

-- Copy only matching branches. Keep the original provider intact for unchecking
-- and let Blizzard continue to own search, skill filters and recipe selection.
local function Project(source, target, selected)
    local first, match, divider, hasUnlearned
    for _, child in ipairs(source:GetNodes()) do
        local data = child:GetData()
        if data.isDivider then
            divider = target:Insert(data)
        elseif data.categoryInfo then
            local branch = target:Insert(data)
            local start, found = Project(child, branch, selected)
            if start then
                if divider then hasUnlearned = true end
                first, match = first or start, match or found
                branch:SetCollapsed(child:IsCollapsed())
            else
                target:Remove(branch)
            end
        elseif data.recipeInfo and Craft:Missing(Product(data.recipeInfo)) then
            target:Insert(data)
            first = first or data.recipeInfo
            if selected == data.recipeInfo.recipeID then match = data.recipeInfo end
        end
    end
    if divider and not hasUnlearned then target:Remove(divider) end
    return first, match
end

local function Filter(list)
    local box = list.ScrollBox
    local current = box:GetDataProvider()
    if not current or not current.GetRootNode then return end
    if not Craft.filterMode and not Craft.projection then return end
    if current ~= Craft.projection then Craft.source = current end
    local provider = Craft.source
    local first, match
    if Craft.filterMode then
        provider = CreateTreeDataProvider()
        first, match = Project(Craft.source:GetRootNode(), provider:GetRootNode(), list:GetPreviousRecipeID())
    end
    Craft.projection = Craft.filterMode and provider or nil
    if provider ~= current then
        box:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
        list.NoResultsText:SetShown(provider:IsEmpty())
        if Craft.filterMode then
            if first then list:SelectRecipe(match or first, false)
            else
                list:ClearSelectedRecipe()
                Craft.page.SchematicForm:Init(nil)
                Craft.page:ValidateControls()
            end
        else
            Craft.page:Refresh(Craft.page.professionInfo)
            Craft.source = nil
        end
    end
end

local function Bind(row, node)
    local data = node and node:GetData()
    local info = data and data.recipeInfo
    if not info or not row.Label then Craft:Clear(row); return end
    Craft:Bind(row, row.Label, row.Count, row.LockedIcon, info.name, Product(info))
end

function Craft:Refresh(dirty)
    local list, form = self.page.RecipeList, self.page.SchematicForm
    if dirty then Filter(list) end
    list.ScrollBox:ForEachFrame(Bind)
    local info = form:GetRecipeInfo()
    local item = info and (self.outputRecipe == info.recipeID and self.outputLink or Product(info))
    Addon.ItemHooks.PaintOutput(self.output, item)
end

function Craft:Install()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local list, form = page and page.RecipeList, page and page.SchematicForm
    local box = list and list.ScrollBox
    if self.page or not box or not box.ForEachFrame or not form or not form.OutputIcon or not ScrollUtil then return end
    self:Attach(page, list.FilterDropdown, form.OutputIcon)
    -- Blizzard replaces OnEnter every time a ScrollBox button is recycled.
    if EventRegistry and EventRegistry.RegisterCallback then
        self.enterEvent = true
        EventRegistry:RegisterCallback("Professions.RecipeListOnEnter", function(_, row) self.Enter(row) end, self)
    end
    ScrollUtil.AddInitializedFrameCallback(box, function(_, row, node)
        Bind(row, node)
        self:Queue()
    end, nil, false)
    hooksecurefunc(box, "SetDataProvider", function(_, provider)
        if provider ~= self.projection then self:Queue(true) end
    end)
    hooksecurefunc(form, "Init", function() self:Queue() end)
    if Professions.SetupOutputIcon then
        hooksecurefunc(Professions, "SetupOutputIcon", function(button, transaction, output)
            if button ~= self.output then return end
            self.outputRecipe = transaction:GetRecipeID()
            local link = output and output.hyperlink
            self.outputLink = not (issecretvalue and issecretvalue(link)) and link or nil
            self:Queue()
        end)
    end
    if Professions.SetDefaultFilters then
        hooksecurefunc(Professions, "SetDefaultFilters", function()
            if self.filterMode then self.filterMode = nil; self:Queue(true) end
        end)
    end
end
