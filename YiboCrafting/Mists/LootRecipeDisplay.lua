local Display = _G.YiboCrafting.MerchantRecipeDisplay

function Display:InstallLoot()
    if self.lootInstalled or not (LootFrame_UpdateButton and GetLootSlotLink) then return end
    self.lootInstalled = true
    hooksecurefunc("LootFrame_UpdateButton", function(index)
        local button = _G["LootButton" .. index]
        if button then
            self:Bind(button, button:IsShown() and button.slot and GetLootSlotLink(button.slot))
        end
    end)
end
