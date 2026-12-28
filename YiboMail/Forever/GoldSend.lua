local A = _G.YiboMail
local P = { target = "Forever", maxDigits = 7 }
A.GoldPolicy = P

local function NoRealm(realm) return realm == nil or realm == "" end
-- Core keeps the last observed realm when GetRealmName returns "". It is
-- corroborating metadata only, never part of a Forever mail address.
local function Metadata(value)
    return type(value) == "string" and value:match("%S") and not value:find("[|%c]") and value ~= "Unknown"
end
function P.ValidRealm(realm, c)
    return NoRealm(realm) or Metadata(realm) and realm == c.realm
end
function P.RealmConflict(a, b)
    local live = GetRealmName()
    if live ~= "" and (not Metadata(live) or a.realm ~= live) then return "senderID" end
    if not NoRealm(a.realm) and not NoRealm(b.realm) and a.realm ~= b.realm then return "recipientID" end
end
function P.CharacterError(c)
    if not NoRealm(c.realm) and not Metadata(c.realm) then return "realmMetadata" end
    if not c.name:match("^[^%s|%c%-]+ [^%s|%c%-]+$") or A.Recipients:CharacterAddress(c) ~= c.name then
        return "doubleFormat"
    end
end
-- UnitName returns two parts here. Match the same native read as Core/Forever/Client.
function P.PlayerName()
    return NameUtil.FormatUnitNameForDisplay("player")
end
function P.Body() return SendMailBodyEditBox:GetText() end
function P.EmptySlot(i)
    -- A currency or uncached attachment need not have an item link or name.
    if HasSendMailItem(i) ~= false or GetSendMailItemLink(i) ~= nil then return false end
    local name, id, texture, count, quality, usable, currency = GetSendMailItem(i)
    return name == nil and id == nil and texture == nil and count == nil and quality == nil
        and not usable and not currency
end

-- MailFrame.xml binds OnClick by method. Preserve both the script and mixin;
-- never replace either or drive the secure transfer prompt.
local button, script, method, click
function P.Capture()
    button = SendMailMailButton
    if not button or not button.GetScript or not SendMailButtonMixin then return end
    script, method, click = button:GetScript("OnClick"), SendMailButtonMixin.OnClick, button.Click
end
function P.Ready()
    return A.Compose.transferEvents and type(script) == "function" and type(method) == "function"
        and type(click) == "function" and type(SendMailFrame_SendMail) == "function"
        and type(SetSendMailMoney) == "function" and type(SetSendMailCOD) == "function"
end
function P.MoneySelected()
    return SendMailSendMoneyButton:GetChecked() == true and SendMailCODButton:GetChecked() == false
end
function P.ButtonCurrent()
    return P.Ready() and button == SendMailMailButton and button == SendMailFrame.SendButton
        and button:GetScript("OnClick") == script and button.Click == click
        and button.OnClick == method and SendMailButtonMixin.OnClick == method
end
function P.Click(ticket)
    if A.GoldSend.inFlight ~= ticket or not ticket.used or ticket.dispatched or not P.ButtonCurrent()
        or button:IsEnabled() ~= true then return end
    ticket.dispatched = true
    button:Click("LeftButton")
end
