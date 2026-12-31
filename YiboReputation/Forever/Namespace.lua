local Addon = { NAME = "YiboReputation", VERSION = "0.6.0", PAGE_ID = "reputation", TARGET = "Forever" }
_G.YiboReputation = Addon
Addon.Frame = CreateFrame("Frame")
function Addon:T(key, ...) return _G.YiboCore.Locale:Get(self.NAME, key, ...) end
function Addon:Print(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff20e070[Yibo] YiboReputation:|r " .. tostring(message)) end
end
-- characterID: the character whose snapshot was committed or deleted; it is
-- forwarded to display.readings (Core.Contracts:NotifyChanged) after the commit.
function Addon:NotifyChanged(characterID)
    self._matrixDataRevision = (self._matrixDataRevision or 0) + 1
    self._matrixSnapshotCache, self._matrixNodeCaches = nil, nil
    if self.Core then self.Core.AccountView:NotifyPageChanged(self.PAGE_ID) end
    if characterID and self.DisplayReadings then self.DisplayReadings:NotifyChanged(characterID) end
    if self.GoalTargets then self.GoalTargets:NotifyChanged() end
    if self.MountRewards then self.MountRewards:NotifyChanged() end
end
