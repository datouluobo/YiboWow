local Addon = _G.YiboMail
function Addon.Compose:NativeRecipient(address)
    return address:match("^[^-]+") or address
end
function Addon.Compose:InstallBagItemClicks(callback)
    if self.bagItemClicksInstalled or type(HandleModifiedItemClick) ~= "function" then return end
    -- Native bag mixins pass the real location here, including combined bags.
    hooksecurefunc("HandleModifiedItemClick", function(_, location)
        if location and type(location.IsBagAndSlot) == "function" and location:IsBagAndSlot() then
            callback(location:GetBagAndSlot())
        end
    end)
    self.bagItemClicksInstalled = true
end
function Addon.Compose:PrepareSendAction()
    local button = _G.SendMailMailButton
    if not button or type(button.Click) ~= "function" then return nil, Addon:T("UI.TEXT_0173") end
    if SendMailFrame_Update then SendMailFrame_Update() end
    if not button:IsEnabled() then return nil, Addon:T("UI.TEXT_0172") end
    -- Retain the client's button handler and native transfer confirmation.
    return function() button:Click("LeftButton") end
end

function Addon.Compose:InstallRuleSendConfirmation()
    -- The secure dialog enables the native send button again when it closes.
    local frame = Addon.Frame
    self.transferEvents = true
    for _, event in ipairs({ "SECURE_TRANSFER_CONFIRM_SEND_MAIL", "SECURE_TRANSFER_CANCEL" }) do
        local ok, result = pcall(frame.RegisterEvent, frame, event)
        if not ok or result == false then self.transferEvents = false end
    end
    if Addon.GoldPolicy then Addon.GoldPolicy.Capture() end
    if hooksecurefunc and SendMailFrame_EnableSendMailButton then
        hooksecurefunc("SendMailFrame_EnableSendMailButton", function()
            Addon.RuleSendController:NativeConfirmationClosed()
        end)
    end
end
