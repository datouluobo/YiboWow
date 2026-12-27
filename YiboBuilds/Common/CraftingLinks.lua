local Addon = _G.YiboBuilds
local Links = {}
Addon.CraftingLinks = Links
local SERVICE = "crafting.recipes"

function Links:Resolve()
    if self.contracts then return self.contracts:Resolve(SERVICE, {major = 1, minMinor = 0}) end
end

function Links:Initialize()
    if self.contracts then return end
    local core = Addon.Core
    local contracts = core.Contracts
    if not (core:HasCapability("business-services", 1) and contracts
        and type(contracts.Resolve) == "function" and type(contracts.Call) == "function"
        and type(core.AccountView.GetVisibleCharacters) == "function"
        and type(core.Events and core.Events.Register) == "function") then return end
    self.contracts = contracts
    local function Changed(_, descriptor)
        if descriptor.name == SERVICE and descriptor.version.major == 1 then
            core.AccountView:NotifyPageChanged(Addon.PAGE_ID)
        end
    end
    for _, event in ipairs({"BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED"}) do
        core.Events:Register(event, self, Changed)
    end
end

function Links:Render(parent, top, width, products, context, preferredID)
    local host = parent.craftingLinks
    if host then host:Hide() end
    local service = products and next(products) and self:Resolve()
    if not service then return top end
    local core, items, roster, names = Addon.Core, {}, {}, {}
    local theme = core.UITheme
    local realm = context.scope and context.scope:match("^realm:(.+)$")
    for _, character in ipairs(core.AccountView:GetVisibleCharacters({identityOnly = true})) do
        if not realm or character.realm == realm then
            roster[#roster + 1] = character.id
            names[character.id] = core.Characters:FormatName(character, {nameMode = "short", realmMode = realm and "omit" or "full"})
        end
    end
    for itemID in pairs(products) do items[#items + 1] = itemID end
    table.sort(items)
    local result = self.contracts:Call(Addon.NAME, service, "LookupProducts", {itemIDs = items, characterIDs = roster})
    if not (type(result) == "table" and type(result.recipes) == "table" and #result.recipes > 0) then return top end

    local labels = {}
    for _, recipe in ipairs(result.recipes) do
        if not labels[recipe.itemID] then
            local info = core.ItemResolver:GetInfo(recipe.itemID)
            local fallback = products[recipe.itemID]
            labels[recipe.itemID] = info and info.name or type(fallback) == "string" and fallback
                or Addon:T("CRAFTING.PRODUCT_ID", recipe.itemID)
        end
    end
    table.sort(result.recipes, function(a, b)
        local left, right = labels[a.itemID], labels[b.itemID]
        if left ~= right then return left < right end
        if a.itemID ~= b.itemID then return a.itemID < b.itemID end
        if a.professionID ~= b.professionID then return a.professionID < b.professionID end
        return a.recipeID < b.recipeID
    end)
    local gap = theme.Space.xs
    if not host then
        host = CreateFrame("Frame", nil, parent)
        parent.craftingLinks = host
        host.rows = {}
        host.heading = theme:CreateText(host, theme.Font.body, theme.Colors.accent)
        host.heading:SetPoint("TOPLEFT")
        host.heading:SetText(Addon:T("CRAFTING.HEADING"))
    end
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -top)
    host:SetWidth(math.max(1, width - 16))
    host:Show()
    local y = theme.Size.standard
    local linkText = Addon:T("CRAFTING.VIEW_RECIPE")
    local linkWidth = theme:GetIconTextColumnWidth(0, theme.Font.body, linkText, 1)
    for i, recipe in ipairs(result.recipes) do
        local row = host.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, host)
            host.rows[i] = row
            row.button = theme:CreateButton(row, linkWidth, linkText, "secondary")
            row.button:SetPoint("TOPRIGHT")
            row.product = theme:CreateText(row, theme.Font.body, theme.Colors.text)
            row.product:SetPoint("TOPLEFT", 0, -gap)
            row.product:SetPoint("TOPRIGHT", row.button, "TOPLEFT", -gap, -gap)
            row.product:SetWordWrap(true)
            row.makers = theme:CreateText(row, theme.Font.assist, theme.Colors.muted)
            row.makers:SetPoint("TOPLEFT", row.product, "BOTTOMLEFT", 0, -gap)
            row.makers:SetWordWrap(true)
        end
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", 0, -y)
        local roleNames, crafter = {}, recipe.characterIDs[1]
        for _, id in ipairs(recipe.characterIDs) do
            roleNames[#roleNames + 1] = names[id]
            if id == preferredID then crafter = id end
        end
        row.product:SetText(labels[recipe.itemID])
        row.makers:SetWidth(math.max(1, width - 16))
        row.makers:SetText(Addon:T("CRAFTING.MAKERS", table.concat(roleNames, Addon:T("CRAFTING.LIST_SEPARATOR"))))
        row.button:SetScript("OnClick", function()
            local current = self:Resolve()
            local opened = current and self.contracts:Call(Addon.NAME, current, "OpenRecipe", {
                itemID = recipe.itemID, professionID = recipe.professionID, recipeID = recipe.recipeID, characterID = crafter,
            })
            if not opened then Addon:Print(Addon:T("CRAFTING.RECIPE_UNAVAILABLE")) end
        end)
        row:Show()
        local height = math.max(theme.Size.standard, row.product:GetStringHeight() + row.makers:GetStringHeight() + 2 * gap)
        row:SetHeight(height)
        y = y + height + gap
    end
    for i = #result.recipes + 1, #host.rows do host.rows[i]:Hide() end
    host:SetHeight(y)
    return top + y
end
