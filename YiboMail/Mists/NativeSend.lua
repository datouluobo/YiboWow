local Addon = _G.YiboMail
local Native = Addon.NativeUI
function Native:InstallMoneySendConfirmation()
    local button = _G.SendMailMailButton or _G.SendMailSendButton
    if self.moneyConfirmationInstalled or not button then return end
    local original = button:GetScript("OnClick")
    if type(original) ~= "function" then return end
    self.moneyConfirmationInstalled, self.nativeSendButton = true, button
    local function Wrapped(control, ...)
        if Addon.GoldSend and (Addon.GoldSend.pending or Addon.GoldSend.inFlight) then return end
        if Addon.GoldSend and Addon.GoldSend.residual then
            if Addon.Compose:HasSendMoney() then Addon:Print(Addon:T("GOLD.draft")); return end
            Addon.GoldSend.residual = nil
        end
        if Native.moneyConfirmPending then return end
        if Addon.Compose and Addon.Compose:HasSendMoney() then
            local args = { ... }
            Native:ConfirmMoneySend(control, original, args)
            return
        end
        return original(control, ...)
    end
    button:SetScript("OnClick", Wrapped)
    -- XML scripts can be wrapped. Keep the same captured handler as manual mail;
    -- never call SendMail or acknowledge a secure transfer popup ourselves.
    self.goldButtonCurrent = function()
        return button == SendMailMailButton and button:GetScript("OnClick") == Wrapped
    end
    self.goldClick = function(ticket)
        if not ticket or Addon.GoldSend.inFlight ~= ticket or not ticket.used or ticket.dispatched
            or not self.goldButtonCurrent() or not button:IsEnabled() then return end
        ticket.dispatched = true
        return original(button, "LeftButton")
    end
end
