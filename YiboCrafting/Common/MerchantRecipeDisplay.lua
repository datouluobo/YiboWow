local Addon, Core = _G.YiboCrafting, _G.YiboCore
local Display, Recipes = {}, Addon.MerchantRecipes
Addon.MerchantRecipeDisplay = Display

local function L(key, ...)
    return Core.Locale:Get(Addon.NAME, "UI." .. key, ...)
end

local function OnSaleTab()
    return MerchantFrame and MerchantFrame:IsShown() and MerchantFrame.selectedTab == 1
end

local marks, bound, merchantButtons = {}, {}, {}
local function IsReadable(value)
    return type(issecretvalue) ~= "function" or not issecretvalue(value)
end

local markerAtlases = {
    learned = "common-icon-checkmark",
    unlearned = "common-icon-redx",
}
local markers = {
    learned = "|A:" .. markerAtlases.learned .. ":14:14|a",
    mixed = "|cffffd34e○|r",
    unlearned = "|A:" .. markerAtlases.unlearned .. ":14:14|a",
    unknown = "|cffb1b6bd?|r",
}

local function SkillText(level, maximum)
    if not IsReadable(level) or type(level) ~= "number" or level < 0 or level % 1 ~= 0 then return "—" end
    if not IsReadable(maximum) or type(maximum) ~= "number" or maximum < math.max(1, level)
        or maximum % 1 ~= 0 then return tostring(level) end
    return level .. "/" .. maximum
end

local corners = { "TOPRIGHT", "TOPLEFT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local function BadgeCorner()
    local db = Addon.Store and Addon.Store.db
    local saved = db and db.settings.badgeCorner
    for index, point in ipairs(corners) do
        if saved == point then return point, index end
    end
    return corners[1], 1
end

-- Only publish a unique output for an actual teaching item, never a spell row.
local products, tips = {}, setmetatable({}, { __mode = "k" })
local events
local function Publish(button, product, replay)
    if not products[button] and not product then return end
    local mark = marks[button]
    if not replay and products[button] == product and mark.sentAnchor == mark.anchor and mark.sentMail == mark.mail then return end
    mark.sentAnchor, mark.sentMail = mark.anchor, mark.mail
    products[button] = product
    if events then
        events:Fire("RECIPE_PRODUCT_CELL_CHANGED_V1", button, product, product and mark.anchor,
            product and mark.host, product and mark.mail)
    end
end

local rewards = setmetatable({}, { __mode = "k" })
local function Position(mark, button, row)
    local point = row and "RIGHT" or BadgeCorner()
    if mark.anchor == point and not rewards[button] then return end
    mark.anchor = point
    mark:ClearAllPoints()
    if row then
        mark:SetPoint("RIGHT", button, "LEFT", 1, 0)
    else
        local x = point:find("LEFT") and 1 or -1
        local y = point:find("TOP") and -1 or 1
        local icon = rewards[button] and (button.Icon or button.icon) or mark.host or button
        if rewards[button] == "choice" and point == "TOPLEFT" then x = 13 end
        mark:SetPoint(point, icon, point, x, y)
    end
end

local function CornerLabel()
    local point = BadgeCorner()
    return L("CORNER_" .. point)
end

function Display.CreateSettingsPanel(parent, context)
    local button = parent.craftingCorner
    if not button then
        button = context.createButton(parent, 200, CornerLabel())
        parent.craftingCorner = button
        button:SetPoint("TOPLEFT", 12, -12)
        button:SetScript("OnClick", function(control)
            local _, index = BadgeCorner()
            Addon.Store.db.settings.badgeCorner = corners[index % #corners + 1]
            control:SetText(CornerLabel())
            for owner, mark in pairs(marks) do
                if mark.anchor ~= "RIGHT" then Position(mark, owner, false) end
                if mark.onCorner then mark.onCorner(owner, mark.anchor) end
                if products[owner] then Publish(owner, products[owner]) end
            end
        end)
        context.bindTooltip(button, L("LEARNING_STATE"), { L("BADGE_LEGEND") })
    end
    button:SetText(CornerLabel())
    button:Show()
    return 56
end

local function Mark(button, state, row, host)
    local mark = marks[button]
    if not state then
        if mark then mark:Hide() end
        return
    end
    if mark and host and host ~= mark.host then mark:Hide(); mark = nil end
    if not mark then
        mark = CreateFrame("Frame", nil, host or button)
        mark.host = host
        mark:SetSize(19, 19)
        mark:SetFrameLevel((host or button):GetFrameLevel() + 5)
        mark:EnableMouse(false)
        mark.icon = mark:CreateTexture(nil, "OVERLAY")
        mark.icon:SetSize(17, 17)
        mark.icon:SetPoint("CENTER")
        mark.text = mark:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        mark.fontFace = mark.text:GetFont()
        mark.text:SetPoint("CENTER")
        marks[button] = mark
    end
    Position(mark, button, row)
    local atlas = markerAtlases[state]
    if atlas then
        mark.icon:SetAtlas(atlas)
    else
        mark.text:SetFont(mark.fontFace, state == "mixed" and 22 or 19, "THICKOUTLINE")
        mark.text:SetText(markers[state])
    end
    mark.icon:SetShown(atlas ~= nil)
    mark.text:SetShown(atlas == nil)
    mark:Show()
end

local function Roster()
    return Core.Characters:GetCurrentID(), Core.Characters:GetAllCached({ identityOnly = true })
end

function Display:Bind(button, item, row, host, surface)
    if not button then return end
    local recipe = Recipes:Find(item)
    bound[button] = recipe or nil
    Mark(button, recipe and Recipes:Summarize(recipe, Roster()), row, host)
    local product
    if recipe then
        marks[button].mail = surface == "mail"
        if surface ~= "vault" and not rewards[button] and (type(item) == "number" or item:find("item:%d+")) then
            product = recipe.productID
        end
    end
    Publish(button, product)
end

local function RefreshMerchant()
    if not (MerchantFrame and MerchantFrame:IsShown()) then return end
    local sales = OnSaleTab()
    for slot = 1, math.max(MERCHANT_ITEMS_PER_PAGE, BUYBACK_ITEMS_PER_PAGE or 0) do
        local button = _G["MerchantItem" .. slot .. "ItemButton"]
        if button then
            merchantButtons[button] = true
            local link
            if button:IsShown() then
                if sales and slot <= MERCHANT_ITEMS_PER_PAGE and button.hasItem then
                    link = GetMerchantItemLink(button:GetID())
                elseif not sales and GetBuybackItemLink and slot <= (BUYBACK_ITEMS_PER_PAGE or 0) then
                    link = GetBuybackItemLink(slot)
                end
            end
            Display:Bind(button, link)
        end
    end
end

-- QuestInfo sets the ID after quality; DialogueUI uses a separate pool and
-- index. Read only completed bindings, never a captured item from a timer.
local rewardHooks = setmetatable({}, { __mode = "k" })
local rewardPending, rewardClosed, nativeHook
local function NativeReward(button)
    local native = QuestInfoRewardsFrame
    if not native or not native.RewardButtons or (QuestInfoFrame and QuestInfoFrame.questLog) then return false end
    for _, slot in ipairs(native.RewardButtons) do
        if slot == button then return true end
    end
    return false
end

local function ClearReward(button)
    Display:Bind(button)
    rewards[button] = nil
end

local function ClearRewards()
    for button in pairs(rewards) do ClearReward(button) end
end

local function RefreshRewards()
    ClearRewards()
    if rewardClosed or not (GetQuestItemLink or GetQuestItemInfo) then return end
    local native, frame = QuestInfoRewardsFrame, DUIQuestFrame
    local showNative = native and native.RewardButtons and native:IsVisible() and not (QuestInfoFrame and QuestInfoFrame.questLog)
    local pool = frame and frame.itemButtonPool
    local showDialogue = pool and pool.ProcessActiveObjects and frame.IsVisible and frame:IsVisible()
    if not showNative and not showDialogue then return end
    local id = GetQuestID and GetQuestID()
    local function Bind(button, dialogue)
        if not button or not button.IsVisible or not button:IsVisible() or (button.IsForbidden and button:IsForbidden()) then return end
        local kind = button.type
        if kind ~= "reward" and kind ~= "choice" then return end
        if button.objectType and button.objectType ~= "item" then return end
        if not dialogue and button.questID and id and button.questID ~= id then return end
        local index = button.index
        if not dialogue then index = button:GetID() end
        if type(index) ~= "number" or index < 1 then return end
        if not button.objectType and (dialogue or kind ~= "choice" or not GetQuestItemInfoLootType
            or GetQuestItemInfoLootType(kind, index) ~= 0) then return end
        if not rewardHooks[button] and button.HookScript then
            button:HookScript("OnHide", ClearReward)
            rewardHooks[button] = true
        end
        rewards[button] = dialogue and kind or "native"
        -- Keep the exact variant; only use the current slot's numeric ID
        -- when the client has not supplied a link yet. Pool IDs can be stale.
        local ok, item = pcall(GetQuestItemLink, kind, index)
        if not ok or not IsReadable(item) or type(item) ~= "string" or not item:find("item:%d+") then
            local loaded, _, _, _, _, _, slotID = pcall(GetQuestItemInfo, kind, index)
            item = loaded and IsReadable(slotID) and type(slotID) == "number" and slotID > 0 and slotID or nil
        end
        local itemID = type(item) == "string" and tonumber(item:match("item:(%d+)")) or item
        if dialogue and button.itemID and button.itemID ~= itemID then item = nil end
        Display:Bind(button, item)
    end
    if showNative then
        for _, button in ipairs(native.RewardButtons) do Bind(button, false) end
    end
    if showDialogue and (not id or not frame.questID or frame.questID == id) then
        pcall(pool.ProcessActiveObjects, pool, function(button) Bind(button, true) end)
    end
end

local function QueueRewards()
    if rewardPending or rewardClosed or not C_Timer or not C_Timer.After then return end
    rewardPending = true
    C_Timer.After(0, function()
        rewardPending = nil
        RefreshRewards()
    end)
end

local function InstallRewards()
    if not hooksecurefunc then return end
    if not nativeHook and type(QuestInfo_Display) == "function" then
        nativeHook = pcall(hooksecurefunc, "QuestInfo_Display", QueueRewards)
        if QuestInfoRewardsFrame and QuestInfoRewardsFrame:IsVisible() then QueueRewards() end
    end
    local frame = DUIQuestFrame
    if frame and not rewardHooks[frame] and type(frame.FormatRewards) == "function" then
        rewardHooks[frame] = pcall(hooksecurefunc, frame, "FormatRewards", QueueRewards)
        if rewardHooks[frame] and frame.HookScript then frame:HookScript("OnShow", QueueRewards) end
        if frame.IsVisible and frame:IsVisible() then QueueRewards() end
    end
end

local function RewardEvent(event)
    if event == "QUEST_FINISHED" or event == "QUEST_PROGRESS" then
        rewardClosed = true
        ClearRewards()
    elseif event == "QUEST_DETAIL" or event == "QUEST_COMPLETE" then
        rewardClosed = false
        ClearRewards()
        InstallRewards()
        QueueRewards()
    elseif event == "QUEST_ITEM_UPDATE" or next(rewards) then
        QueueRewards()
    end
end

function Display:Refresh()
    if not self.installed then return end
    local currentID, characters = Roster()
    for button, recipe in pairs(bound) do
        if button:IsShown() then Mark(button, Recipes:Summarize(recipe, currentID, characters), marks[button].anchor == "RIGHT") end
    end
end

local function ClearMerchant()
    for button in pairs(merchantButtons) do Display:Bind(button) end
end

-- Crop a transparent corner of the TOC icon. Inline spacing participates in
-- AddDoubleLine sizing and disappears with the line on tooltip reuse.
local spacer = [[|TInterface\AddOns\YiboCrafting\Media\YiboCraftingIcon-128:1:%d:0:0:128:128:2:4:2:4|t]]
local measure
local function LayoutNames(rows, options)
    if #rows == 0 then return end
    if not measure then
        measure = UIParent:CreateFontString(nil, "OVERLAY", "GameTooltipText")
        measure:Hide()
    end
    local widest = 0
    for _, row in ipairs(rows) do
        row.name = Core.Characters:DisplayName(row.character, options)
        measure:SetText(row.name)
        row.width = measure:GetStringWidth()
        widest = math.max(widest, row.width)
    end
    measure:SetText(markers.unknown)
    local questionOffset = (14 - measure:GetStringWidth()) / 2
    for _, row in ipairs(rows) do
        local gap = widest + 4 - row.width + (row.state == "unknown" and questionOffset or 0)
        row.name = row.name .. spacer:format(math.max(1, math.floor(gap + 0.5))) .. markers[row.state]
    end
end

local applied = setmetatable({}, { __mode = "k" })
function Display:AddTooltip(tooltip, item)
    if not tooltip or tooltip:IsForbidden() or applied[tooltip] or not IsReadable(item) or tooltip:NumLines() < 1 then return end
    if item == nil and tooltip.GetItem then
        local _, link = tooltip:GetItem()
        item = link
    end
    local recipe = Recipes:Find(item)
    if not recipe then return end
    local currentID, characters = Roster()
    local badge, rows, profession = Recipes:Summarize(recipe, currentID, characters)
    applied[tooltip] = true
    tooltip:AddLine(" ")
    tooltip:AddLine(markers[badge] .. " " .. L("MERCHANT_RECIPE_HEADER", profession or L("PROFESSION_" .. recipe.professionID)))
    local current = currentID and Core.Characters:Get(currentID, { identityOnly = true })
    local nameOptions = { nameMode = "short", realmMode = "sameRealm", referenceRealm = current and current.realm }
    LayoutNames(rows, nameOptions)
    for _, row in ipairs(rows) do
        local r, g, b = Core.Characters:GetDisplayColor(row.character)
        tooltip:AddDoubleLine(row.name,
            SkillText(row.skillLevel, row.maxSkillLevel), r, g, b, 1, 1, 1)
    end
    if events and recipe.productID and (type(item) == "number" or item:find("item:%d+")) then
        tips[tooltip] = recipe.productID
        events:Fire("RECIPE_PRODUCT_TOOLTIP_V1", tooltip, recipe.productID)
    end
    return true
end

local function AddTooltip(tooltip, item)
    return Display:AddTooltip(tooltip, item)
end

local watched = setmetatable({}, { __mode = "k" })
local function WatchTooltip(tooltip)
    if watched[tooltip] then return end
    watched[tooltip] = true
    tooltip:HookScript("OnTooltipCleared", function(tip) applied[tip], tips[tip] = nil, nil end)
end

local function InstallTooltip(tooltip)
    WatchTooltip(tooltip)
    pcall(tooltip.HookScript, tooltip, "OnTooltipSetItem", AddTooltip)
    tooltip:HookScript("OnShow", AddTooltip)
    if tooltip.SetHyperlink then
        hooksecurefunc(tooltip, "SetHyperlink", function(tip, link)
            if AddTooltip(tip, link) then tip:Show() end
        end)
    end
    if tooltip.SetSpellByID then
        hooksecurefunc(tooltip, "SetSpellByID", function(tip, id)
            if IsReadable(id) and type(id) == "number" and AddTooltip(tip, "spell:" .. id) then tip:Show() end
        end)
    end
end

local function InstallMerchant()
    if Display.merchantInstalled or not (MerchantFrame and GetMerchantItemLink and MERCHANT_ITEMS_PER_PAGE
        and MerchantFrame_UpdateMerchantInfo and MerchantFrame_UpdateBuybackInfo) then return end
    Display.merchantInstalled = true
    hooksecurefunc("MerchantFrame_UpdateMerchantInfo", RefreshMerchant)
    hooksecurefunc("MerchantFrame_UpdateBuybackInfo", RefreshMerchant)
    if type(MerchantFrame_UpdateItemQualityBorders) == "function" then
        hooksecurefunc("MerchantFrame_UpdateItemQualityBorders", RefreshMerchant)
    end
    MerchantFrame:HookScript("OnHide", ClearMerchant)
    if GameTooltip.SetMerchantItem then
        hooksecurefunc(GameTooltip, "SetMerchantItem", function(tip, index)
            if OnSaleTab() and AddTooltip(tip, GetMerchantItemLink(index)) then tip:Show() end
        end)
    end
    if GameTooltip.SetBuybackItem and GetBuybackItemLink then
        hooksecurefunc(GameTooltip, "SetBuybackItem", function(tip, index)
            if AddTooltip(tip, GetBuybackItemLink(index)) then tip:Show() end
        end)
    end
    RefreshMerchant()
end

function Display:Install()
    if not (GameTooltip and hooksecurefunc) then return end
    InstallRewards()
    if not self.installed then
        self.installed = true
        self.rewardEvents = CreateFrame("Frame")
        for _, event in ipairs({ "QUEST_DETAIL", "QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_PROGRESS",
            "QUEST_ITEM_UPDATE", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
            pcall(self.rewardEvents.RegisterEvent, self.rewardEvents, event)
        end
        self.rewardEvents:SetScript("OnEvent", function(_, event) RewardEvent(event) end)
        if Core.Events and Core.Events.Fire and Core.HasCapability and Core:HasCapability("events", 1) then
            events = Core.Events
            events:Register("RECIPE_PRODUCT_LISTENER_READY_V1", self, function()
                for button, product in pairs(products) do Publish(button, product, true) end
                for tip, product in pairs(tips) do
                    if tip:IsShown() then events:Fire("RECIPE_PRODUCT_TOOLTIP_V1", tip, product) end
                end
            end)
            local function BindCell(owner, button, itemID, onCorner, mail)
                owner:Bind(button, itemID, false, nil, mail and "mail" or "vault")
                local mark = marks[button]
                if mark then
                    mark.onCorner = bound[button] and onCorner or nil
                    if onCorner then onCorner(button, bound[button] and mark.anchor) end
                end
            end
            Core.Events:Register("VAULT_ITEM_CELL_CHANGED_V1", self, BindCell)
            Core.Events:Register("MAIL_ITEM_CELL_CHANGED_V1", self, function(owner, button, id, callback)
                BindCell(owner, button, id, callback, true)
            end)
            Core.Events:Fire("ITEM_CELL_LISTENER_READY_V1")
        end
        InstallTooltip(GameTooltip)
        if ItemRefTooltip then InstallTooltip(ItemRefTooltip) end
        local types = Enum and Enum.TooltipDataType
        if types and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
            local function PostCall(tooltip, data, isSpell)
                if tooltip:IsForbidden() then return end
                WatchTooltip(tooltip)
                if not IsReadable(data) or not data then return end
                local id = data.id
                if isSpell then
                    if IsReadable(id) and type(id) == "number" then AddTooltip(tooltip, "spell:" .. id) end
                else AddTooltip(tooltip, id) end
            end
            if types.Item then
                TooltipDataProcessor.AddTooltipPostCall(types.Item, function(tooltip, data) PostCall(tooltip, data) end)
            end
            if types.Spell then
                TooltipDataProcessor.AddTooltipPostCall(types.Spell, function(tooltip, data) PostCall(tooltip, data, true) end)
            end
        end
    end
    if not self.qualityInstalled and type(SetItemButtonQuality) == "function" then
        self.qualityInstalled = true
        hooksecurefunc("SetItemButtonQuality", function(button, _, item)
            if not button or button:IsForbidden() or merchantButtons[button] or (self.overlaySlots and self.overlaySlots[button]) then return end
            if NativeReward(button) then
                ClearReward(button)
                QueueRewards()
                return
            end
            if IsReadable(item) and item == nil and self.BagItemID then item = self:BagItemID(button) end
            self:Bind(button, item)
        end)
    end
    InstallMerchant()
    if self.InstallAuction then self:InstallAuction() end
    if self.InstallLegacyAuction then self:InstallLegacyAuction() end
    if self.InstallLoot then self:InstallLoot() end
    if self.InstallBags then self:InstallBags() end
    return true
end
