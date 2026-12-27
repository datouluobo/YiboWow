local Addon, Core = _G.YiboCrafting, _G.YiboCore
if not (Core and Core.UITheme) then return end
local Theme = Core.UITheme
local Plan = {}
Addon.MaterialPlan = Plan

local SERVICE = "vault.items"
local SOURCES = { "bags", "bank" }
local EVENTS = { "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }
local SOURCE_KEYS = { bags = "PLAN_BAGS", bank = "PLAN_BANK" }

local function L(key, ...)
    return Core.Locale:Get(Addon.NAME, "UI." .. key, ...)
end

local function ReadInventory(plan)
    local contracts = Core.Contracts
    local ref = contracts:Resolve(SERVICE, { major = 1, minMinor = 1 })
    if not ref then return nil, "PLAN_VAULT_REQUIRED" end
    for _, name in ipairs({ "items.query", "source.bags", "source.bank" }) do
        if not contracts:Call(Addon.NAME, ref, "HasCapability", { name = name, minimumVersion = 1 }) then
            return nil, "PLAN_VAULT_REQUIRED"
        end
    end

    local inventory = {}
    for _, itemID in ipairs(plan.itemIDs) do
        local result = contracts:Call(Addon.NAME, ref, "Query", {
            itemID = itemID, scope = { mode = "characters", characterIDs = plan.characterIDs },
            sources = SOURCES, includeStale = true,
        })
        if not (type(result) == "table" and type(result.records) == "table" and type(result.coverage) == "table") then
            return nil, "PLAN_VAULT_FAILED"
        end
        local byCharacter, bagCoverage = {}, result.coverage.bags or {}
        for _, record in ipairs(result.records) do
            local locations = byCharacter[record.characterID] or {}
            byCharacter[record.characterID] = locations
            local stock = locations[record.source] or { observed = 0, stale = 0 }
            locations[record.source] = stock
            local status = record.state == "observed" and "observed" or "stale"
            stock[status] = stock[status] + record.quantity
        end
        inventory[itemID] = { byCharacter = byCharacter, bagCoverage = bagCoverage }
    end
    return inventory
end
-- Shared with Opportunities (craft-for-need material coverage).
Plan.ReadInventory = ReadInventory

function Plan:AppendLines(panel, lines, materials, itemName, unresolved)
    lines[#lines + 1] = { kind = "section", text = L("DIRECT_MATERIALS") }
    if not materials or #materials == 0 then
        lines[#lines + 1] = L("MATERIALS_UNKNOWN")
        return
    end
    local plan = panel.materialPlan
    if plan and plan.crafter and plan.quantity then
        if not plan.read then
            plan.inventory, plan.error = ReadInventory(plan)
            plan.read = true
        end
        lines[#lines + 1] = L(plan.error or "PLAN_INVENTORY_SNAPSHOT")
    elseif plan then
        lines[#lines + 1] = L(plan.quantity and "PLAN_SELECT_CRAFTER" or "PLAN_QUANTITY_INVALID")
    end

    for _, material in ipairs(materials) do
        local itemID, perCraft = material[1], material[2]
        local required = (plan and plan.quantity or 1) * perCraft
        local name = itemName(itemID, unresolved)
        local stock = plan and plan.crafter and plan.quantity and plan.inventory and plan.inventory[itemID]
        if not stock then
            lines[#lines + 1] = L("MATERIAL_QUANTITY", name, required)
        else
            local crafter = stock.byCharacter[plan.crafter]
            local bags = crafter and crafter.bags
            local coverage = stock.bagCoverage[plan.crafter]
            local scanStatus = coverage and coverage.scanStatus
            local observed = bags and bags.observed or 0
            local count = observed + (bags and bags.stale or 0)
            local need = L("PLAN_MATERIAL_NEEDED", name, required)
            local gap
            if scanStatus == "complete" then
                gap = L("PLAN_BAG_GAP", observed, math.max(0, required - observed))
            elseif scanStatus == "stale" then
                gap = L("PLAN_STALE_BAG_GAP", count, math.max(0, required - count))
            else
                gap = L("PLAN_BAG_GAP_UNKNOWN")
            end
            lines[#lines + 1] = need .. " · " .. gap
            local firstLocation = #lines + 1
            for _, id in ipairs(plan.characterIDs) do
                local locations = stock.byCharacter[id]
                for _, source in ipairs(SOURCES) do
                    local amount = locations and locations[source]
                    if amount then
                        local location = L(SOURCE_KEYS[source])
                        if amount.observed > 0 then
                            lines[#lines + 1] = { kind = "location", text = L("PLAN_LOCATION", plan.names[id], location, amount.observed) }
                        end
                        if amount.stale > 0 then
                            lines[#lines + 1] = { kind = "location", text = L("PLAN_STALE_LOCATION", plan.names[id], location, amount.stale) }
                        end
                    end
                end
            end
            if #lines < firstLocation then lines[#lines + 1] = { kind = "location", text = L("PLAN_NO_LOCATIONS") } end
        end
    end
end

function Plan:CreateControls(panel, back)
    local gap, inset = Theme.Space.xs, Theme.Space.sm
    local row = CreateFrame("Frame", nil, panel)
    row:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, -gap)
    row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -inset, -inset - Theme.Size.standard - gap)
    row:SetHeight(Theme.Size.standard)
    panel.materialControls = row
    row.quantity = Theme:CreateInput(row, {
        width = 88, numeric = true, maxLetters = 6,
        OnChanged = function(text)
            local plan = panel.materialPlan
            local quantity = #text <= 6 and text:match("^%d+$") and tonumber(text)
            plan.quantity = quantity and quantity > 0 and quantity or nil
            panel.renderDetails()
        end,
    })
    if Addon.RecipeActions then Addon.RecipeActions:CreateDetail(panel, row) else row.quantity:SetPoint("RIGHT") end
    local quantityLabel = Theme:CreateText(row, Theme.Font.body, Theme.Colors.text)
    quantityLabel:SetPoint("RIGHT", row.quantity, "LEFT", -gap, 0)
    quantityLabel:SetText(L("PLAN_CRAFT_COUNT"))
    row.crafter = Theme:CreateDropdown(row, nil, nil, "character")
    row.crafter:SetPoint("LEFT")
    row.crafter:SetPoint("RIGHT", quantityLabel, "LEFT", -Theme.Space.sm, 0)
    row.crafter:SetMenuPageSize(8)
    row.crafter:SetOnValueChanged(function(id)
        panel.materialPlan.crafter = id
        panel.renderDetails()
    end)
    row:Hide()
end

function Plan:Close(panel)
    if panel.materialPlan then
        for _, event in ipairs(EVENTS) do Core.Events:Unregister(event, panel) end
        panel.materialControls.crafter.menu:Hide()
        panel.materialPlan = nil
    end
end

function Plan:Configure(panel, back, options, sameRecipe)
    local row, materials = panel.materialControls, options.materials
    local previous = sameRecipe and panel.materialPlan
    local crafter = options.preferredCrafter or (previous and previous.crafter)
    local quantity = 1
    if previous then quantity = previous.quantity end
    self:Close(panel)

    local choices = { { label = L("PLAN_CRAFTER") } }
    local eligible = {}
    for _, character in ipairs(options.manufacturers) do
        eligible[character.id] = true
        choices[#choices + 1] = { value = character.id, label = options.names[character.id], class = character.class }
    end
    local active = Addon.RecipeActions ~= nil or (#choices > 1 and materials and #materials > 0)
    row:SetShown(active == true)
    panel.scroll:ClearAllPoints()
    panel.scroll:SetPoint("TOPLEFT", active and row or back, "BOTTOMLEFT", 0, -Theme.Space.xs)
    panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -Theme.Space.sm, Theme.Space.sm)
    if not active then return end

    local plan = { crafter = eligible[crafter] and crafter or (#choices == 2 and choices[2].value or nil),
        quantity = quantity, names = options.names, characterIDs = {}, itemIDs = {} }
    for _, character in ipairs(options.context.characters) do plan.characterIDs[#plan.characterIDs + 1] = character.id end
    local seen = {}
    for _, material in ipairs(materials or {}) do
        local itemID = material[1]
        if not seen[itemID] then plan.itemIDs[#plan.itemIDs + 1], seen[itemID] = itemID, true end
    end
    panel.materialPlan = plan
    row.crafter:SetOptions(choices)
    row.crafter:SetValue(plan.crafter)
    if not previous then row.quantity:SetValue(quantity) end
    local function Invalidate(_, descriptor, change)
        if descriptor.name == "action.demands" and Addon.RecipeActions and panel.materialPlan == plan then
            Addon.RecipeActions:RefreshDetail(panel)
            return
        end
        if descriptor.name ~= SERVICE or plan.queued then return end
        if type(change) == "table" and (change.source and not SOURCE_KEYS[change.source]
            or change.characterID and not plan.names[change.characterID]) then return end
        plan.queued = true
        local function Refresh()
            plan.queued = nil
            if panel.materialPlan ~= plan then return end
            plan.read, plan.inventory, plan.error = nil, nil, nil
            panel.renderDetails()
        end
        if C_Timer and C_Timer.After then C_Timer.After(0, Refresh) else Refresh() end
    end
    for _, event in ipairs(EVENTS) do Core.Events:Register(event, panel, Invalidate) end
end
