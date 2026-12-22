local Addon = { NAME = "YiboCurrency", VERSION = "0.3.0", PAGE_ID = "currency" }
_G.YiboCurrency = Addon
Addon.Frame = CreateFrame("Frame")
function Addon:T(key, ...)
    -- Shared files resolve labels at load time; without Core Locale, Bootstrap reports the upgrade instead of a Lua error.
    local core = _G.YiboCore
    if core and core.Locale and type(core.Locale.Get) == "function" then return core.Locale:Get(self.NAME, key, ...) end
    return "[" .. self.NAME .. ":" .. key .. "]"
end
function Addon:Print(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff20e070[Yibo] YiboCurrency:|r " .. tostring(message)) end
end
-- characterID: one character's snapshot was committed; nil: everyone.
function Addon:NotifyChanged(characterID)
    if not self.Core then return end
    self.GoalTargets:NotifyChanged()
    if self.DisplayReadings then self.DisplayReadings:NotifyChanged(characterID) end
    if self.Opportunities then self.Opportunities:NotifyChanged() end
    self.Core.AccountView:NotifyPageChanged(self.PAGE_ID)
    if self.ArchiveProvider and self.ArchiveProvider.ref then
        self.Core.Contracts:NotifyChanged(self.NAME, self.ArchiveProvider.ref, {reason="currency-changed"})
    end
end
