local A = _G.YiboMail
local R = A.Recipients
A.GoldPolicy = {
    target = "Mists", maxDigits = 6, clearTruncated = true,
    PlayerName = function() return UnitName("player") end,
    CharacterError = function(c)
        if c.name:find("[%s|%c]") then return "addressFormat" end
        if c.realm ~= GetRealmName() then return "otherRealm" end
    end,
    ValidRealm = function(realm, c) return not realm or realm == "" or R:Key(realm) == R:Key(c.realm) end,
    MoneySelected = function() return SendMailSendMoneyButton:GetChecked() and not SendMailCODButton:GetChecked() end,
    EmptySlot = function(i) return not (HasSendMailItem(i) or GetSendMailItem(i) or GetSendMailItemLink(i)) end,
    Body = function() return MailEditBox:GetInputText() end,
    Ready = function() return A.NativeUI.goldClick end,
    ButtonCurrent = function() return A.NativeUI.goldButtonCurrent() end,
    Click = function(ticket) return A.NativeUI.goldClick(ticket) end,
}
