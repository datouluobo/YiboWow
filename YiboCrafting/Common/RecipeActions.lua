local Addon, Core = _G.YiboCrafting, _G.YiboCore
local Actions = {}
Addon.RecipeActions = Actions
local function L(key, ...) return Core.Locale:Get(Addon.NAME, key, ...) end
local function Combat() return InCombatLockdown and InCombatLockdown() end

local function Supported()
    return Core:CheckAPIVersion(16) and Core:HasCapability("business-item-actions", 5)
        and Core:HasCapability("business-providers", 1) and Core.BusinessItemActions and Core.Contracts
end

local function Intent(entry, id, quantity)
    if not Supported() then return nil, "UPGRADE_CORE_FOREVER" end
    if not Addon.GoalTargets.ref then return nil, "DEMAND_UNAVAILABLE" end
    if not entry then return nil, "NATIVE_SELECTION" end
    if not id then return nil, "CHARACTER_PROFESSION_REQUIRED" end
    if not quantity then return nil, "VALID_QUANTITY_REQUIRED" end
    local recipe = Addon.GoalTargets.Recipe(entry.professionID, entry.id)
    if not recipe then return nil, "RECIPE_REQUIRED" end
    local character = Core.Characters:Get(id, { identityOnly = true })
    if not character or not Addon.GoalTargets:CanCraft(character, Core.DataDomains:Get(id, "professions"), entry.professionID, entry.id) then
        return nil, "RECIPE_NOT_LEARNED"
    end
    local outputs = recipe.outputItemIDs or recipe.products or {}
    return { providerID = Addon.GoalTargets.PROVIDER, objectID = entry.id,
        scope = { mode = "character", characterID = id }, conditions = { professionID = entry.professionID,
            outputItemID = entry.outputItemID or outputs[1], quantity = quantity, executorMode = "character", mode = "craft-times" } }
end

local function Refresh(button, clicked)
    local intent, reason
    if clicked and button == Actions.native then Actions.key = nil end
    if Combat() then reason = "DEMAND_COMBAT" else intent, reason = button.readIntent() end
    local ref = intent and Core.Contracts:Resolve("action.demands", { major = 1 })
    local existing, err
    if ref then existing, err = Core.Contracts:Call(Addon.NAME, ref, "Lookup", { intent = intent }) end
    if not ref or err then reason = reason or "DEMAND_UNAVAILABLE" end
    local label = L(existing and "DEMAND_VIEW" or "DEMAND_ADD")
    button:SetText(label)
    button:SetEnabled(not reason)
    button:SetState(reason and "disabled" or "default")
    button.reason = reason
    button.hint:SetShown(reason ~= nil)
    if reason then Core.UITheme:BindTooltip(button.hint, label, { L(reason) }) end
    if not clicked or reason then return end
    local result
    if not existing then
        result, err = Core.Contracts:Call(Addon.NAME, ref, "Add", { intent = intent })
        if result and result.existing then existing = result end
        if result and result.needsConfiguration then
            result, err = Core.Contracts:Call(Addon.NAME, ref, "Configure", { intent = intent })
        elseif result and result.message then Core:Print(result.message) end
    end
    if existing then result, err = Core.Contracts:Call(Addon.NAME, ref, "Locate", { id = existing.id }) end
    if not result then Core:Print(err or L("DEMAND_UNAVAILABLE")) end
    if button:IsShown() then Refresh(button) end
end

local function NewButton(parent, readIntent)
    local theme = Core.UITheme
    local width = math.max(theme:GetIconTextColumnWidth(0, theme.Font.body, L("DEMAND_ADD"), 1),
        theme:GetIconTextColumnWidth(0, theme.Font.body, L("DEMAND_VIEW"), 1))
    local button = theme:CreateButton(parent, width, L("DEMAND_ADD"), "secondary")
    button.readIntent = readIntent
    -- Disabled buttons do not receive mouse enter on every client.
    button.hint = CreateFrame("Frame", nil, button)
    button.hint:SetAllPoints(button)
    button.hint:EnableMouse(true)
    button:SetScript("OnClick", function(self) Refresh(self, true) end)
    return button
end

function Actions:CreateDetail(panel, row)
    row.demand = NewButton(row, function()
        local plan = panel.materialPlan
        return Intent(panel.entry, plan and plan.crafter, plan and plan.quantity)
    end)
    row.demand:SetPoint("RIGHT")
    row.quantity:SetPoint("RIGHT", row.demand, "LEFT", -Core.UITheme.Space.sm, 0)
    panel.recipeIcon = panel:CreateTexture(nil, "ARTWORK")
    local size = Core.UITheme.Size.standard
    panel.recipeIcon:SetSize(size, size)
    panel.recipeIcon:SetPoint("LEFT", panel.back, "RIGHT", Core.UITheme.Space.xs, 0)
    panel.title:SetPoint("TOPLEFT", panel.recipeIcon, "TOPRIGHT", Core.UITheme.Space.xs, 0)
    panel.recipeHit = CreateFrame("Button", nil, panel)
    panel.recipeHit:SetPoint("TOPLEFT", panel.recipeIcon)
    panel.recipeHit:SetPoint("BOTTOMRIGHT", panel.title)
    panel.recipeHit:RegisterForClicks("AnyUp")
    panel.recipeHit:SetScript("OnClick", function(hit, button)
        if button == "MiddleButton" then Core.BusinessItemActions:OpenMenu(hit)
        else Core.BusinessItemActions:Handle(hit, button) end
    end)
end

function Actions:RefreshDetail(panel)
    self.detail = panel
    local entry, plan = panel.entry, panel.materialPlan
    local button = panel.materialControls.demand
    Refresh(button)
    local recipe = Addon.GoalTargets.Recipe(entry.professionID, entry.id)
    local icon = entry.icon or (recipe and recipe.productIcon) or entry.spellIcon
    panel.recipeIcon:SetTexture(icon or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(entry.id))
        or (GetSpellTexture and GetSpellTexture(entry.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local hit = panel.recipeHit
    hit:SetShown(not not (Supported() and recipe))
    if not hit:IsShown() then return end
    local actions = Core.BusinessItemActions
    actions:Bind(hit, { owner = Addon.NAME, label = entry.name, menu = true, ctrlLeftSafe = true,
        GetIntent = function() if not Combat() then return button.readIntent() end end,
        payloads = { pin = function() return Addon.RecipePins:Ref(entry, plan and plan.crafter) end } })
    Core.UITheme:BindTooltip(hit, entry.name, actions:TooltipLines({}, hit))
end

local function Visible(frame)
    return frame and type(frame.IsShown) == "function" and not (frame.IsForbidden and frame:IsForbidden()) and frame:IsShown()
end

-- Selection changes do not consistently fire TRADE_SKILL_UPDATE. Poll only
-- while open; read again on click, never retain a row or a row index.
local function Selection()
    local modern = Visible(ProfessionsFrame) and ProfessionsFrame.CraftingPage
    if modern and C_TradeSkillUI then
        local form = modern.SchematicForm
        local api = C_TradeSkillUI
        if not Visible(modern) or not Visible(form) or api.IsTradeSkillReady() ~= true then return end
        if api.IsTradeSkillLinked() ~= false then return end
        for _, key in ipairs({ "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
            if api[key] and api[key]() ~= false then return end
        end
        local info = form:GetRecipeInfo()
        if not info or info.learned ~= true or info.isDummyRecipe then return end
        if Addon.Store.Integer and not Addon.Store:Integer(info.recipeID, 1, 2147483647) then return end
        local base = api.GetBaseProfessionInfo()
        local profession = api.GetProfessionInfoByRecipeID(info.recipeID)
        local id = base.parentProfessionID or base.professionID
        if Addon.Store.Integer and not Addon.Store:Integer(id, 1, 2147483647) then return end
        if id ~= (profession.parentProfessionID or profession.professionID) then return end
        return { professionID = id, id = info.recipeID }
    end
    if Visible(TradeSkillFrame) then return Addon.LegacyTradeSkill:SelectedRecipe() end
end

local function NativeIntent()
    if not Actions.open or Combat() then return nil, "NATIVE_SELECTION" end
    local ok, entry = pcall(Selection)
    return Intent(ok and entry or nil, Core.Characters:GetCurrentID(), 1)
end

function Actions:UpdateNative(force)
    local button = self.native
    if not self.open or Combat() then button:Hide(); return end
    local anchor = Visible(ProfessionsFrame) and ProfessionsFrame or Visible(TradeSkillFrame) and TradeSkillFrame or UIParent
    if anchor == UIParent and self.anchor and self.anchor ~= UIParent then
        button:Hide()
        self.key = nil
        return
    end
    if anchor ~= self.anchor or force then
        self.anchor = anchor
        button:ClearAllPoints()
        -- Outside the title strip: no overlap with reskinned tabs or filters.
        if anchor == UIParent then button:SetPoint("TOP", UIParent, "TOP", 0, -60)
        else button:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, Core.UITheme.Space.xs) end
    end
    local intent, reason = NativeIntent()
    local key = intent and (intent.scope.characterID .. ":" .. intent.conditions.professionID .. ":" .. intent.objectID) or reason
    if force or key ~= self.key then self.key = key; Refresh(button) end
    button:Show()
end

function Actions:Initialize()
    if self.driver then return end
    if Supported() then Addon.RecipePins:Initialize() end
    local driver = CreateFrame("Frame")
    self.driver, self.native = driver, NewButton(UIParent, NativeIntent)
    self.native:SetClampedToScreen(true)
    self.native:SetFrameStrata("DIALOG")
    self.native:Hide()
    driver:Hide()
    local elapsed = 0
    driver:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 0.2 then elapsed = 0; Actions:UpdateNative() end
    end)
    for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
        driver:RegisterEvent(event)
    end
    driver:SetScript("OnEvent", function(_, event)
        if event == "TRADE_SKILL_SHOW" then Actions.open = true
        elseif event == "TRADE_SKILL_CLOSE" or event == "PLAYER_LEAVING_WORLD" then
            Actions.open, Actions.key, Actions.anchor = nil, nil, nil
            Actions.native:ClearAllPoints()
        end
        if (event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED") and Actions.detail and Actions.detail.entry then
            Actions:RefreshDetail(Actions.detail)
        end
        driver:SetShown(Actions.open == true and event ~= "PLAYER_REGEN_DISABLED" and not Combat())
        if driver:IsShown() then Actions:UpdateNative(true) else Actions.native:Hide() end
    end)
    for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
        Core.Events:Register(event, self, function(_, descriptor)
            if descriptor.name == "action.demands" then Actions.key = nil end
        end)
    end
end
