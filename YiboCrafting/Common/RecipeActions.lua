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
    button.fullLabel = label
    if button == Actions.native then
        button:SetText(button.compact and "" or L(existing and "DEMAND_VIEW_SHORT" or "DEMAND_ADD_SHORT"))
        button.check:SetShown(button.compact and existing ~= nil and not reason)
    else button:SetText(label) end
    button:SetEnabled(not reason)
    button:SetState(reason and "disabled" or existing and "selected" or "default")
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
    panel.recipeHit:SetFrameLevel(panel.back:GetFrameLevel() + 1)
    panel.recipeHit:EnableMouse(true)
    panel.recipeHit:RegisterForClicks("AnyUp")
    panel.recipeHit:SetScript("OnClick", function(hit, button)
        if Combat() or not Supported() or not panel.entry then return end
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
    hit:SetShown(not not (Supported() and recipe and not Combat()))
    if not hit:IsShown() then return end
    local actions = Core.BusinessItemActions
    actions:Bind(hit, { owner = Addon.NAME, label = entry.name, menu = true, ctrlLeftSafe = true,
        GetIntent = function() if not Combat() then return button.readIntent() end end,
        payloads = { pin = function() return Addon.RecipePins:Ref(entry, plan and plan.crafter) end } })
    Core.UITheme:BindTooltip(hit, entry.name, actions:TooltipLines({}, hit))
end

local function Visible(frame)
    return frame and type(frame.IsShown) == "function" and not (frame.IsForbidden and frame:IsForbidden())
        and frame:IsShown() and (not frame.IsVisible or frame:IsVisible())
end

local function LegacyRow(row)
    local name = row.GetName and row:GetName()
    if not name or not name:match("^TradeSkillSkill[1-9]%d*$") or _G[name] ~= row then return false end
    for _ = 1, 20 do
        row = row:GetParent()
        if not Visible(row) then return false end
        if row == TradeSkillFrame then return true end
    end
    return false
end

-- Selection changes do not consistently fire TRADE_SKILL_UPDATE. Poll only
-- while open; read again on click, never cache a skill index.
local function Selection(row)
    if Visible(ProfessionsFrame) and Addon.RecipeDetails and Addon.RecipeDetails.NativeRecipe then
        return Addon.RecipeDetails:NativeRecipe(ProfessionsFrame.CraftingPage, row, Visible)
    end
    if Visible(TradeSkillFrame) then
        if row then
            if not Visible(row) then return end
            if LegacyRow(row) then return Addon.LegacyTradeSkill:RecipeAt(row:GetID()) end
            if Addon.ReadRecipeRow then return Addon.ReadRecipeRow(row, Visible) end
            return
        end
        local entry = Addon.LegacyTradeSkill:SelectedRecipe()
        local ala = TradeSkillFrame.Frame
        if entry and ala and ala.HookedFrame == TradeSkillFrame and Visible(ala.ScrollFrame) then
            if ala.selected_sid ~= entry.id or not ala.hash or type(ala.hash[entry.id]) ~= "number" then return end
        end
        return entry
    end
end

local function NativeIntent(row)
    if not Actions.open or Combat() then return nil, "NATIVE_SELECTION" end
    local ok, entry = pcall(Selection, row)
    return Intent(ok and entry or nil, Core.Characters:GetCurrentID(), 1)
end

-- Use the visible close button, not the outer art bounds (NDui insets both).
-- Offsets are in UIParent units; the profession window may be scaled separately.
local function Place(button, window)
    local legacy = window == TradeSkillFrame
    local close = window.CloseButton or (legacy and TradeSkillFrameCloseButton)
    local title = window.TitleText or (legacy and TradeSkillFrameTitleText)
        or (window.TitleContainer and window.TitleContainer.TitleText)
    local ala = legacy and window.Frame
    local scale = button:GetEffectiveScale()
    local ratio = window:GetEffectiveScale() / scale
    local left, top = window:GetLeft() * ratio, window:GetTop() * ratio
    local width = window:GetWidth() * ratio
    local right, y = width - 46 * ratio, (legacy and 23 or 15) * ratio
    if Visible(close) then
        local _, cy = close:GetCenter()
        right = math.min(right, close:GetLeft() * close:GetEffectiveScale() / scale - left - 5)
        y = top - cy * close:GetEffectiveScale() / scale
    end
    local function Reserve(control)
        if not Visible(control) then return end
        local r = control:GetEffectiveScale() / scale
        if control:GetTop() * r >= top - y - 10 and control:GetBottom() * r <= top - y + 10 then
            local x = control:GetLeft() * r - left
            if x > width / 2 then right = math.min(right, x - 5) end
        end
    end
    Reserve(ala and ala.HookedFrame == window and ala.ToggleButton)
    Reserve(window.SearchBox or (legacy and TradeSkillFrameSearchBox))
    local start = width / 2 + 60 * ratio
    if Visible(title) then
        local cx = title:GetCenter()
        local titleScale = title:GetParent():GetEffectiveScale() / scale
        start = math.max(start, (cx + title:GetStringWidth() / 2) * titleScale - left + 30 * ratio)
    end
    local space = right - start
    if space < 20 or y < 10 or y > 40 * ratio then return false end
    local compact = space < button.shortWidth
    if window ~= Actions.anchor or button.right ~= right or button.y ~= y or button.compact ~= compact then
        button.right, button.y, button.compact = right, y, compact
        button:SetSize(compact and 20 or button.shortWidth, 18)
        button.icon:SetShown(compact)
        button:ClearAllPoints()
        button:SetPoint("RIGHT", window, "TOPLEFT", right, -y)
        Actions.key = nil
    end
    return true
end

local function SameSelection(intent, current)
    return current and current.objectID == intent.objectID and current.conditions.professionID == intent.conditions.professionID
        and current.scope.characterID == intent.scope.characterID
end

-- Observe release after Core's outside-click dismissal. Never put a mouse
-- catcher over Blizzard's output button or change its click registrations.
local function OverRegion(region)
    if not Visible(region) then return false end
    if region.IsMouseOver then return region:IsMouseOver() end
    -- Some clients only expose IsMouseOver on frames, not font strings.
    local x, y = Core.Client:ReadCursorPosition()
    if not x or not y then return false end
    local scale = region:GetParent():GetEffectiveScale()
    x, y = x / scale, y / scale
    return x >= region:GetLeft() and x <= region:GetRight() and y >= region:GetBottom() and y <= region:GetTop()
end

local function OverRecipe(window)
    local focus = Core.Client:ReadMouseFocus()
    local form = window.CraftingPage and window.CraftingPage.SchematicForm
    local icon, title = TradeSkillSkillIcon, TradeSkillSkillName
    if form then icon, title = form.OutputIcon, form.RecipeName or form.Name end
    local ancestors = {}
    for _ = 1, 20 do
        if not Visible(focus) then return false end
        if window == TradeSkillFrame then
            if LegacyRow(focus) then return true, focus end
            if Addon.ReadRecipeRow and window.Frame and focus.Frame == window.Frame
                and type(focus.GetDataIndex) == "function" then return true, focus end
        end
        ancestors[focus] = true
        if focus == window then
            if window.CraftingPage and Addon.RecipeDetails.FindNativeRow then
                local row = Addon.RecipeDetails:FindNativeRow(window.CraftingPage, ancestors, Visible)
                if row then return true, row end
            end
            return OverRegion(icon) or OverRegion(title)
        end
        focus = focus:GetParent()
    end
end

local function NativeMenu()
    local window, source = Actions.anchor, Actions.driver
    if not window or not source:IsShown() or not Supported() or Combat() then return end
    local ok, over, row = pcall(OverRecipe, window)
    if not ok or not over then return end
    local intent = NativeIntent(row)
    if not intent then return end
    local function Current()
        return Actions.menuIntent == intent and Actions.anchor == window and Visible(window)
            and SameSelection(intent, NativeIntent(row))
    end
    Actions.menuIntent, Actions.menuRow = intent, row
    local entry = { id = intent.objectID, professionID = intent.conditions.professionID }
    local actions = Core.BusinessItemActions
    actions:Bind(source, { owner = Addon.NAME, menu = false,
        label = Addon.GoalTargets.SpellName(entry.id) or L("RECIPE_ID", entry.id),
        GetIntent = function() if Current() then return intent end end,
        payloads = { pin = function()
            if Current() then return Addon.RecipePins:Ref(entry, intent.scope.characterID) end
        end } })
    actions:OpenMenu(source)
end

function Actions:UpdateNative(force)
    local button = self.native
    local anchor = Visible(ProfessionsFrame) and ProfessionsFrame or Visible(TradeSkillFrame) and TradeSkillFrame
    local ok, placed = false, false
    if self.open and not Combat() and anchor then ok, placed = pcall(Place, button, anchor) end
    -- A crowded title strip must not disable middle-click on the recipe.
    local intent, reason = NativeIntent()
    local key = intent and (intent.scope.characterID .. ":" .. intent.conditions.professionID .. ":" .. intent.objectID) or reason
    local current = intent
    if self.menuRow then current = NativeIntent(self.menuRow) end
    if self.menuIntent and (anchor ~= self.anchor or not SameSelection(self.menuIntent, current)) then
        Core.BusinessItemActions:Unbind(self.driver)
        self.menuIntent, self.menuRow = nil, nil
    end
    self.anchor = anchor or nil
    if not ok or not placed then button:Hide(); self.key = nil; return end
    if force or key ~= self.key then self.key = key; Refresh(button) end
    button:Show()
end

function Actions:Initialize()
    if self.driver then return end
    if Supported() then Addon.RecipePins:Initialize() end
    local driver = CreateFrame("Frame")
    self.driver, self.native = driver, NewButton(UIParent, NativeIntent)
    local button, theme = self.native, Core.UITheme
    button.shortWidth = math.max(theme:GetIconTextColumnWidth(0, theme.Font.body, L("DEMAND_ADD_SHORT"), 1),
        theme:GetIconTextColumnWidth(0, theme.Font.body, L("DEMAND_VIEW_SHORT"), 1))
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetTexture("Interface\\AddOns\\YiboTaskHub\\Media\\YiboTaskHubIcon-32")
    button.icon:SetSize(16, 16)
    button.icon:SetPoint("CENTER")
    button.check = button:CreateTexture(nil, "OVERLAY")
    button.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    button.check:SetSize(13, 13)
    button.check:SetPoint("BOTTOMRIGHT")
    button:HookScript("OnEnter", function(self)
        theme:ShowTooltip(self, self.fullLabel, { L("RECIPE_MENU_HINT") })
    end)
    button:HookScript("OnLeave", function() GameTooltip:Hide() end)
    driver:HookScript("OnHide", function() Actions.menuIntent, Actions.menuRow = nil, nil end)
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
    driver:RegisterEvent("GLOBAL_MOUSE_UP")
    driver:SetScript("OnEvent", function(_, event, mouseButton)
        if event == "GLOBAL_MOUSE_UP" then
            if Actions.open and mouseButton == "MiddleButton" then NativeMenu() end
            return
        end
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
