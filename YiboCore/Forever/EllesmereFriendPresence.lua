local UI = _G.YiboCore._private.friendPresenceUI
local Adapter = { addonName = "EllesmereUI" }
UI.customList = Adapter

local function AddDetails(row, tile, account)
    -- EllesmereUI paints pooled list rows through the tile kit after setting the stock info text.
    if row.d ~= tile or not row.rec or row.rec.info ~= account or not tile.info then return end
    local details = UI:DescribeAccount(account)
    if not details then return end
    local original = tile.info:GetText()
    if issecretvalue and issecretvalue(original) then return end
    tile.info:SetText(original and original ~= "" and (details .. "  ·  " .. original) or details)
end

function Adapter:Install()
    if self.kit then return end
    local ellesmere = _G.EllesmereUI
    local list = ellesmere and ellesmere.FriendsList
    local kit = ellesmere and ellesmere.FriendsKit
    if not (list and type(list.Refresh) == "function" and kit and kit._tile and type(kit._tile.Faction) == "function") then return end
    hooksecurefunc(kit._tile, "Faction", AddDetails)
    self.kit, self.list = kit, list
    self:Refresh()
end

function Adapter:IsActive()
    return self.kit and self.kit._listShown
end

function Adapter:Refresh()
    if self:IsActive() then self.list.Refresh() end
end
