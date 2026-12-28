local A = _G.YiboMail
local R = A.Recipients
A.GoldPolicy = {
    target = "Mists", maxDigits = 6, clearTruncated = true,
    ValidCharacter = function(c)
        return c.id:match("^Player%-%d+%-%x%x%x%x%x%x%x%x$") and not c.name:find("[%s|%c]") and c.realm == GetRealmName()
    end,
    ValidRealm = function(realm, c) return not realm or realm == "" or R:Key(realm) == R:Key(c.realm) end,
    MoneySelected = function() return SendMailSendMoneyButton:GetChecked() and not SendMailCODButton:GetChecked() end,
    EmptySlot = function(i) return not (HasSendMailItem(i) or GetSendMailItem(i) or GetSendMailItemLink(i)) end,
    Body = function() return MailEditBox:GetInputText() end,
    Ready = function() return A.NativeUI.goldClick end,
    ButtonCurrent = function() return A.NativeUI.goldButtonCurrent() end,
    Click = function(ticket) return A.NativeUI.goldClick(ticket) end,
}
