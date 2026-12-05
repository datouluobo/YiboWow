local Core = _G.YiboCore
local Presence = Core.FriendPresence
local UI = {}
Core._private.friendPresenceUI = UI

function UI:IsEnabled()
    return Core.db.settings.showFriendPresence ~= false
end

local function FormatDetails(game)
    if not game or not game.name then return end
    local faction = game.faction == "Alliance" and "FRIENDS.ALLIANCE"
        or game.faction == "Horde" and "FRIENDS.HORDE" or "FRIENDS.FACTION_UNKNOWN"
    return Core:Text("FRIENDS.STATUS", Core:Text("FRIENDS.FOREVER"),
        game.ruleset or Core:Text("FRIENDS.RULESET_UNKNOWN"), Core:Text(faction))
end

function UI:DescribeAccount(account)
    if not UI:IsEnabled() then return end
    return FormatDetails(Presence:DescribeGame(account and account.gameAccountInfo))
end

local function FriendCardDetails(card)
    local account = card.elementData and card.elementData.accountInfo
    return UI:DescribeAccount(account)
end

local function LayoutFriendCard(card)
    local label = card.yiboCoreFriendDetails
    local details = FriendCardDetails(card)
    if not details then label:Hide(); return end
    local available = card.TextHolder:GetWidth()
    local gap = 8
    label:SetText(details)
    local width = math.max(1, math.min(label:GetUnboundedStringWidth() + 1, available * 0.52))
    local reserved = width + gap
    label:SetWidth(width)
    label:ClearAllPoints()
    if card:IsWowAccountFriend() then
        local stateOffset = select(4, card.StateDisplay:GetPoint(1)) or 0
        local nameWidth = available - reserved - card.StateDisplay:GetWidth() - stateOffset
        card.FriendName:SetWidth(math.min(card.FriendName:GetWidth(), math.max(1, nameWidth)))
        label:SetPoint("TOPRIGHT", card.TextHolder, "TOPRIGHT", 0, -1)
    elseif card:ShouldUseExpandedLayout() then
        card.Name:SetPoint("RIGHT", card.TextHolder, "RIGHT", -reserved, 0)
        label:SetPoint("TOPLEFT", card.Name, "TOPRIGHT", gap, 0)
    else
        local classWidth = math.min(card.Class:GetUnboundedStringWidth(), 30)
        local nameWidth = available - reserved - card.secondaryTextIndent - card.interStringTextSpacing * 2
            - card.Level:GetWidth() - classWidth
        card.Name:SetWidth(math.min(card.Name:GetWidth(), math.max(1, nameWidth)))
        card.Class:SetPoint("RIGHT", card.TextHolder, "RIGHT", -reserved, 0)
        label:SetPoint("TOPLEFT", card.Class, "TOPRIGHT", gap, 0)
    end
    label:Show()
end

local function AttachFriendCard(card)
    if not card.LayoutScaledContent then return end
    if not card.yiboCoreFriendDetails then
        local theme = Core.UITheme
        local label = theme:CreateText(card.TextHolder, theme.Font.assist, theme.Colors.text, "RIGHT")
        label:SetWordWrap(false)
        card.yiboCoreFriendDetails = label
        hooksecurefunc(card, "LayoutScaledContent", LayoutFriendCard)
        hooksecurefunc(card, "BuildTooltip", function(self, tooltip)
            local details = FriendCardDetails(self)
            if details then tooltip:AddLine(details, 1, 1, 1, true) end
        end)
    end
    LayoutFriendCard(card)
end

local function AddLegacyDetails(button)
    if not UI:IsEnabled() or button.buttonType ~= FRIENDS_BUTTON_TYPE_BNET or not button.id or not button.name then return end
    local details = FormatDetails(Presence:ReadPrimary(button.id))
    local name = details and button.name:GetText()
    if type(name) == "string" and name ~= "" then button.name:SetText(name .. "  " .. details) end
end

function UI:Install()
    if not hooksecurefunc then return end
    if self.customList then self.customList:Install() end
    local social = _G.SocialUIFrame
    local list = social and social.FriendsList
    if not self.scrollBox and list and list.ScrollBox and ScrollUtil then
        self.scrollBox = list.ScrollBox
        self.scrollBox:ForEachFrame(AttachFriendCard)
        ScrollUtil.AddInitializedFrameCallback(self.scrollBox, function(_, card) AttachFriendCard(card) end, self)
    end
    if not self.legacyHook and _G.FriendsFrameFriendsScrollFrame and _G.FriendsFrame_UpdateFriendButton then
        self.legacyHook = true
        hooksecurefunc("FriendsFrame_UpdateFriendButton", AddLegacyDetails)
        if _G.FriendsFrame_UpdateFriends and FriendsFrame and FriendsFrame:IsShown() then FriendsFrame_UpdateFriends() end
    end
end

function UI:GetDisplayStatus()
    if self.customList and self.customList:IsActive() then return "shown" end
    local box = self.scrollBox
    if box then
        local alpha = box.GetAlpha and box:GetAlpha()
        if type(alpha) == "number" and alpha <= 0.01 then return "covered" end
        return "shown"
    end
    if self.legacyHook then return "shown" end
    return "not-loaded"
end

function UI:SetEnabled(enabled)
    Core.db.settings.showFriendPresence = enabled
    if self.customList then self.customList:Refresh() end
    if self.scrollBox then
        self.scrollBox:ForEachFrame(function(card)
            if card.yiboCoreFriendDetails then card:LayoutScaledContent() end
        end)
    end
    if self.legacyHook and _G.FriendsFrame_UpdateFriends and FriendsFrame and FriendsFrame:IsShown() then FriendsFrame_UpdateFriends() end
end

Core.Events:Register("CORE_READY", UI, function(owner) owner:Install() end)
